"""Training fallback: refresh a 12-hour ECR login without printing it."""
import json
import os
import subprocess

region = os.getenv("AWS_REGION", "us-west-2")
auth = json.loads(subprocess.check_output([
    "aws", "ecr", "get-authorization-token", "--region", region,
    "--output", "json", "--no-cli-pager",
], text=True))["authorizationData"][0]
registry = auth["proxyEndpoint"].removeprefix("https://")
secret = {
    "apiVersion": "v1", "kind": "Secret", "type": "Opaque",
    "metadata": {"name": "kaniko-ecr-config", "namespace": "jenkins"},
    "stringData": {"config.json": json.dumps({"auths": {registry: {"auth": auth["authorizationToken"]}}})},
}
subprocess.run(["kubectl", "apply", "--server-side", "-f", "-"],
               input=json.dumps(secret), text=True, check=True)
print("ECR login refreshed; valid for 12 hours. No AWS access keys stored.")
