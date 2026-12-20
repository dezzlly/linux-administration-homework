"""Generate non-secret platform inputs from the applied infrastructure outputs."""
import json
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
outputs = json.loads(subprocess.check_output(["terraform", "output", "-json"], cwd=root, text=True))
values = {"cluster_name": outputs["cluster_name"]["value"], "aws_region": outputs["aws_region"]["value"],
          "database_host": outputs["database"]["value"]["endpoint"]}
(root / "platform/terraform.tfvars.json").write_text(json.dumps(values, indent=2) + "\n", encoding="utf-8")
print("Platform inputs generated from Terraform outputs.")
