"""Relocate target wheel metadata and generate matching Python bytecode."""
import base64
import compileall
import csv
import hashlib
import importlib.util
from pathlib import Path
import py_compile
import sys

if sys.version_info[:2] != (3, 14):
    raise SystemExit("Target bytecode generation requires Python 3.14")

stage = Path(sys.argv[1])
for path in (stage / "usr/bin").glob("*"):
    if path.is_file() and path.read_bytes().startswith(b"#!"):
        lines = path.read_text().splitlines(keepends=True)
        # Pip uses a shell trampoline when the build interpreter contains spaces.
        if lines[0] == "#!/bin/sh\n" and lines[1].startswith("'''exec'"):
            lines = lines[2:]
        lines[0] = "#!/usr/bin/python3.14\n"
        path.write_text("".join(lines))
for site in (stage / "usr/lib").glob("python*/site-packages"):
    for path in site.rglob("*.py"):
        path.chmod(0o644)
    if not compileall.compile_dir(site, quiet=1, stripdir=stage, prependdir="/",
                                  invalidation_mode=py_compile.PycInvalidationMode.CHECKED_HASH):
        raise SystemExit("Target bytecode compilation failed")
    for record in site.glob("*.dist-info/RECORD"):
        rows = []
        with record.open(newline="") as stream:
            for row in csv.reader(stream):
                path = site / row[0]
                if path.name == "direct_url.json":
                    path.unlink(missing_ok=True)
                    continue
                if path != record and path.is_file():
                    content = path.read_bytes()
                    digest = base64.urlsafe_b64encode(hashlib.sha256(content).digest()).rstrip(b"=")
                    row[1:] = ["sha256=" + digest.decode(), str(len(content))]
                rows.append(row)
                if path.suffix == ".py":
                    cached = Path(importlib.util.cache_from_source(str(path)))
                    rows.append([str(cached.relative_to(site)), "", ""])
        with record.open("w", newline="") as stream:
            csv.writer(stream).writerows(rows)
