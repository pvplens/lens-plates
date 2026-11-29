#!/usr/bin/env bash
# Builds dist/Lens-Plates-<version>.zip with LensPlates/ at the top, ready for CurseForge.
set -euo pipefail
cd "$(dirname "$0")"
version=$(sed -n 's/^## Version: *//p' LensPlates/LensPlates.toc | tr -d '\r')
mkdir -p dist
out="dist/Lens-Plates-$version.zip"
rm -f "$out"
zip -rqX "$out" LensPlates -x '*.DS_Store'
echo "$out"
