#!/usr/bin/env bash
# Builds dist/Lens-Plates-<version>.zip with LensPlates/ at the top, ready for CurseForge.
# Only the addon folder ships (plus LICENSE inside it); the probe, tests and tools don't.
set -euo pipefail
cd "$(dirname "$0")"
version=$(sed -n 's/^## Version: *//p' LensPlates/LensPlates.toc | tr -d '\r')
mkdir -p dist
out="$PWD/dist/Lens-Plates-$version.zip"
rm -f "$out"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
cp -R LensPlates "$stage/LensPlates"
cp LICENSE "$stage/LensPlates/LICENSE.txt"
(cd "$stage" && zip -rqX "$out" LensPlates -x '*.DS_Store')
echo "dist/Lens-Plates-$version.zip"
