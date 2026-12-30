#!/usr/bin/env bash
# Usage: bash run_xrun.sh [smoke|token|data|error|random|reset|full|issue] [seed] [more xrun options]
# Example: bash run_xrun.sh full 1 +define+USB_RX_16BIT
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"

TEST="${1:-full}"
SEED="${2:-1}"

xrun -64bit -sv -uvm -access +rwc -coverage all -covoverwrite \
  -seed "$SEED" -f filelist.f -top tb_top \
  +UVM_TESTNAME="usb_rx_${TEST}_test" \
  -l "${TEST}_${SEED}.log" "${@:3}"
