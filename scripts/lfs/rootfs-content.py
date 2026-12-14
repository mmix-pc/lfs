"""Select package payloads and merge immutable rootfs generations."""

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess


def fail(message):
    raise ValueError(message)


def guest_path(value):
    if value == ".":
        return value
    # Tree-selected resources may contain spaces, but not control characters.
    if not re.fullmatch(r"[A-Za-z0-9 ._+@~:/()\[\]-]+", value):
        fail(f"invalid guest path: {value}")
    if value.startswith("/") or any(p in ("", ".", "..") for p in value.split("/")):
        fail(f"invalid guest path: {value}")
    return value


def mode(value):
    if not re.fullmatch(r"[0-7]{4}", value):
        fail(f"invalid mode: {value}")
    return int(value, 8)


def record(kind, path, permissions, source=None, target=None):
    return dict(type=kind, path=guest_path(path), mode=permissions,
                source=source, target=target)


def source_path(stage, name):
    name = guest_path(name)
    path = stage / name
    # Never traverse a stage symlink, including an in-stage alias directory.
    for parent in PurePosixPath(name).parents:
        if (stage / str(parent)).is_symlink():
            fail(f"source traverses a symlink: {name}")
    return path


def read_rules(rules, stage=None):
    explicit, trees, excluded, overrides = {}, [], [], {}
    if not rules.exists():
        return []
    for number, line in enumerate(rules.read_text().splitlines(), 1):
        fields = line.split()
        if not fields or fields[0].startswith("#"):
            continue
        op = fields[0]
        where = f"{rules}:{number}"
        if len(fields) < 2:
            fail(f"{where}: missing path")
        path = guest_path(fields[1])
        if op == "tree" and len(fields) == 2 and stage is not None:
            trees.append(path)
            continue
        if op == "exclude" and len(fields) == 2 and stage is not None:
            excluded.append(path)
            continue
        if op == "mode" and len(fields) == 3 and stage is not None:
            if path in overrides:
                fail(f"{where}: duplicate mode override: {path}")
            overrides[path] = mode(fields[2])
            continue
        if path in explicit:
            fail(f"{where}: duplicate declaration: {path}")
        if op == "dir" and len(fields) == 3:
            entry = record(op, path, mode(fields[2]))
        elif op == "file" and len(fields) in (3, 4) and stage is not None:
            source = fields[3] if len(fields) == 4 else path
            file = source_path(stage, source)
            if file.is_symlink() or not file.is_file():
                fail(f"{where}: missing regular source: {source}")
            entry = record(op, path, mode(fields[2]), source=source)
        elif op == "link" and len(fields) == 4 and mode(fields[2]) == 0o777:
            target = fields[3]
            if target.startswith("/") or "\x00" in target:
                fail(f"{where}: expected a relative link target")
            entry = record(op, path, 0o777, target=target)
        elif op == "char" and len(fields) == 4:
            if not re.fullmatch(r"[0-9]+:[0-9]+", fields[3]):
                fail(f"{where}: invalid device numbers")
            major, minor = map(int, fields[3].split(":"))
            if major >= 4096 or minor >= 1048576:
                fail(f"{where}: device numbers out of range")
            entry = record(op, path, mode(fields[2]), target=fields[3])
        else:
            fail(f"{where}: invalid rule: {line}")
        explicit[path] = entry

    selected = {}
    for name in trees:
        directory = source_path(stage, name)
        if directory.is_symlink() or not directory.is_dir():
            fail(f"{rules}: missing tree: {name}")
        for file in [directory, *directory.rglob("*")]:
            path = file.relative_to(stage).as_posix()
            if any(path == x or path.startswith(x + "/") for x in excluded):
                continue
            guest_path(path)
            if file.is_symlink():
                target = str(file.readlink())
                if target.startswith("/"):
                    fail(f"{rules}: absolute stage symlink: {path}")
                entry = record("link", path, 0o777, target=target)
            elif file.is_dir():
                entry = record("dir", path, 0o755)
            elif file.is_file():
                permissions = 0o755 if file.stat().st_mode & 0o111 else 0o644
                entry = record("file", path, permissions, source=path)
            else:
                fail(f"{rules}: unsupported stage object: {path}")
            if path in selected and selected[path] != entry:
                fail(f"{rules}: conflicting tree selection: {path}")
            selected[path] = entry
    # Exclusions affect trees, not explicit entries; explicit files can reinclude
    # a runtime library from an otherwise excluded development directory.
    for path, entry in explicit.items():
        if path in selected and selected[path] != entry:
            fail(f"{rules}: conflicting explicit selection: {path}")
        selected[path] = entry
    for path, permissions in overrides.items():
        if path not in selected or selected[path]["type"] == "link":
            fail(f"{rules}: mode override has no file or directory: {path}")
        selected[path]["mode"] = permissions
    return list(selected.values())


