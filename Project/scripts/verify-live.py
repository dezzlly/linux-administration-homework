"""Trigger one Jenkins build and verify ECR Ã¢â€ â€™ GitOps Ã¢â€ â€™ Argo CD Ã¢â€ â€™ live Django.

Run from Project after platform apply. Uses the current kubectl context.
Writes non-secret evidence; stops without deleting the stand on failure.
"""
import argparse
import base64
import datetime
import http.cookiejar
import json
import os
from pathlib import Path
import subprocess
import time
import urllib.error
import urllib.parse
import urllib.request


def command(*args):
    return subprocess.check_output(args, text=True)


def kubectl(namespace, *args):
    return command("kubectl", "-n", namespace, *args)


def resource(namespace, kind, name):
    return json.loads(kubectl(namespace, "get", kind, name, "-o", "json"))


parser = argparse.ArgumentParser()
parser.add_argument("--output", default="evidence")
parser.add_argument("--wait-next", type=int, help="Wait for a polling-triggered build newer than this build number")
args = parser.parse_args()
output = Path(args.output)
output.mkdir(parents=True, exist_ok=True)
report = {"started_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(), "checks": {}}
job = "/job/django-cicd"
port = 18080
base = f"http://127.0.0.1:{port}"
credentials = resource("jenkins", "secret", "jenkins")["data"]
username = base64.b64decode(credentials["jenkins-admin-user"]).decode()
password = base64.b64decode(credentials["jenkins-admin-password"]).decode()
auth = "Basic " + base64.b64encode(f"{username}:{password}".encode()).decode()
opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))


def request(path, data=None, headers=None):
    req = urllib.request.Request(base + path, data=data, headers={"Authorization": auth, **(headers or {})})
    return opener.open(req, timeout=30).read()


def check(name, condition):
    report["checks"][name] = bool(condition)
    print(("PASS " if condition else "FAIL ") + name, flush=True)
    (output / "pipeline-verification.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    if not condition:
        raise AssertionError(name)


forward_log = (output / "port-forward.log").open("w")
forward = subprocess.Popen(["kubectl", "-n", "jenkins", "port-forward", "svc/jenkins", f"{port}:8080"], stdout=forward_log, stderr=subprocess.STDOUT)
extra_forwards = []
try:
    for attempt in range(60):
        try:
            request("/api/json")
            break
        except Exception:
            time.sleep(2)
    else:
        raise RuntimeError("Jenkins port-forward unavailable")
    if args.wait_next is None:
        minimum = json.loads(request(job + "/api/json"))["nextBuildNumber"]
        crumb = json.loads(request("/crumbIssuer/api/json"))
        request(job + "/build", b"", {crumb["crumbRequestField"]: crumb["crumb"]})
    else:
        minimum = args.wait_next + 1
    deadline = time.monotonic() + 2100
    while time.monotonic() < deadline:
        try:
            build = json.loads(request(job + "/lastBuild/api/json"))
            if build["number"] >= minimum and not build["building"]:
                break
        except urllib.error.HTTPError as error:
            if error.code != 404:
                raise
        time.sleep(10)
    else:
        raise RuntimeError("Timed out waiting for Jenkins build")
    number = build["number"]
    report["build"] = {k: build.get(k) for k in ["number", "result", "duration", "timestamp", "url", "actions"]}
    # Whitelist causes only; other build actions can include parameters.
    report["build"]["actions"] = [a for a in report["build"]["actions"] if "causes" in a]
    (output / f"jenkins-build-{number}.log").write_bytes(request(job + f"/{number}/consoleText"))
    if build["result"] != "SUCCESS":
        print(request(job + f"/{number}/consoleText").decode()[-16000:], flush=True)
    check("jenkins_success", build["result"] == "SUCCESS")
    digest = request(job + f"/{number}/artifact/image-digest.txt").decode().strip()
    revision = request(job + f"/{number}/artifact/gitops-commit.txt").decode().strip()
    report.update(image_digest=digest, gitops_commit=revision)
    if args.wait_next is not None:
        check("triggered_by_scm_polling", any("SCMTriggerCause" in c.get("_class", "") for a in build["actions"] for c in a.get("causes", [])))
    deadline = time.monotonic() + 900
    while time.monotonic() < deadline:
        app = resource("argocd", "application", "django-notes")
        status = app.get("status", {})
        if (status.get("sync", {}).get("revision") == revision
                and status["sync"]["status"] == "Synced"
                and status.get("health", {}).get("status") == "Healthy"):
            break
        time.sleep(10)
    else:
        (output / "argocd-failed.json").write_text(json.dumps(app, indent=2), encoding="utf-8")
        raise RuntimeError("Argo CD did not automatically reach Synced/Healthy")
    report["argocd"] = {k: status.get(k) for k in ["sync", "health", "operationState"]}
    check("argocd_automatic_synced_healthy", True)
    deployment = resource("final-project", "deployment", "notes-django-app")
    image = deployment["spec"]["template"]["spec"]["containers"][0]["image"]
    repository, tag = image.rsplit(":", 1)
    report["deployed_image"] = image
    aws_image = json.loads(command("aws", "ecr", "describe-images", "--region", os.getenv("AWS_REGION", "us-west-2"),
                                   "--repository-name", repository.rsplit("/", 1)[1], "--image-ids", "imageTag=" + tag,
                                   "--output", "json", "--no-cli-pager"))["imageDetails"][0]
    check("deployed_image_matches_ecr_digest", aws_image["imageDigest"] == digest)
    report["ecr_image"] = aws_image
    for attempt in range(60):
        deployment = resource("final-project", "deployment", "notes-django-app")
        if deployment["status"].get("availableReplicas", 0) >= 2:
            break
        time.sleep(3)
    check("deployment_available", deployment["status"].get("availableReplicas", 0) >= 2)
    app_forward = subprocess.Popen(["kubectl", "-n", "final-project", "port-forward", "svc/notes-django-app", "18082:80"], stdout=forward_log, stderr=subprocess.STDOUT)
    extra_forwards.append(app_forward)
    host = "127.0.0.1:18082"
    report["access"] = "ClusterIP via kubectl port-forward"
    for attempt in range(90):
        try:
            with urllib.request.urlopen(f"http://{host}/health/", timeout=10) as response:
                if json.load(response) == {"status": "ok", "database": "postgresql"}:
                    break
        except Exception:
            pass
        time.sleep(5)
    else:
        raise RuntimeError("Django port-forward did not become healthy")
    smoke = command("python3", "scripts/smoke_test.py", "--url", "http://" + host)
    (output / f"http-smoke-{number}.txt").write_text(smoke, encoding="utf-8")
    check("port_forward_django_rds_csrf_static_smoke", "PASS:" in smoke)
    pvc = resource("jenkins", "pvc", "jenkins")
    check("jenkins_gp3_pvc_bound", pvc["status"]["phase"] == "Bound" and pvc["spec"]["storageClassName"] == "gp3")
    pv = json.loads(command("kubectl", "get", "pv", pvc["spec"]["volumeName"], "-o", "json"))
    report["jenkins_ebs_volume"] = pv["spec"]["csi"]["volumeHandle"]
    report["success"] = True
    report["finished_utc"] = datetime.datetime.now(datetime.timezone.utc).isoformat()
    (output / "pipeline-verification.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    print("VERIFIED_BUILD", number, image, "GitOps", revision, flush=True)
finally:
    for process in [forward, *extra_forwards]:
        process.terminate()
        process.wait(timeout=10)
    forward_log.close()
