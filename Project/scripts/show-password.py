"""Show one service password to the operator; do not capture this in evidence."""
import argparse
import base64
import json
import subprocess

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("service", choices=["jenkins", "argocd", "grafana"])
args = parser.parse_args()
namespace, secret, key = {
    "jenkins": ("jenkins", "jenkins", "jenkins-admin-password"),
    "argocd": ("argocd", "argocd-initial-admin-secret", "password"),
    "grafana": ("monitoring", "grafana-admin", "admin-password"),
}[args.service]
document = json.loads(subprocess.check_output(["kubectl", "-n", namespace, "get", "secret", secret, "-o", "json"], text=True))
print("Username: admin")
print("Password:", base64.b64decode(document["data"][key]).decode())
