"""Run local checks and save the actual output, without AWS credentials.

Optional --compose checks an ALREADY RUNNING final-devops Compose project.
"""
import argparse
import datetime
import json
import os
from pathlib import Path
import subprocess
import sys

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--compose", action="store_true")
parser.add_argument("--url", default="http://127.0.0.1:8088")
parser.add_argument("--monitoring-chart")
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
tf = os.getenv("TERRAFORM", "terraform")
helm = os.getenv("HELM", "helm")
checks = [
    [tf, "fmt", "-check", "-recursive"],
    [tf, "init", "-backend=false", "-input=false", "-lockfile=readonly"],
    [tf, "validate", "-no-color"],
    [tf, "test", "-no-color"],
    [tf, "-chdir=bootstrap", "init", "-input=false", "-lockfile=readonly"],
    [tf, "-chdir=bootstrap", "validate", "-no-color"],
    [tf, "-chdir=platform", "init", "-backend=false", "-input=false", "-lockfile=readonly"],
    [tf, "-chdir=platform", "validate", "-no-color"],
    [helm, "lint", "charts/django-app"],
    [helm, "lint", "modules/argo_cd/charts"],
    [sys.executable, "scripts/check-charts.py"],
    [sys.executable, "scripts/check-monitoring.py", *(["--chart", args.monitoring_chart] if args.monitoring_chart else [])],
]
if args.compose:
    compose = ["docker", "compose", "-p", "final-devops", "-f", "Django/docker-compose.yaml"]
    checks += [compose + ["exec", "-T", "web", "python", "manage.py", "test", "--verbosity", "2"],
               compose + ["exec", "-T", "web", "python", "manage.py", "makemigrations", "--check", "--dry-run"],
               [sys.executable, "scripts/smoke_test.py", "--url", args.url]]
report = {"started_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
          "aws_deployed": False, "checks": [], "success": False}
evidence = root / "evidence"
evidence.mkdir(exist_ok=True)
env = dict(os.environ, TF_IN_AUTOMATION="1", TF_INPUT="0", NO_COLOR="1")
with (evidence / "local-checks.txt").open("w", encoding="utf-8") as log:
    for command in checks:
        # Store portable command names instead of user-specific executable paths.
        label = " ".join([Path(command[0]).name, *command[1:]])
        print("CHECK", label, flush=True)
        cp = subprocess.run(command, cwd=root, env=env, text=True, encoding="utf-8",
                            errors="replace", stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        report["checks"].append({"command": label, "exit_code": cp.returncode})
        log.write(f"$ {label}\n{cp.stdout}\nExit: {cp.returncode}\n\n")
        log.flush()
        if cp.returncode:
            print(cp.stdout)
            break
    else:
        report["success"] = True
report["finished_utc"] = datetime.datetime.now(datetime.timezone.utc).isoformat()
(evidence / "local-checks.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
print("PASS" if report["success"] else "FAIL", "local checks; AWS deployment is a separate verification.")
raise SystemExit(0 if report["success"] else 1)
