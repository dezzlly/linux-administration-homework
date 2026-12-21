"""Check the real Nginx -> Django -> PostgreSQL path, including a CSRF-protected POST."""
import argparse
import http.cookiejar
import json
import urllib.parse
import urllib.request
import uuid

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--url", default="http://localhost")
args = parser.parse_args()
base_url = args.url.rstrip("/")
cookies = http.cookiejar.CookieJar()
client = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(cookies))

with client.open(base_url + "/health/", timeout=10) as response:
    assert response.headers.get("Server", "").startswith("nginx"), "Expected Nginx"
    assert json.load(response) == {"status": "ok", "database": "postgresql"}
with client.open(base_url + "/", timeout=10) as response:
    assert "<form" in response.read().decode(), "Application form must be rendered"
token = next(cookie.value for cookie in cookies if cookie.name == "csrftoken")
text = "Docker smoke test " + uuid.uuid4().hex
request = urllib.request.Request(
    base_url + "/",
    data=urllib.parse.urlencode({"text": text, "csrfmiddlewaretoken": token}).encode(),
    headers={"Origin": base_url, "Referer": base_url + "/"},
)
with client.open(request, timeout=10) as response:
    assert response.status == 200
    assert text in response.read().decode(), "Note was not saved and displayed"
with client.open(base_url + "/static/admin/css/base.css", timeout=10) as response:
    assert response.status == 200
    assert "text/css" in response.headers.get("Content-Type", "")
print("PASS: Nginx proxy, PostgreSQL health, CSRF form, saved note, static files")
