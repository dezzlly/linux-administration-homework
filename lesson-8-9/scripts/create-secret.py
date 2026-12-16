"""Create an external Kubernetes Secret without printing credentials or storing them in Git."""
import json
import secrets
import subprocess

namespace = "lesson-8-9"
subprocess.run(["kubectl", "create", "namespace", namespace], capture_output=True)
secret = {
    "apiVersion": "v1", "kind": "Secret", "type": "Opaque",
    "metadata": {"name": "django-secrets", "namespace": namespace},
    "stringData": {
        "DJANGO_SECRET_KEY": secrets.token_urlsafe(64),
        "POSTGRES_PASSWORD": secrets.token_urlsafe(32),
    },
}
# 'create', not 'apply': a rerun must not silently rotate a running database password.
exists = subprocess.run(
    ["kubectl", "get", "secret", "django-secrets", "-n", namespace],
    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
)
if exists.returncode == 0:
    print("Secret already exists; credentials preserved.")
else:
    subprocess.run(["kubectl", "create", "-f", "-"], input=json.dumps(secret), text=True, check=True)
