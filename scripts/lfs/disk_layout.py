"""Describe the GPT image layout and validate published boot metadata."""
import json
from pathlib import Path
import sys
import uuid

SECTOR_SIZE = 512
PARTITION_START = 2048
LINUX_FILESYSTEM = '0fc63daf-8483-4772-8e79-3d69d8477de4'
EFI_SYSTEM_PARTITION = 'c12a7328-f81f-11d2-ba4b-00a0c93ec93b'
ESP_SIZE_MIB = 64
ESP_LOADER = '/MMIX/GRUB/CORE.ELF'


def image_uuid(image, purpose):
    # Stable for one image identity; never attach two copies to the same guest.
    return str(uuid.uuid5(uuid.NAMESPACE_URL, f'mmix-lfs:images/{image}/{purpose}'))


def filesystem_size(size, mode):
    if mode not in ('grub', 'direct'):
        raise ValueError('Unsupported image boot mode')
    overhead = 2 + (ESP_SIZE_MIB if mode == 'grub' else 0)
    if size < overhead + 64:
        raise ValueError(f'DISK_SIZE_MIB must be at least {overhead + 64} for {mode} boot')
    return size - overhead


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
        return mode, 'rootfs.ext4', '/dev/vda', 'fw-cfg' if mode == 'grub' else 'direct'
    if metadata.get('version') == 2 and metadata.get('disk_file') == 'disk.img':
        return mode, 'disk.img', root_argument(metadata), 'fw-cfg' if mode == 'grub' else 'direct'
    if metadata.get('version') == 3 and metadata.get('disk_file') == 'disk.img':
        method = metadata.get('boot_method')
        if method != ('firmware-disk' if mode == 'grub' else 'direct'):
            raise ValueError('Invalid image boot method')
        if mode == 'grub':
            esp = metadata.get('esp', {})
            if (esp.get('partition') != 1 or esp.get('filesystem') != 'fat32'
                    or esp.get('loader') != ESP_LOADER
                    or str(uuid.UUID(esp.get('partuuid', ''))) != esp.get('partuuid')):
                raise ValueError('Invalid ESP metadata')
        return mode, 'disk.img', root_argument(metadata), method
    raise ValueError('Unsupported image boot metadata')


def read_instance(path):
    metadata = json.loads(path.read_text())
    mode, version = metadata.get('boot_mode'), metadata.get('version')
    if (version == 1 and mode == 'direct-ext4'
            or version == 2 and mode in ('direct-ext4', 'grub-ext4')):
        return mode, '/dev/vda', 'fw-cfg' if mode == 'grub-ext4' else 'direct'
    if version == 3 and mode in ('direct-ext4', 'grub-ext4'):
        return mode, root_argument(metadata), 'fw-cfg' if mode == 'grub-ext4' else 'direct'
    if version == 4 and mode in ('direct-ext4', 'grub-ext4'):
        method = metadata.get('boot_method')
        if method != ('firmware-disk' if mode == 'grub-ext4' else 'direct'):
            raise ValueError('Invalid instance boot method')
        return mode, root_argument(metadata), method
    raise ValueError('Unsupported instance metadata')


if __name__ == '__main__':
    try:
        command = sys.argv[1]
        if command == 'image':
            print(*read_image(Path(sys.argv[2])), sep='\t')
        elif command == 'instance':
            print(*read_instance(Path(sys.argv[2])), sep='\t')
        elif command == 'filesystem-size':
            print(filesystem_size(int(sys.argv[2]), sys.argv[3]))
        elif command == 'metadata':
            image, mode = sys.argv[2:]
            if mode not in ('grub', 'direct'):
                raise ValueError('Unsupported image boot mode')
            metadata = {'version': 3, 'boot_mode': mode, 'disk_layout': 'gpt-ext4',
                        'boot_method': 'firmware-disk' if mode == 'grub' else 'direct',
                        'disk_file': 'disk.img', 'root_partuuid': image_uuid(image, 'root')}
            if mode == 'grub':
                metadata['esp'] = {'partition': 1, 'filesystem': 'fat32',
                                   'partuuid': image_uuid(image, 'esp'), 'loader': ESP_LOADER}
            print(json.dumps(metadata, indent=2))
        else:
            raise ValueError('Unknown metadata command')
    except (ValueError, OSError) as error:
        raise SystemExit(str(error)) from error