def complete_directories(entries):
    by_path = {e["path"]: e for e in entries}
    for entry in list(by_path.values()):
        for parent in PurePosixPath(entry["path"]).parents:
            path = str(parent)
            if path in by_path and by_path[path]["type"] != "dir":
                fail(f"{entry['path']}: parent is not a directory: {path}")
            if path not in by_path:
                by_path[path] = record("dir", path, 0o755)
                by_path[path]["implicit"] = True
    if "." not in by_path:
        by_path["."] = record("dir", ".", 0o755)
        by_path["."]["implicit"] = True
    return sorted(by_path.values(), key=lambda e: (len(PurePosixPath(e["path"]).parts), e["path"]))


def write_tree(entries, tree, source_roots):
    tree.mkdir()
    for entry in entries:
        path = tree / entry["path"]
        kind = entry["type"]
        if kind == "dir":
            path.mkdir(exist_ok=True)
        elif kind == "file":
            source = source_path(source_roots[entry["owner"]], entry["source"])
            if source.is_symlink() or not source.is_file():
                fail(f"missing regular payload: {source}")
            shutil.copyfile(source, path)
            entry["sha256"] = hashlib.sha256(path.read_bytes()).hexdigest()
            path.chmod(entry["mode"])
        elif kind == "link":
            path.symlink_to(entry["target"])
    # Restrictive directory modes must not prevent installing their contents.
    for entry in reversed(entries):
        if entry["type"] == "dir":
            (tree / entry["path"]).chmod(entry["mode"])


def save_manifest(entries, path):
    # JSON values in TSV cells keep ownership, source and link metadata explicit.
    columns = ("path", "type", "mode", "owner", "source", "target", "sha256", "implicit")
    with path.open("w") as out:
        out.write("\t".join(columns) + "\n")
        for entry in sorted(entries, key=lambda e: e["path"]):
            out.write("\t".join(json.dumps(entry.get(k), ensure_ascii=True) for k in columns) + "\n")


def load_manifest(path):
    with path.open() as stream:
        columns = next(stream).rstrip("\n").split("\t")
        return [dict(zip(columns, map(json.loads, line.rstrip("\n").split("\t")), strict=True))
                for line in stream]


def prepare(args):
    work = args.work.resolve()
    stage = (work / "stage").resolve(strict=True)
    if not stage.is_dir():
        fail(f"missing package stage: {stage}")
    entries = complete_directories(read_rules(args.rules, stage))
    for entry in entries:
        entry["owner"] = args.package
    write_tree(entries, work / "rootfs", {args.package: stage})
    save_manifest(entries, work / "rootfs-manifest.tsv")
    digest = hashlib.sha256(args.rules.read_bytes()).hexdigest() if args.rules.exists() else None
    (work / "rootfs-selection.json").write_text(json.dumps({"rules_sha256": digest}) + "\n")


