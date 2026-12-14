"""Validate and read pinned package sources without fetching them."""

import argparse
import csv
from pathlib import Path
import re
from urllib.parse import urlsplit


COLUMNS = ("name", "kind", "version", "url", "algorithm", "digest", "revision")
IDENTIFIER = re.compile(r"[a-z0-9][a-z0-9+-]*")


def identifier(value):
    if not IDENTIFIER.fullmatch(value):
        raise ValueError(f"invalid source or package name: {value!r}")
    return value


def validate(row, location):
    identifier(row["name"])
    for key, value in row.items():
        if not value or any(c.isspace() for c in value):
            raise ValueError(f"{location}: empty or whitespace-containing {key}")
    url = urlsplit(row["url"])
    if (url.scheme not in ("http", "https") or not url.netloc
            or url.username is not None or url.query or url.fragment
            or not url.path or url.path.endswith("/")):
        raise ValueError(f"{location}: expected an upstream HTTP(S) source URL")
    if row["kind"] == "archive":
        length = {"md5": 32, "sha256": 64}.get(row["algorithm"])
        if length is None or not re.fullmatch(rf"[0-9a-f]{{{length}}}", row["digest"]):
            raise ValueError(f"{location}: invalid archive algorithm or digest")
        if row["version"] == "-" or row["revision"] != "-":
            raise ValueError(f"{location}: archives require a version and no Git revision")
    elif row["kind"] == "git":
        if not re.fullmatch(r"[0-9a-f]{40}", row["revision"]):
            raise ValueError(f"{location}: expected a pinned Git commit")
        if row["algorithm"] != "-" or row["digest"] != "-":
            raise ValueError(f"{location}: Git sources do not use archive checksums")
    else:
        raise ValueError(f"{location}: unknown source kind: {row['kind']}")
    return row


def read_manifest(path):
    columns = COLUMNS
    result, seen = [], set()
    with path.open(newline="") as stream:
        reader = csv.reader(stream, delimiter="\t")
        if tuple(next(reader, [])) != columns:
            raise ValueError(f"{path}: invalid source manifest header")
        for fields in reader:
            if not fields or fields[0].startswith("#"):
                continue
            location = f"{path}:{reader.line_num}"
            if len(fields) != len(columns):
                raise ValueError(f"{location}: expected {len(columns)} tab-separated fields")
            row = dict(zip(columns, fields))
            validate(row, location)
            if row["name"] in seen:
                raise ValueError(f"{location}: duplicate source name: {row['name']}")
            seen.add(row["name"])
            result.append(row)
    if not result:
        raise ValueError(f"{path}: empty source manifest")
    return result


def all_sources(root):
    result, owners = [], {}
    for path in sorted((root / "recipes").glob("*/sources.tsv")):
        identifier(path.parent.name)
        for row in read_manifest(path):
            name = row["name"]
            if name in owners:
                raise ValueError(f"duplicate source name {name}: {owners[name]} and {path}")
            owners[name] = path
            result.append(row)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parent.parent)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("list", help="validate all pins and print normalized TSV rows")
    archive = commands.add_parser("archive", help="read an archive pin owned by one package")
    archive.add_argument("package")
    archive.add_argument("name", nargs="?")
    args = parser.parse_args()
    try:
        if args.command == "list":
            # Validate the complete collection before emitting anything.
            rows = all_sources(args.root)
            for row in rows:
                print("\t".join(row[column] for column in COLUMNS))
        else:
            owner = identifier(args.package)
            name = identifier(args.name or owner)
            path = args.root / "recipes" / owner / "sources.tsv"
            rows = read_manifest(path)
            matches = [row for row in rows if row["name"] == name]
            if not matches or matches[0]["kind"] != "archive":
                raise ValueError(f"{path}: missing archive pin: {name}")
            row = matches[0]
            print(row["url"], row["algorithm"], row["digest"], sep="\t")
    except (ValueError, OSError) as exc:
        parser.exit(1, f"sources: {exc}\n")


if __name__ == "__main__":
    main()
