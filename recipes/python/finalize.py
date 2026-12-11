"""Remove cross-build paths from the installed target development metadata."""
from pathlib import Path
import base64
import csv
import hashlib
import json
import sys

work, sdk, host_python = map(Path, sys.argv[1:])
stage = work / "stage"
stdlib = stage / "usr/lib/python3.14"
replacements = {
    "-Wl,-rpath-link," + str(work / "sysroot/usr/lib"): "",
    "-Wl,-rpath-link," + str(work / "sysroot/lib"): "",
    "--sysroot=" + str(work / "sysroot"): "",
    str(work / "native/bin"): "/usr/bin",
    str(work / "sysroot"): "",
    str(sdk / "bin"): "/usr/bin",
    str(work / "src"): "/usr/src/python3.14",
    str(work / "obj"): "/usr/lib/python3.14/config-3.14",
    str(host_python): "/usr/bin/python3.14",
}
files = list(stdlib.glob("_sysconfigdata*.py"))
files += list(stdlib.glob("_sysconfig_vars*.json"))
files += [stdlib / "config-3.14/Makefile", stage / "usr/bin/python3.14-config"]
files += list((stage / "usr/bin").glob("pip*"))
for path in files:
    text = path.read_text()
    for old, new in replacements.items():
        text = text.replace(old, new)
    if path.suffix == ".json":
        variables = json.loads(text)
        # The generator runs on the host; these defaults describe the target.
        variables["userbase"] = "/root/.local"
        variables["platlibdir"] = "lib"
        text = json.dumps(variables, indent=2) + "\n"
    path.write_text(text)
# Do not leave bytecode for the pre-relocation configuration dictionary.
for path in (stdlib / "__pycache__").glob("_sysconfigdata*.pyc"):
    path.unlink()
# Library modules are imported or run with -m; entry points live in usr/bin.
for path in stdlib.rglob("*.py"):
    if "config-3.14" not in path.parts:
        path.chmod(0o644)
# Relocating pip's entry-point shebangs also changes its installation records.
for record in (stdlib / "site-packages").glob("pip-*.dist-info/RECORD"):
    with record.open(newline="") as stream:
        rows = list(csv.reader(stream))
    for row in rows:
        if row[0].startswith("../../../bin/pip"):
            content = (record.parent.parent / row[0]).read_bytes()
            digest = base64.urlsafe_b64encode(hashlib.sha256(content).digest()).rstrip(b"=")
            row[1:] = ["sha256=" + digest.decode(), str(len(content))]
    with record.open("w", newline="") as stream:
        csv.writer(stream).writerows(rows)
