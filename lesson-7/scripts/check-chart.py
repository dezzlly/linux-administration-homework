"""Check rendered cross-resource contracts; requires helm and PyYAML."""
import subprocess
from pathlib import Path

import yaml

chart = Path(__file__).resolve().parents[1] / "charts" / "django-app"
base = ["helm", "template", "notes", str(chart), "--set", "image.repository=example/django", "--set-string", "image.tag=test"]


def render(*args):
    output = subprocess.check_output([*base, *args], text=True)
    return { (d["kind"], d["metadata"]["name"]): d for d in yaml.safe_load_all(output) if d }


docs = render()
name = "notes-django-app"
deployment = docs["Deployment", name]
pod = deployment["spec"]["template"]
assert "replicas" not in deployment["spec"], "Helm must not reset the HPA replica count"
assert docs["Service", name]["spec"]["selector"] == deployment["spec"]["selector"]["matchLabels"]
assert all(pod["metadata"]["labels"][k] == v for k, v in docs["Service", name]["spec"]["selector"].items())
for container in pod["spec"]["containers"]:
    assert container["resources"]["requests"]["cpu"], "Each container needs a CPU request for resource HPA"
app = pod["spec"]["containers"][0]
assert app["image"] == "example/django:test"
assert app["envFrom"][0]["configMapRef"]["name"] == name
assert app["envFrom"][1]["secretRef"]["name"] == "django-secrets"
config = docs["ConfigMap", name]["data"]
assert all(isinstance(v, str) for v in config.values())
assert "DJANGO_SECRET_KEY" not in config and "POSTGRES_PASSWORD" not in config
assert config["POSTGRES_HOST"] == name + "-postgres"
hpa = docs["HorizontalPodAutoscaler", name]["spec"]
assert (hpa["minReplicas"], hpa["maxReplicas"]) == (2, 6)
assert hpa["metrics"][0]["resource"]["target"]["averageUtilization"] == 70
assert hpa["scaleTargetRef"]["name"] == name
assert docs["Service", name]["spec"]["type"] == "LoadBalancer"
assert ("Ingress", name) not in docs
fixed = render("--set", "autoscaling.enabled=false", "--set", "replicaCount=3")
assert fixed["Deployment", name]["spec"]["replicas"] == 3
assert ("HorizontalPodAutoscaler", name) not in fixed
tls = render("--set", "ingress.enabled=true", "--set", "ingress.host=notes.example.com")
ingress = tls["Ingress", name]
assert ingress["spec"]["tls"][0]["hosts"] == ["notes.example.com"]
assert ingress["metadata"]["annotations"]["cert-manager.io/cluster-issuer"] == "letsencrypt-prod"
claim = render("--set", "postgres.existingClaim=notes-data")
assert claim["StatefulSet", name + "-postgres"]["spec"]["template"]["spec"]["volumes"][0]["persistentVolumeClaim"]["claimName"] == "notes-data"
print("PASS: selectors, envFrom, string config, ECR image, HPA, fixed replicas, TLS, PVC")
