"""Build a GPT ext4 root disk, with a firmware boot ESP for GRUB images."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

import _bootstrap
from mmix_lfs.disk_layout import (image_uuid, filesystem_size, LINUX_FILESYSTEM,
                         EFI_SYSTEM_PARTITION, ESP_SIZE_MIB, ESP_LOADER,
                         PARTITION_START, SECTOR_SIZE)


def copy_partition(source, output, start):
    subprocess.run(['dd', f'if={source}', f'of={output}', 'bs=1M',
                    f'seek={start * SECTOR_SIZE // (1024 * 1024)}',
                    'conv=notrunc,sparse', 'status=none'], check=True)


def make_esp(directory, core, image):
    esp = directory / 'esp.fat'
    with esp.open('xb') as stream:
        stream.truncate(ESP_SIZE_MIB * 1024 * 1024)
    volume_id = image_uuid(image, 'esp').replace('-', '')[-8:]
    subprocess.run(['mkfs.fat', '-F', '32', '-S', '512', '-s', '1',
                    '-n', 'MMIXBOOT', '-i', volume_id, str(esp)], check=True)
    subprocess.run(['mmd', '-i', str(esp), '::/MMIX', '::/MMIX/GRUB'], check=True)
    subprocess.run(['mcopy', '-i', str(esp), str(core), '::' + ESP_LOADER], check=True)
    subprocess.run(['fsck.fat', '-n', str(esp)], check=True)
    # Verify the actual FAT file, not just successful tool exit statuses.
    extracted = directory / 'core.elf'
    subprocess.run(['mcopy', '-i', str(esp), '::' + ESP_LOADER, str(extracted)], check=True)
    if extracted.read_bytes() != core.read_bytes():
        raise ValueError('ESP loader differs from the selected GRUB core')
    return esp


def main():
    if len(sys.argv) not in (5, 6):
        raise ValueError('Expected filesystem, disk output, image name, size in MiB and optional GRUB core')
    source, output = map(Path, sys.argv[1:3])
    image, size = sys.argv[3], int(sys.argv[4])
    core = Path(sys.argv[5]) if len(sys.argv) == 6 else None
    length = source.stat().st_size
    expected = filesystem_size(size, 'grub' if core else 'direct') * 1024 * 1024
    if length != expected:
        raise ValueError('Filesystem size does not match the selected GPT disk layout')
    if core and (not core.is_file() or not core.stat().st_size):
        raise ValueError('Missing or empty GRUB core for ESP')
    partitions = []
    root_start = PARTITION_START
    if core:
        esp_sectors = ESP_SIZE_MIB * 1024 * 1024 // SECTOR_SIZE
        partitions.append({'start': PARTITION_START, 'size': esp_sectors,
                           'type': EFI_SYSTEM_PARTITION, 'uuid': image_uuid(image, 'esp'),
                           'name': 'mmix-boot'})
        root_start += esp_sectors
    partitions.append({'start': root_start, 'size': length // SECTOR_SIZE,
                       'type': LINUX_FILESYSTEM, 'uuid': image_uuid(image, 'root'),
                       'name': 'mmix-root'})
    with output.open('xb') as stream:
        stream.truncate(size * 1024 * 1024)
    table = f'label: gpt\nlabel-id: {image_uuid(image, "disk")}\nunit: sectors\n'
    for partition in partitions:
        table += ', '.join(f'{key}={value}' for key, value in partition.items()) + '\n'
    subprocess.run(['sfdisk', '--no-reread', '--no-tell-kernel', str(output)],
                   input=table, text=True, check=True)
    copy_partition(source, output, root_start)
    if core:
        with tempfile.TemporaryDirectory(prefix='.esp-', dir=output.parent) as temporary:
            esp = make_esp(Path(temporary), core, image)
            copy_partition(esp, output, PARTITION_START)
    subprocess.run(['sfdisk', '--verify', str(output)], check=True)
    result = json.loads(subprocess.check_output(['sfdisk', '--json', str(output)], text=True))['partitiontable']
    if (result['label'] != 'gpt' or result['sectorsize'] != SECTOR_SIZE
            or result['id'].lower() != image_uuid(image, 'disk')
            or len(result['partitions']) != len(partitions)):
        raise ValueError('Generated GPT does not match the image layout')
    for actual, expected_partition in zip(result['partitions'], partitions):
        if any(str(actual[key]).lower() != str(value).lower()
               for key, value in expected_partition.items()):
            raise ValueError('Generated partition does not match the image layout')
    output.chmod(0o644)
    print(f'GPT: verified {len(partitions)} partitions for {image}')


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError) as error:
        raise SystemExit(str(error)) from error
