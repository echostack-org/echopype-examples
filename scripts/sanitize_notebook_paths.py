"""Remove private absolute paths from saved notebook outputs."""

import json
import re
import sys
from pathlib import Path

HOME_PATH = re.compile(
    r"(?:[A-Za-z]:[\\/]+Users[\\/]+[^\\/\s]+|"
    r"/(?:home|Users)/[^/\s]+)[\\/]+"
)

REPOSITORY_PATH = re.compile(
    r"(?:.*?[\\/])?"
    r"(echopype(?:-examples[^\\/\s]*)?)[\\/]"
)


def sanitize(value):
    if isinstance(value, str):
        return HOME_PATH.sub("~/", value)

    if isinstance(value, list):
        return [sanitize(item) for item in value]

    if isinstance(value, dict):
        return {key: sanitize(item) for key, item in value.items()}

    return value


def main():
    for filename in sys.argv[1:]:
        path = Path(filename)
        notebook = json.loads(path.read_text(encoding="utf-8"))
        changed = False

        for cell in notebook["cells"]:
            if "outputs" not in cell:
                continue

            outputs = sanitize(cell["outputs"])

            if outputs != cell["outputs"]:
                cell["outputs"] = outputs
                changed = True

        if changed:
            path.write_text(
                json.dumps(notebook, indent=1, ensure_ascii=False) + "\n",
                encoding="utf-8",
            )
            print(f"Sanitized: {path}")


if __name__ == "__main__":
    main()