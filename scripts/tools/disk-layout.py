"""Command-line interface for disk layout."""
import sys

import _bootstrap
from mmix_lfs.disk_layout import filesystem_size


if __name__ == '__main__':
    try:
        if sys.argv[1] != 'filesystem-size':
            raise ValueError('Unknown disk layout command')
        print(filesystem_size(int(sys.argv[2]), sys.argv[3]))
    except (ValueError, OSError) as error:
        raise SystemExit(str(error)) from error
