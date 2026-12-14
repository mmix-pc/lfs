"""Wrap a verified ext4 filesystem in a single-partition GPT disk image."""
import json
from pathlib import Path
import subprocess
import sys

from disk_layout import image_uuid, LINUX_FILESYSTEM, PARTITION_START, SECTOR_SIZE


def main():
    if len(sys.argv) != 5:
        raise ValueError('Expected filesystem, disk output, image name and size in MiB')
    source, output = map(Path, sys.argv[1:3])
    image, size = sys.argv[3], int(sys.argv[4])
    length = source.stat().st_size
    if size < 66 or length != (size - 2) * 1024 * 1024:
        raise ValueError('GPT requires a filesystem two MiB smaller than the disk (minimum 66 MiB)')
    with output.open('xb') as stream:
        stream.truncate(size * 1024 * 1024)
    partition_uuid = image_uuid(image, 'root')
    table = (f'label: gpt\nlabel-id: {image_uuid(image, "disk")}\nunit: sectors\n'
             f'start={PARTITION_START}, size={length // SECTOR_SIZE}, '
             f'type={LINUX_FILESYSTEM}, uuid={partition_uuid}, name="mmix-root"\n')
    subprocess.run(['sfdisk', '--no-reread', '--no-tell-kernel', str(output)],
                   input=table, text=True, check=True)
    # Copy only filesystem data; GPT metadata occupies the reserved ends.
    subprocess.run(['dd', f'if={source}', f'of={output}', 'bs=1M', 'seek=1',
                    'conv=notrunc,sparse', 'status=none'], check=True)
    subprocess.run(['sfdisk', '--verify', str(output)], check=True)
    result = json.loads(subprocess.check_output(['sfdisk', '--json', str(output)], text=True))['partitiontable']
    partitions = result['partitions']
    if (result['label'] != 'gpt' or result['sectorsize'] != SECTOR_SIZE or len(partitions) != 1
            or partitions[0]['start'] != PARTITION_START
            or partitions[0]['size'] != length // SECTOR_SIZE
            or partitions[0]['uuid'].lower() != partition_uuid
            or partitions[0]['type'].lower() != LINUX_FILESYSTEM):
        raise ValueError('Generated GPT does not match the image layout')
    output.chmod(0o644)
    print(f'GPT: verified root partition {partition_uuid}')


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError) as error:
        raise SystemExit(str(error)) from error
