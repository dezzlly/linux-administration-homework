"""Configure a non-admin RDS user through a temporary in-cluster psql client.
Run from Project after apply. Passwords stay out of files and Terraform state.
"""
import base64
import json
import secrets
import subprocess
import uuid

NAMESPACE = "final-project"


def run(*args, payload=None):
    return subprocess.check_output(args, input=payload, text=True)


def apply(document):
    run("kubectl", "apply", "--server-side", "-f", "-", payload=json.dumps(document))


def main():
    outputs = json.loads(run("terraform", "output", "-json"))
    database = outputs["database"]["value"]
    region = outputs["aws_region"]["value"]
    apply({"apiVersion": "v1", "kind": "Namespace", "metadata": {"name": NAMESPACE}})
    found = json.loads(run("kubectl", "-n", NAMESPACE, "get", "secret", "django-secrets",
                          "--ignore-not-found", "-o", "json") or "null")
    if found:
        password = base64.b64decode(found["data"]["POSTGRES_PASSWORD"]).decode()
    else:
        password = secrets.token_urlsafe(32)
        run("kubectl", "create", "-f", "-", payload=json.dumps({
            "apiVersion": "v1", "kind": "Secret", "type": "Opaque",
            "metadata": {"name": "django-secrets", "namespace": NAMESPACE},
            "stringData": {"POSTGRES_PASSWORD": password, "DJANGO_SECRET_KEY": secrets.token_urlsafe(64)},
        }))
    master = json.loads(json.loads(run("aws", "secretsmanager", "get-secret-value",
                                      "--region", region, "--secret-id", database["secret_arn"],
                                      "--output", "json"))["SecretString"])
    temporary = "db-bootstrap-" + uuid.uuid4().hex[:10]
    try:
        apply({"apiVersion": "v1", "kind": "Secret", "type": "Opaque",
               "metadata": {"name": temporary, "namespace": NAMESPACE},
               "stringData": {"PGHOST": database["endpoint"], "PGDATABASE": database["name"],
                              "PGPORT": str(database["port"]), "PGUSER": master["username"],
                              "PGPASSWORD": master["password"], "PGSSLMODE": "require",
                              "APP_PASSWORD": password}})
        apply({"apiVersion": "v1", "kind": "Pod",
               "metadata": {"name": temporary, "namespace": NAMESPACE},
               "spec": {"restartPolicy": "Never", "automountServiceAccountToken": False,
                        "activeDeadlineSeconds": 600,
                        "containers": [{"name": "psql", "image": "postgres:17-alpine",
                                        "command": ["sleep", "600"],
                                        "resources": {"requests": {"cpu": "50m", "memory": "64Mi"},
                                                      "limits": {"cpu": "250m", "memory": "128Mi"}},
                                        "envFrom": [{"secretRef": {"name": temporary}}]}]}})
        run("kubectl", "-n", NAMESPACE, "wait", "--for=condition=Ready", "pod/" + temporary, "--timeout=180s")
        sql = r"""\getenv app_password APP_PASSWORD
SELECT format('CREATE ROLE djangoapp LOGIN PASSWORD %L', :'app_password')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'djangoapp') \gexec
ALTER ROLE djangoapp PASSWORD :'app_password';
GRANT CONNECT ON DATABASE djangoappdb TO djangoapp;
GRANT USAGE, CREATE ON SCHEMA public TO djangoapp;
"""
        run("kubectl", "-n", NAMESPACE, "exec", "-i", temporary, "--",
            "psql", "--no-password", "-v", "ON_ERROR_STOP=1", payload=sql)
    finally:
        subprocess.run(["kubectl", "-n", NAMESPACE, "delete", "pod,secret", temporary,
                        "--ignore-not-found", "--wait=true"], check=True)
    print("Application role configured; Django secret preserved; bootstrap credentials removed.")


if __name__ == "__main__":
    main()
