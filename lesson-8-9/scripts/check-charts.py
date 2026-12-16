"""Check rendered GitOps contracts and the actual values updater without AWS."""
import importlib.util
import os
from pathlib import Path
import subprocess

import yaml

root = Path(__file__).resolve().parents[1]
helm = os.getenv("HELM", "helm")


def render(path, *extra):
    return list(yaml.safe_load_all(subprocess.check_output(
        [helm, "template", "notes", str(root / path), "-n", "argocd", *extra], text=True)))


app = render("modules/argo_cd/charts")
application = next(d for d in app if d and d["kind"] == "Application")
spec = application["spec"]
assert spec["source"]["targetRevision"] == "main"
assert spec["source"]["path"] == "charts/django-app"
assert spec["syncPolicy"]["automated"] == {"prune": True, "selfHeal": True}
assert "/spec/replicas" in spec["ignoreDifferences"][0]["jsonPointers"]
docs = render("charts/django-app", "--set", "image.repository=example/django", "--set-string", "image.tag=test")
deployment = next(d for d in docs if d and d["kind"] == "Deployment")
container = deployment["spec"]["template"]["spec"]["containers"][0]
assert container["image"] == "example/django:test"
assert container["envFrom"][1]["secretRef"]["name"] == "django-secrets"
assert next(d for d in docs if d and d["kind"] == "HorizontalPodAutoscaler")["spec"]["maxReplicas"] == 6
module_spec = importlib.util.spec_from_file_location("update_values", root / "scripts/update-values.py")
updater = importlib.util.module_from_spec(module_spec)
module_spec.loader.exec_module(updater)
text = (root / "charts/django-app/values.yaml").read_text()
before = yaml.safe_load(text)
after = yaml.safe_load(updater.update(text, "123.dkr.ecr.us-west-2.amazonaws.com/django", "abcdef012345-7"))
assert after.pop("image") == {**before.pop("image"), "repository": "123.dkr.ecr.us-west-2.amazonaws.com/django", "tag": "abcdef012345-7"}
assert after == before, "Updater must preserve unrelated Helm values"
for tag in ["bad:tag", "bad tag", "", "x" * 129]:
    try:
        updater.update(text, "example/django", tag)
    except ValueError:
        pass
    else:
        raise AssertionError(f"Accepted invalid image tag: {tag!r}")
print("PASS: Argo CD tracking/auto-sync, Helm workloads, exact values update, invalid tags")
