"""Write UTF-8 backend files after bootstrap apply, including on Windows."""
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
config = subprocess.check_output(["terraform", "output", "-raw", "backend_config"],
                                 cwd=root / "bootstrap", text=True)
(root / "backend.hcl").write_text(config, encoding="utf-8")
(root / "platform/backend.hcl").write_text(
    config.replace('key            = "final-project/infrastructure.tfstate"',
                   'key            = "final-project/platform.tfstate"'), encoding="utf-8")
assert "platform.tfstate" in (root / "platform/backend.hcl").read_text()
print("Separate infrastructure/platform backend files generated; bootstrap state stays local.")
