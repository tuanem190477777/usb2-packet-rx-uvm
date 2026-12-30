#!/usr/bin/env bash
# Downloads the design under test at the verified commit into ../rtl.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"

REPO="https://github.com/nguyenquanicd/023_USB20_Controller"
COMMIT="c34320566c5336a8c21b82ad209e3a407f085f9f"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

git -C "$WORK" init -q
git -C "$WORK" fetch -q --depth 1 "$REPO" "$COMMIT"

mkdir -p ../rtl
for file in rtl/m_usb2_crc5.sv rtl/m_usb2_crc16.sv rtl/m_usb2_lnkrx.sv LICENSE; do
  git -C "$WORK" show "$COMMIT:$file" > "../rtl/$(basename "$file")"
done
echo "Design files are in rtl/"
