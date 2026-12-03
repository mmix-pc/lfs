"""Check installed ELF payloads and resolve their dependencies inside the staged guest."""

import os
from pathlib import Path
import re
import subprocess
import sys

root = Path(sys.argv[1]).resolve()
reader = sys.argv[2]
loader = "/lib/ld-llvm-mmix.so.1"


def fail(path, message):
    raise SystemExit(f"rootfs: /{path.relative_to(root)}: {message}")


def in_guest(path):
    resolved = path.resolve()
    if not resolved.is_relative_to(root):
        fail(path, "path escapes the staged filesystem")
    return resolved


objects = {}
scripts = {}
for path in root.rglob("*"):
    if path.is_symlink() or not path.is_file():
        continue
    with path.open("rb") as stream:
        header = stream.read(32)
    if not header.startswith(b"\x7fELF"):
        if os.access(path, os.X_OK):
            with path.open("rb") as stream:
                shebang = stream.readline(256).strip()
            shell = re.fullmatch(br"#![ \t]*(/bin/(?:ba)?sh)(?:[ \t]+-)?", shebang)
            perl = re.fullmatch(br"#![ \t]*(/usr/bin/perl)", shebang)
            python = re.fullmatch(br"#![ \t]*(/usr/bin/python3(?:\.[0-9]+)?)", shebang)
            interpreter = shell or perl or python
            if interpreter is None:
                fail(path, "expected an MMIX executable or a supported shell, Perl or Python script")
            scripts[path] = in_guest(root / interpreter[1].decode().lstrip("/"))
        continue
    # EI_CLASS, EI_DATA and e_machine identify ELF64 big-endian MMIX.
    if header[4:6] != b"\x02\x02" or int.from_bytes(header[18:20], "big") != 80:
        fail(path, "expected a big-endian MMIX ELF64 object")
    kind = int.from_bytes(header[16:18], "big")
    info = subprocess.check_output([reader, "-lWd", path], text=True, env={**os.environ, "LC_ALL": "C"})
    if kind not in (2, 3) or not re.search(r"^\s*LOAD\s", info, re.M):
        fail(path, "expected a loadable executable or shared object")
    objects[path] = kind, info, int.from_bytes(header[24:32], "big")

for path, interpreter in scripts.items():
    if interpreter not in objects or not os.access(interpreter, os.X_OK):
        fail(path, "missing MMIX script interpreter")

metadata = {}
executables = []
for path, (kind, info, entry) in objects.items():
    interp = re.search(r"\[Requesting program interpreter: ([^\]]+)\]", info)
    needed = re.findall(r"\(NEEDED\).*?\[([^\]]+)\]", info)
    if path.parent in (root / "usr/bin", root / "usr/sbin") or path == in_guest(root / "init"):
        if not entry or (needed and not interp):
            fail(path, "expected an executable entry point and its required interpreter")
    if interp:
        target = in_guest(root / loader[1:])
        if interp[1] != loader or objects.get(target, (None,))[0] != 3 or not os.access(target, os.X_OK):
            fail(path, f"invalid or missing interpreter {interp[1]}")
        executables.append(path)
    elif kind == 2:
        executables.append(path)

    directories = []
    tag = None
    for tag_name in ("RUNPATH", "RPATH"):
        match = re.search(r"\(" + tag_name + r"\).*?\[([^\]]*)\]", info)
        if match:
            tag = tag_name
            origin = "/" + path.parent.relative_to(root).as_posix()
            for item in match[1].split(":"):
                item = item.replace("${ORIGIN}", origin).replace("$ORIGIN", origin)
                if not item.startswith("/") or "$" in item:
                    fail(path, f"unsupported library search directory {item!r}")
                directories.append(in_guest(root / item.lstrip("/")))
            break
    metadata[path] = needed, tag, directories


visited = set()


def check_closure(start):
    # LLVM resolves the pathname before reusing an already mapped file identity.
    # Each dependency therefore needs a valid search path even if a sibling
    # has already loaded an object with the same SONAME.
    queue = [(start, [])]
    seen = {start}
    for path, ancestors in queue:
        visited.add(path)
        needed, tag, directories = metadata[path]
        search = directories + ancestors + [root / "lib", root / "usr/lib"]
        inherited = (directories if tag == "RPATH" else []) + ancestors
        for name in needed:
            if "/" in name:
                fail(path, f"expected a library name, got {name}")
            candidate = next((d / name for d in search if (d / name).is_file()), None)
            if candidate is None:
                fail(path, f"missing MMIX shared library {name}")
            target = in_guest(candidate)
            if objects.get(target, (None,))[0] != 3:
                fail(path, f"invalid MMIX shared library {name}")
            if target not in seen:
                seen.add(target)
                queue.append((target, inherited))


for path in executables:
    check_closure(path)
# Also check libraries installed for dlopen rather than DT_NEEDED, such as libcrypt.
for path in objects:
    if path not in visited:
        check_closure(path)
