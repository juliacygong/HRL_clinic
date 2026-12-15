#!/bin/bash
# Rebuild the D-cache benchmark ELFs. Needs a bare-metal RV32 GCC:
#   macOS:  brew install riscv64-elf-gcc      Ubuntu: apt-get install gcc-riscv64-unknown-elf
# The built ELFs are checked in, so DCacheBenchSim runs without a RISC-V compiler.
set -e
cd "$(dirname "$0")"
CC=${CC:-riscv64-elf-gcc}
FLAGS="-march=rv32im -mabi=ilp32 -mno-relax -msmall-data-limit=0 -O2 -nostdlib -static -ffreestanding -T bench.ld"
build () {  # $1 = KERNEL number, $2 = output name
  $CC $FLAGS -DKERNEL=$1 crt0.S bench.c -o $2.elf
  echo "built $2.elf"
}
build 1 rb
build 2 stream
build 3 chase
build 4 patch