def assemble(args):
    merged, roots = {}, {}

    def add(entry):
        path = guest_path(entry["path"])
        previous = merged.get(path)
        if previous is not None:
            if previous["type"] == entry["type"] == "dir":
                if previous.get("implicit"):
                    merged[path] = entry
                elif not entry.get("implicit") and previous["mode"] != entry["mode"]:
                    fail(f"directory mode conflict: {path}: {previous['owner']} / {entry['owner']}")
                return
            fail(f"path conflict: {path}: {previous['owner']} / {entry['owner']}")
        merged[path] = entry

    packages = args.packages
    if len(packages) != len(set(packages)):
        fail("duplicate selected package")
    for package in sorted(packages):
        if not re.fullmatch(r"[a-z0-9][a-z0-9+-]*", package):
            fail(f"invalid package name: {package}")
        # Pin the generation selected by stage, including persistent build roots.
        work = (args.build / "packages" / package / "stage").resolve(strict=True).parent
        rules = args.recipes / package / "rootfs.list"
        if not rules.is_file():
            fail(f"selected package has no production rules: {package}")
        selection = json.loads((work / "rootfs-selection.json").read_text())
        if selection["rules_sha256"] != hashlib.sha256(rules.read_bytes()).hexdigest():
            fail(f"production rules changed; rebuild package: {package}")
        roots[package] = work / "rootfs"
        for entry in load_manifest(work / "rootfs-manifest.tsv"):
            if entry["owner"] != package:
                fail(f"incorrect package owner: {package}")
            # Production sources always refer to the package's selected tree.
            if entry["type"] == "file":
                source = source_path(roots[package], entry["path"])
                if source.is_symlink() or hashlib.sha256(source.read_bytes()).hexdigest() != entry["sha256"]:
                    fail(f"changed package payload: {package}/{entry['path']}")
                entry["source"] = entry["path"]
            elif entry["type"] == "link":
                source = source_path(roots[package], entry["path"])
                if not source.is_symlink() or str(source.readlink()) != entry["target"]:
                    fail(f"changed package link: {package}/{entry['path']}")
            add(entry)
    if args.image_content:
        roots["@image"] = (args.image_content / "stage").resolve(strict=True)
        for entry in read_rules(args.image_content / "rootfs.list", roots["@image"]):
            entry["owner"] = "@image"
            add(entry)
    entries = complete_directories(list(merged.values()))
    for entry in entries:
        entry.setdefault("owner", "@implicit")
    tree = args.output / "tree"
    write_tree(entries, tree, roots)
    # Texinfo's menu must describe this image, not an individual package stage.
    if args.info_index_tool:
        index = tree / "usr/share/info/dir"
        index.unlink(missing_ok=True)
        tool = args.info_index_tool
        for manual in sorted(index.parent.glob("*.info")):
            subprocess.run([str(tool), "--dir-file=" + str(index), str(manual)],
                           check=True, env={**os.environ, "LC_ALL": "C"})
        if index.is_file():
            index.chmod(0o644)
            entries = [e for e in entries if e["path"] != "usr/share/info/dir"]
            entry = record("file", "usr/share/info/dir", 0o644)
            entry.update(owner="@info-index", sha256=hashlib.sha256(index.read_bytes()).hexdigest())
            entries.append(entry)
    root = tree.resolve()
    for entry in entries:
        if entry["type"] != "link":
            continue
        path = tree / entry["path"]
        if entry["path"] == "etc/mtab" and entry["target"] == "../proc/self/mounts":
            continue
        try:
            resolved = path.resolve(strict=True)
        except (OSError, RuntimeError) as exc:
            fail(f"unresolved link: {entry['path']}: {exc}")
        if not resolved.is_relative_to(root):
            fail(f"link escapes rootfs: {entry['path']}")
    save_manifest(entries, args.output / "manifest.tsv")
    with (args.output / "devices.tsv").open("w") as out:
        for entry in entries:
            if entry["type"] == "char":
                out.write(f"char {entry['path']} {entry['mode']:04o} {entry['target']}\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("prepare")
    p.add_argument("--package", required=True)
    p.add_argument("--rules", type=Path, required=True)
    p.add_argument("--work", type=Path, required=True)
    p = sub.add_parser("assemble")
    p.add_argument("--build", type=Path, required=True)
    p.add_argument("--recipes", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--info-index-tool", type=Path)
    p.add_argument("--image-content", type=Path)
    p.add_argument("packages", nargs="+")
    args = parser.parse_args()
    try:
        {"prepare": prepare, "assemble": assemble}[args.command](args)
    except (ValueError, OSError) as exc:
        parser.exit(1, f"rootfs: {exc}\n")


if __name__ == "__main__":
    main()
