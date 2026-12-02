#!/bin/bash
# Deletes the built copies of GChat in build/ and removes them from the
# Launch Services register, so that Spotlight offers only the installed copy
# (development.md, "Remove build copies").
#
#   scripts/clean-build-copies.sh
#
# Deletes the Debug app, the exported release app and the copy that the
# archive step leaves, if a release stopped before deleting it. The rest of
# build/, including the build caches, stays. The next build brings the Debug
# copy back.
set -euo pipefail

LS=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

cd "$(dirname "$0")/.."
root=$(pwd)

copies=(
    "build/Build/Products/Debug/GChat.app"
    "build/release/export/GChat.app"
    "build/release-derived/Build/Intermediates.noindex/ArchiveIntermediates/GChat/InstallationBuildProductsLocation/Applications/GChat.app"
)

if pgrep -f "$root/build/.*/GChat.app/Contents/MacOS/GChat" >/dev/null; then
    echo "A copy of GChat from build/ is running. Quit it, then run this again." >&2
    exit 1
fi

for copy in "${copies[@]}"; do
    if [ -e "$copy" ]; then
        rm -rf "$copy"
        echo "Deleted: $copy"
    fi
    # Also for a copy that is already gone: its entry can stay in the register.
    "$LS" -u "$root/$copy" 2>/dev/null || true
done
rmdir build/release/export 2>/dev/null || true

echo
echo "Copies of GChat in the register:"
"$LS" -dump | sed -nE 's/^path: +(.*GChat\.app) \(0x[0-9a-f]+\)$/  \1/p' | sort -u
