#!/usr/bin/env python3
"""Populate an unmounted ext4 image from the production generation metadata."""

import csv
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile


def quote(value):
    # debugfs batch commands are line-oriented and use double-quoted arguments.
    if any(c in value for c in '\n\r\x00'):
        raise ValueError('Unsupported newline or NUL in filesystem path')
    return '"' + value.replace('\\', '\\\\').replace('"', '\\"') + '"'


def debugfs(image, commands, write=False):
    with tempfile.NamedTemporaryFile(mode='w', encoding='utf-8') as batch:
        batch.write('\n'.join(commands) + '\n')
        batch.flush()
        args = ['debugfs'] + (['-w'] if write else [])
        result = subprocess.run(args + ['-f', batch.name, str(image)],
                                text=True, capture_output=True, check=True)
    # debugfs can return zero after a command fails, so inspect its diagnostics.
    errors = [line for line in result.stderr.splitlines()
              if line and not line.startswith('debugfs ')]
    if errors:
        raise RuntimeError('\n'.join(errors))
    return result.stdout


def main():
    if len(sys.argv) != 5:
        raise SystemExit('Expected rootfs, manifest, output and size in MiB')
    root, manifest, output = map(Path, sys.argv[1:4])
    size = sys.argv[4]
    if not re.fullmatch(r'[1-9][0-9]*', size) or int(size) < 64:
        raise SystemExit('DISK_SIZE_MIB must be an integer of at least 64 MiB')
    with manifest.open() as stream:
        entries = [{k: json.loads(v) for k, v in row.items()}
                   for row in csv.DictReader(stream, delimiter='\t', quoting=csv.QUOTE_NONE)]
    with output.open('xb') as stream:
        stream.truncate(int(size) * 1024 * 1024)
    subprocess.run(['mke2fs', '-q', '-t', 'ext4', '-F', '-b', '4096', '-m', '0',
                    '-L', 'mmix-root', '-E',
                    'root_owner=0:0,lazy_itable_init=0,lazy_journal_init=0',
                    '-d', str(root), str(output)], check=True)
    commands = []
    for entry in entries:
        path = '/' if entry['path'] == '.' else '/' + entry['path']
        name = quote(path)
        if entry['type'] == 'char' and not os.path.lexists(root / entry['path']):
            major, minor = map(int, entry['target'].split(':'))
            parent, leaf = path.rsplit('/', 1)
            commands += [f'cd {quote(parent or "/")}',
                         f'mknod {quote(leaf)} c {major} {minor}', 'cd /']
        kind = {'file': 0o100000, 'dir': 0o040000, 'link': 0o120000,
                'char': 0o020000}[entry['type']]
        commands += [f'set_inode_field {name} uid 0',
                     f'set_inode_field {name} gid 0',
                     f'set_inode_field {name} mode 0{kind | entry["mode"]:o}']
    debugfs(output, commands, write=True)
    stats = debugfs(output, ['stat ' + quote('/' if e['path'] == '.' else '/' + e['path'])
                            for e in entries])
    records = re.findall(r'Inode: .*?(?=debugfs:|\Z)', stats, re.S)
    if len(records) != len(entries):
        raise RuntimeError('Incomplete ext4 metadata verification')
    for entry, record in zip(entries, records):
        mode = re.search(r'Mode:\s+0?([0-7]+)', record)
        owners = re.search(r'User:\s+(\d+)\s+Group:\s+(\d+)', record)
        if (not mode or int(mode[1], 8) != entry['mode'] or not owners
                or owners.groups() != ('0', '0')):
            raise RuntimeError(f'Incorrect ext4 metadata: {entry["path"]}')
    subprocess.run(['e2fsck', '-f', '-n', str(output)], check=True)
    output.chmod(0o644)
    print(f'ext4: verified ownership and modes of {len(entries)} entries')


if __name__ == '__main__':
    main()
