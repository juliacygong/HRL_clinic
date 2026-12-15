#!/usr/bin/env bash
# Run on the lab server: pack everything the laptop needs into riscq_site_visit_bundle.tar.gz (next to this script).
set -euo pipefail
L="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$L/../../../.." && pwd)"
BUILD=risc-q/build/riscvsoc-bd-qick-2loop-s32st-spread
STAGE="$(mktemp -d)"; trap 'rm -rf "$STAGE"' EXIT
T="$STAGE/riscq_site_visit"; R="$T/HRL_clinic"
mkdir -p "$R/qick_lib" "$R/risc-q/board-bringup" "$R/$BUILD/bd/riscq_bd/hw_handoff"
cp "$L/install_arch.sh" "$L/README.txt" "$T/"
rsync -a --exclude '__pycache__' --exclude '*.bit' "$REPO/qick_lib/qick" "$R/qick_lib/"
rsync -a --exclude '__pycache__' "$REPO/risc-q/software" "$R/risc-q/"
cp "$REPO/risc-q/board-bringup/bringup.py" "$REPO/risc-q/board-bringup/LMK04828_500.0.txt" "$R/risc-q/board-bringup/"
rsync -a --exclude '__pycache__' --exclude 'build' --exclude 'laptop' --exclude '.ipynb_checkpoints' \
    "$REPO/risc-q/board-bringup/site_visit_demo" "$R/risc-q/board-bringup/"
cp "$REPO/$BUILD/PulseTableSoc.bit" "$R/$BUILD/"
cp "$REPO/$BUILD/bd/riscq_bd/hw_handoff/riscq_bd.hwh" "$R/$BUILD/bd/riscq_bd/hw_handoff/"
tar czf "$L/riscq_site_visit_bundle.tar.gz" -C "$STAGE" riscq_site_visit
ls -lh "$L/riscq_site_visit_bundle.tar.gz"
