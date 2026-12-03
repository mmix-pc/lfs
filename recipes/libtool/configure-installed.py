"""Keep installed Libtool independent of the cross SDK's host paths."""

from pathlib import Path
import re
import sys

script = Path(sys.argv[1])
sdk = Path(sys.argv[2])
text = script.read_text()
for prefix in (str(sdk), str(sdk.resolve())):
    text = text.replace(prefix + "/bin/", "")

# Runtime lookup must describe the target filesystem, not the build SDK.
for name in ("sys_lib_search_path_spec", "compiler_lib_search_dirs"):
    text = re.sub(rf'^{name}="[^"]*"$', f'{name}="/usr/lib /lib"', text,
                  flags=re.MULTILINE)
if str(sdk) in text or str(sdk.resolve()) in text:
    raise SystemExit("Installed Libtool still references the build SDK")
script.write_text(text)
