"""Render the pinned upstream monitoring chart and check its EKS integration."""
import argparse
import os
from pathlib import Path
import re
import subprocess

import yaml

parser = argparse.ArgumentParser()
parser.add_argument("--chart", help="Optional downloaded kube-prometheus-stack archive")
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
helm = os.getenv("HELM", "helm")
module = root / "modules/monitoring"
version = re.search(r'default\s*=\s*"([^"]+)"', (module / "variables.tf").read_text()).group(1)
command = [helm, "template", "monitoring", args.chart or "kube-prometheus-stack",
           "-n", "monitoring", "--kube-version", "1.35.0", "-f", str(module / "values.yaml")]
if not args.chart:
    command += ["--repo", "https://prometheus-community.github.io/helm-charts", "--version", version]
docs = [d for d in yaml.safe_load_all(subprocess.check_output(command, text=True)) if d]
by_kind = lambda kind: [d for d in docs if d["kind"] == kind]
services = {d["metadata"]["name"]: d for d in by_kind("Service")}
assert services["grafana"]["spec"]["type"] == "ClusterIP"
assert services["monitoring-kube-prometheus-prometheus"]["spec"]["ports"][0]["port"] == 9090
prom = by_kind("Prometheus")[0]["spec"]
assert prom["serviceMonitorSelector"] == {"matchLabels": {"release": "monitoring"}}
assert prom["serviceMonitorNamespaceSelector"] == {}
assert prom["storage"]["volumeClaimTemplate"]["spec"]["storageClassName"] == "gp3"
assert prom["retention"] == "2d"
grafana = next(d for d in by_kind("Deployment") if d["metadata"]["name"] == "grafana")
main = next(c for c in grafana["spec"]["template"]["spec"]["containers"] if c["name"] == "grafana")
env = {e["name"]: e for e in main["env"]}
assert env["GF_SECURITY_ADMIN_PASSWORD"]["valueFrom"]["secretKeyRef"]["name"] == "grafana-admin"
pvcs = by_kind("PersistentVolumeClaim")
assert next(d for d in pvcs if d["metadata"]["name"] == "grafana")["spec"]["storageClassName"] == "gp3"
datasources = next(d for d in by_kind("ConfigMap") if "datasource.yaml" in d.get("data", {}))
sources = yaml.safe_load(datasources["data"]["datasource.yaml"])["datasources"]
assert any(s.get("uid") == "prometheus" for s in sources)
assert not any(d["metadata"]["name"].endswith(("-kube-etcd", "-kube-scheduler", "-kube-controller-manager")) for d in by_kind("ServiceMonitor"))
print(f"PASS: kube-prometheus-stack {version}, port-forward services, external admin secret, gp3, scrape selectors, datasource UID")
