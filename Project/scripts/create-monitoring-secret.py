"""Generate Grafana credentials once, without writing plaintext to disk."""
import json
import secrets
import subprocess

subprocess.run(["kubectl", "apply", "--server-side", "-f", "-"], check=True, text=True,
               input=json.dumps({"apiVersion": "v1", "kind": "Namespace", "metadata": {"name": "monitoring"}}))
found = subprocess.check_output(["kubectl", "-n", "monitoring", "get", "secret", "grafana-admin",
                                 "--ignore-not-found", "-o", "name"], text=True)
if found.strip():
    print("Grafana credentials already exist; preserved.")
else:
    document = {"apiVersion": "v1", "kind": "Secret", "type": "Opaque",
                "metadata": {"name": "grafana-admin", "namespace": "monitoring"},
                "stringData": {"admin-user": "admin", "admin-password": secrets.token_urlsafe(32)}}
    subprocess.run(["kubectl", "create", "-f", "-"], input=json.dumps(document), text=True, check=True)
