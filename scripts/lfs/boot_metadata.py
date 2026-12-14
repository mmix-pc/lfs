"""Create and validate image and instance boot metadata."""
import hashlib
import json
from pathlib import Path
import sys
import uuid

from disk_layout import ESP_LOADER, image_uuid


def root_argument(metadata):
    value = metadata.get('root_partuuid')
    if metadata.get('disk_layout') != 'gpt-ext4' or not isinstance(value, str):
        raise ValueError('Invalid GPT boot metadata')
    if str(uuid.UUID(value)) != value:
        raise ValueError('Invalid root partition UUID')
    return 'PARTUUID=' + value


def read_image(path):
    if not path.exists():
        raise ValueError('Missing image boot metadata; rebuild with make image')
    metadata = json.loads(path.read_text())
    if metadata.get('version') != 3:
        raise ValueError('Unsupported image metadata version; rebuild with make image')
    mode = metadata.get('boot_mode')
    if mode not in ('grub', 'direct'):
        raise ValueError('Unsupported image boot mode')
    if metadata.get('disk_file') == 'disk.img':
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
    if version != 4:
        raise ValueError('Unsupported instance metadata version; preserve guest data and '
                         'recreate the instance from a rebuilt image')
    if mode in ('direct-ext4', 'grub-ext4'):
        method = metadata.get('boot_method')
        if method != ('firmware-disk' if mode == 'grub-ext4' else 'direct'):
            raise ValueError('Invalid instance boot method')
        return mode, root_argument(metadata), method
    raise ValueError('Unsupported instance metadata')


def image_metadata(image, mode):
    if mode not in ('grub', 'direct'):
        raise ValueError('Unsupported image boot mode')
    metadata = {'version': 3, 'boot_mode': mode, 'disk_layout': 'gpt-ext4',
                'boot_method': 'firmware-disk' if mode == 'grub' else 'direct',
                'disk_file': 'disk.img', 'root_partuuid': image_uuid(image, 'root')}
    if mode == 'grub':
        metadata['esp'] = {'partition': 1, 'filesystem': 'fat32',
                           'partuuid': image_uuid(image, 'esp'), 'loader': ESP_LOADER}
    return metadata


def digest(path):
    result = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            result.update(chunk)
    return result.hexdigest()


def create_instance(path, image, mode, root_device, boot_method):
    if mode not in ('grub', 'direct'):
        raise ValueError('Unsupported instance boot mode')
    if boot_method != ('firmware-disk' if mode == 'grub' else 'direct'):
        raise ValueError('Invalid instance boot method')
    if not root_device.startswith('PARTUUID='):
        raise ValueError('Instance root must use a GPT partition UUID')
    metadata = {
        'version': 4, 'boot_mode': mode + '-ext4', 'image': image,
        'boot_method': boot_method, 'disk_layout': 'gpt-ext4',
        'root_partuuid': root_device.removeprefix('PARTUUID='),
        'kernel_sha256': digest(path / 'vmlinux'),
        'base_sha256': digest(path / 'base.raw')
    }
    root_argument(metadata)
    if mode == 'grub':
        metadata['firmware_sha256'] = digest(path / 'firmware.bin')
    (path / 'instance.json').write_text(json.dumps(metadata, indent=2) + '\n')


def verify_instance(path, boot_mode):
    metadata = json.loads((path / 'instance.json').read_text())
    artifacts = [('vmlinux', 'kernel_sha256'), ('base.raw', 'base_sha256')]
    if metadata['boot_mode'] == 'grub-ext4' and boot_mode == 'grub':
        artifacts.append(('firmware.bin', 'firmware_sha256'))
    for name, key in artifacts:
        if digest(path / name) != metadata.get(key):
            raise ValueError(f'Instance snapshot changed: {name}')


def verify_backing(metadata):
    if (metadata.get('backing-filename') != 'base.raw'
            or metadata.get('backing-filename-format') != 'raw'):
        raise ValueError('Unexpected instance backing file')


if __name__ == '__main__':
    try:
        command = sys.argv[1]
        if command == 'image':
            print(*read_image(Path(sys.argv[2])), sep='\t')
        elif command == 'instance':
            print(*read_instance(Path(sys.argv[2])), sep='\t')
        elif command == 'metadata':
            print(json.dumps(image_metadata(*sys.argv[2:]), indent=2))
        elif command == 'create-instance':
            create_instance(Path(sys.argv[2]), *sys.argv[3:])
        elif command == 'verify-instance':
            verify_instance(Path(sys.argv[2]), sys.argv[3])
        elif command == 'verify-backing':
            verify_backing(json.load(sys.stdin))
        else:
            raise ValueError('Unknown metadata command')
    except (ValueError, OSError) as error:
        raise SystemExit(str(error)) from error
