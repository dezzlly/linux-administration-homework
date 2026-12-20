"""Wait for the ephemeral CI database before running Django tests."""
import os
import time

import psycopg

for attempt in range(60):
    try:
        with psycopg.connect(host=os.environ["POSTGRES_HOST"], dbname=os.environ["POSTGRES_DB"],
                             user=os.environ["POSTGRES_USER"], password=os.environ["POSTGRES_PASSWORD"],
                             connect_timeout=2):
            break
    except psycopg.OperationalError:
        if attempt == 59:
            raise
        time.sleep(2)
