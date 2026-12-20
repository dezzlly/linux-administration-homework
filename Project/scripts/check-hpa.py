"""Exercise real HPA scale-up and scale-down with a temporary CPU process in each initial app pod."""
import concurrent.futures
import datetime
import json
import subprocess
import time

namespace, name = "final-project", "notes-django-app"


def kubectl(*args):
    return subprocess.check_output(["kubectl", "-n", namespace, *args], text=True)


def record(phase):
    hpa = json.loads(kubectl("get", "hpa", name, "-o", "json"))
    status = hpa.get("status", {})
    entry = {"at": datetime.datetime.now(datetime.timezone.utc).isoformat(), "phase": phase,
             "current": status.get("currentReplicas"), "desired": status.get("desiredReplicas"),
             "metrics": status.get("currentMetrics", []), "conditions": status.get("conditions", [])}
    samples.append(entry)
    print(json.dumps(entry), flush=True)
    return entry


samples = []
pods = json.loads(kubectl("get", "pods", "-l", "app.kubernetes.io/component=web,app.kubernetes.io/instance=notes", "-o", "json"))
initial = [p["metadata"]["name"] for p in pods["items"]]
assert len(initial) == 2, "Start this check after the HPA returns to two pods."
# CPU belongs to the Django container, so Metrics Server/HPA measures it like request CPU.
# Fixed duration avoids leaving background load after a failed check; no app route is added.
code = "import time; end=time.monotonic()+210\nwhile time.monotonic()<end: sum(i*i for i in range(10000))"
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as executor:
    jobs = [executor.submit(kubectl, "exec", pod, "-c", "django", "--", "python", "-c", code) for pod in initial]
    deadline, scaled = time.monotonic() + 200, False
    while time.monotonic() < deadline:
        status = record("load")
        if (status["current"] or 0) > 2:
            scaled = True
        time.sleep(15)
    for job in jobs:
        job.result()
assert scaled, "HPA did not scale above two replicas under CPU load."
deadline = time.monotonic() + 600
while time.monotonic() < deadline:
    status = record("cooldown")
    if status["current"] == 2 and status["desired"] == 2:
        break
    time.sleep(15)
else:
    raise AssertionError("HPA did not return to two replicas.")
with open("hpa-observations.json", "w", encoding="utf-8") as output:
    json.dump({"scale_up": True, "scale_down": True, "samples": samples}, output, indent=2)
print("PASS: real metrics-driven scale-up and scale-down")

