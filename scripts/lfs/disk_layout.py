"""Describe the GPT image layout and validate published boot metadata."""
import json
from pathlib import Path
import sys
import uuid

SECTOR_SIZE = 512
PARTITION_START = 2048
LINUX_FILESYSTEM = '0fc63daf-8483-4772-8e79-3d69d8477de4'


def image_uuid(image, purpose):
    # Stable for one image identity; never attach two copies to the same guest.
    return str(uuid.uuid5(uuid.NAMESPACE_URL, f'mmix-lfs:images/{image}/{purpose}'))


def root_argument(metadata):
    value = metadata.get('root_partuuid')
    if metadata.get('disk_layout') != 'gpt-ext4' or not isinstance(value, str):
        raise ValueError('Invalid GPT boot metadata')
    if str(uuid.UUID(value)) != value:
        raise ValueError('Invalid root partition UUID')
    return 'PARTUUID=' + value


def read_image(path):
    metadata = json.loads(path.read_text()) if path.exists() else {'version': 1, 'boot_mode': 'direct'}
    mode = metadata.get('boot_mode')
    if mode not in ('grub', 'direct'):
        raise ValueError('Unsupported image boot mode')
    if metadata.get('version') == 1:
        return mode, 'rootfs.ext4', '/dev/vda'
    if metadata.get('version') == 2 and metadata.get('disk_file') == 'disk.img':
        return mode, 'disk.img', root_argument(metadata)
    raise ValueError('Unsupported image boot metadata')


def read_instance(path):
    metadata = json.loads(path.read_text())
    mode, version = metadata.get('boot_mode'), metadata.get('version')
    if (version == 1 and mode == 'direct-ext4'
            or version == 2 and mode in ('direct-ext4', 'grub-ext4')):
        return mode, '/dev/vda'
    if version == 3 and mode in ('direct-ext4', 'grub-ext4'):
        return mode, root_argument(metadata)
    raise ValueError('Unsupported instance metadata')


if __name__ == '__main__':
    try:
        command = sys.argv[1]
        if command == 'image':
            print(*read_image(Path(sys.argv[2])), sep='\t')
        elif command == 'instance':
            print(*read_instance(Path(sys.argv[2])), sep='\t')
        elif command == 'metadata':
            image, mode = sys.argv[2:]
            if mode not in ('grub', 'direct'):
                raise ValueError('Unsupported image boot mode')
            print(json.dumps({'version': 2, 'boot_mode': mode, 'disk_layout': 'gpt-ext4',
                              'disk_file': 'disk.img', 'root_partuuid': image_uuid(image, 'root')}, indent=2))
        else:
            raise ValueError('Unknown metadata command')
    except (ValueError, OSError) as error:
        raise SystemExit(str(error)) from error
