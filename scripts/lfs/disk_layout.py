"""Define the GPT image layout, capacity and stable identifiers."""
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


if __name__ == '__main__':
    try:
        if sys.argv[1] != 'filesystem-size':
            raise ValueError('Unknown disk layout command')
        print(filesystem_size(int(sys.argv[2]), sys.argv[3]))
    except (ValueError, OSError) as error:
        raise SystemExit(str(error)) from error
