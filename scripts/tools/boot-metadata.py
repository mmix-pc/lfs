"""Command-line interface for boot metadata."""
import json
from pathlib import Path
import sys

import _bootstrap
from mmix_lfs.boot_metadata import (
    create_instance, image_metadata, read_image, read_instance,
    verify_backing, verify_instance,
)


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
            verify_instance(Path(sys.argv[2]))
        elif command == 'verify-backing':
            verify_backing(json.load(sys.stdin))
        else:
            raise ValueError('Unknown metadata command')
    except (ValueError, OSError) as error:
        raise SystemExit(str(error)) from error
