"""Serialize migrations between replicas, then collect per-pod static files."""
import os
import subprocess
import time

import psycopg

for attempt in range(120):
    try:
        connection = psycopg.connect(
            host=os.environ["POSTGRES_HOST"],
            port=os.getenv("POSTGRES_PORT", "5432"),
            dbname=os.environ["POSTGRES_DB"],
            user=os.environ["POSTGRES_USER"],
            password=os.environ["POSTGRES_PASSWORD"],
            sslmode=os.getenv("POSTGRES_SSLMODE", "prefer"),
            connect_timeout=5,
            autocommit=True,
        )
        break
    except psycopg.OperationalError:
        if attempt == 119:
            raise
        time.sleep(2)

with connection:
    connection.execute("SELECT pg_advisory_lock(70007)")
    subprocess.run(["python", "manage.py", "migrate", "--noinput"], check=True)
    connection.execute("SELECT pg_advisory_unlock(70007)")
subprocess.run(["python", "manage.py", "collectstatic", "--noinput"], check=True)
