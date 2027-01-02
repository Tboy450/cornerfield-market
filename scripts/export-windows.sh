#!/usr/bin/env bash
# Build CornerfieldMarket.exe. Godot must match the installed export templates.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
out="${1:-$root/../builds/CornerfieldMarket.exe}"
mkdir -p "$(dirname "$out")"
godot --headless --path "$root" --import
godot --headless --path "$root" --export-release "Windows Desktop" "$out"
echo "Wrote $out"
