"""Combine pinned Git sources with offline release bootstrap inputs."""

from pathlib import Path
import shutil
import subprocess
import sys

project, checkout, release, destination = map(Path, sys.argv[1:])
sys.path.insert(0, str(project / "scripts/tools"))
from sources import read_manifest

pins = read_manifest(project / "recipes/grub/sources.tsv")
pin = next(row for row in pins if row["name"] == "grub")
revision = pin["revision"]
actual = subprocess.check_output(
    ["git", "-C", str(checkout), "rev-parse", revision + "^{commit}"], text=True
).strip()
if actual != revision:
    raise SystemExit("GRUB checkout does not contain the pinned commit; run make fetch")

# Export committed content only, without touching the checkout or its worktree.
with subprocess.Popen(
    ["git", "-C", str(checkout), "archive", revision], stdout=subprocess.PIPE
) as archive:
    subprocess.run(["tar", "-x", "-C", str(destination)], stdin=archive.stdout, check=True)
    archive.stdout.close()
    if archive.wait():
        raise SystemExit("Failed to export GRUB source")

# Upstream Git omits gnulib, Unicode and other release bootstrap inputs.
# Never replace a Git-tracked file with the release copy.
for source in sorted(release.rglob("*")):
    target = destination / source.relative_to(release)
    if target.exists() or target.is_symlink():
        continue
    if source.is_dir():
        target.mkdir(parents=True, exist_ok=True)
    elif source.is_symlink():
        target.symlink_to(source.readlink())
    else:
        shutil.copy2(source, target)

# Retain the complete macro and license from the checksum-verified release.
macros = (release / "aclocal.m4").read_text()
marker = "#    https://www.gnu.org/software/autoconf-archive/ax_check_link_flag.html"
start = macros.rfind("# =====", 0, macros.index(marker))
end = macros.index("])dnl AX_CHECK_LINK_FLAGS", start) + len("])dnl AX_CHECK_LINK_FLAGS")
if start < 0:
    raise SystemExit("Missing bootstrap macro license header")
(destination / "m4/ax_check_link_flag.m4").write_text(macros[start:end] + "\n")
(destination.parent / "source-revision.txt").write_text(revision + "\n")
