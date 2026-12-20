"""Verify rendered GitOps, RDS, HPA, monitoring, and image updater contracts."""
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import yaml

root = Path(__file__).resolve().parents[1]
helm = os.getenv("HELM", "helm")


def render(path, namespace="final-project", *extra):
    return [d for d in yaml.safe_load_all(subprocess.check_output(
        [helm, "template", "notes", str(root / path), "-n", namespace, *extra], text=True)) if d]


def one(docs, kind):
    return next(d for d in docs if d["kind"] == kind)


app = render("modules/argo_cd/charts", "argocd")
spec = one(app, "Application")["spec"]
assert spec["source"]["targetRevision"] == "final-gitops"
assert spec["source"]["path"] == "Project/charts/django-app"
assert spec["syncPolicy"]["automated"] == {"prune": True, "selfHeal": True}
assert "/spec/replicas" in spec["ignoreDifferences"][0]["jsonPointers"]
assert "RespectIgnoreDifferences=true" in spec["syncPolicy"]["syncOptions"]
docs = render("charts/django-app", "final-project", "--set", "image.repository=example/django", "--set-string", "image.tag=test")
deployment = one(docs, "Deployment")
assert "replicas" not in deployment["spec"], "Argo CD must let HPA own replicas"
pod = deployment["spec"]["template"]["spec"]
container = pod["containers"][0]
assert container["image"] == "example/django:test"
assert container["envFrom"][1]["secretRef"]["name"] == "django-secrets"
assert pod["initContainers"][0]["command"] == ["python", "/app/migrate.py"]
assert container["args"][container["args"].index("--workers") + 1] == "1"
hpa = one(docs, "HorizontalPodAutoscaler")["spec"]
assert (hpa["minReplicas"], hpa["maxReplicas"]) == (2, 6)
assert hpa["metrics"][0]["resource"]["target"]["averageUtilization"] == 70
assert not any(d["kind"] == "StatefulSet" for d in docs), "Database belongs in RDS"
config = next(d for d in docs if d["kind"] == "ConfigMap" and "POSTGRES_HOST" in d["data"])
assert config["data"]["POSTGRES_SSLMODE"] == "require"
assert config["data"]["POSTGRES_USER"] == "djangoapp"
service = one(docs, "Service")
monitor = one(docs, "ServiceMonitor")
assert monitor["spec"]["selector"]["matchLabels"] == service["metadata"]["labels"]
assert monitor["metadata"]["labels"]["release"] == "monitoring"
assert monitor["spec"]["endpoints"][0] == {"port": "http", "path": "/metrics", "interval": "15s"}
dashboard = next(d for d in docs if d["kind"] == "ConfigMap" and "django.json" in d.get("data", {}))
assert json.loads(dashboard["data"]["django.json"])["uid"] == "django-final"
nginx = next(d for d in docs if d["kind"] == "ConfigMap" and "default.conf" in d.get("data", {}))
assert "location = /metrics" in nginx["data"]["default.conf"]
# Non-HPA and monitoring-off modes must also render valid workloads.
manual = render("charts/django-app", "final-project", "--set", "autoscaling.enabled=false,monitoring.enabled=false")
assert one(manual, "Deployment")["spec"]["replicas"] == 2
assert not any(d["kind"] in ("HorizontalPodAutoscaler", "ServiceMonitor") for d in manual)
module_spec = importlib.util.spec_from_file_location("update_values", root / "scripts/update-values.py")
updater = importlib.util.module_from_spec(module_spec)
module_spec.loader.exec_module(updater)
text = (root / "charts/django-app/values.yaml").read_text()
before = yaml.safe_load(text)
after = yaml.safe_load(updater.update(text, "123.dkr.ecr.us-west-2.amazonaws.com/django", "abcdef012345-7"))
assert after.pop("image") == {**before.pop("image"), "repository": "123.dkr.ecr.us-west-2.amazonaws.com/django", "tag": "abcdef012345-7"}
assert after == before
for tag in ["bad:tag", "bad tag", "", "x" * 129]:
    try:
        updater.update(text, "example/django", tag)
    except ValueError:
        pass
    else:
        raise AssertionError(f"Accepted invalid tag: {tag!r}")
print("PASS: GitOps tracking, HPA ownership, external PostgreSQL, metrics, dashboard, image updater")
