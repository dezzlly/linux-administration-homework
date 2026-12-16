"""Update only image.repository and image.tag, preserving the rest of the YAML."""
import re
import sys
from pathlib import Path


def update(text, repository, tag):
    if not re.fullmatch(r"[a-zA-Z0-9._:/-]+", repository):
        raise ValueError("Invalid image repository")
    if not re.fullmatch(r"[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,127}", tag):
        raise ValueError("Invalid image tag")
    pattern = r"(?m)^image:\s*\n((?:[ \t]+[^\n]*\n|\n)*)"
    match = re.search(pattern, text)
    if not match:
        raise ValueError("Missing top-level image mapping")
    block = match.group(0)
    for key, value in (("repository", repository), ("tag", tag)):
        block, count = re.subn(rf'(?m)^  {key}:.*$', f'  {key}: "{value}"', block)
        if count != 1:
            raise ValueError(f"Expected one image.{key}")
    return text[:match.start()] + block + text[match.end():]


if __name__ == "__main__":
    file = Path(sys.argv[1])
    file.write_text(update(file.read_text(encoding="utf-8"), *sys.argv[2:4]), encoding="utf-8")
