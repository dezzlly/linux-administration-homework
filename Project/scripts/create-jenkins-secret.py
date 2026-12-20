"""Read a GitHub token securely, then send it to Kubernetes over stdin."""
import getpass
import json
import subprocess

subprocess.run(["kubectl", "create", "namespace", "jenkins"], capture_output=True)
username = input("GitHub username [dezzlly]: ").strip() or "dezzlly"
token = getpass.getpass("GitHub token (GitOps repository Contents: write): ")
if not token.strip():
    raise SystemExit("Empty token")
secret = {
    "apiVersion": "v1", "kind": "Secret", "type": "Opaque",
    "metadata": {"name": "jenkins-github", "namespace": "jenkins"},
    "stringData": {"username": username, "token": token},
}
subprocess.run(["kubectl", "apply", "--server-side", "-f", "-"],
               input=json.dumps(secret), text=True, check=True)
