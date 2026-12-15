#!/usr/bin/env bash
# Set up an Arch Linux laptop to run the RISC-Q site-visit demos against the ZCU216.
#
#   tar xzf riscq_site_visit_bundle.tar.gz      # gives ./riscq_site_visit/
#   cd riscq_site_visit && ./install_arch.sh [ethernet-interface]
#
# What it does (safe to run again):
#   1. pacman: python, uv, openssh, clang, lld, llvm (the RISC-V compiler is just clang + lld)
#   2. puts the demo tree at ~/riscq_site_visit/HRL_clinic (code, notebooks, bitstream, saved captures)
#   3. a Python 3.12 venv at ~/.venvs/riscq (made with uv) with numpy, scipy, matplotlib, JupyterLab
#   4. riscv64-unknown-elf-{clang,objcopy,nm} wrappers in ~/.local/bin
#   5. optional: a NetworkManager profile "zcu216" giving the laptop 192.168.2.1/24 on the board's cable
#   6. a launcher, ~/.local/bin/riscq-demo, and an offline self-test (compiles a program, no board needed)
#
# The board password is never stored: riscq-demo asks for it each time and passes it to Jupyter in memory.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="$HOME/riscq_site_visit"
VENV="$HOME/.venvs/riscq"
BIN="$HOME/.local/bin"
IFACE="${1:-}"
say() { printf '\n\033[1m== %s\033[0m\n' "$*"; }

say "1/6 system packages"
sudo pacman -S --needed --noconfirm python uv openssh clang lld llvm iputils

say "2/6 demo files -> $DEST"
if [[ "$HERE" != "$DEST" ]]; then
    mkdir -p "$DEST"
    cp -a "$HERE/HRL_clinic" "$DEST/"
    cp -a "$HERE/install_arch.sh" "$HERE/README.txt" "$DEST/" 2>/dev/null || true
fi
DEMO="$DEST/HRL_clinic/risc-q/board-bringup/site_visit_demo"
test -f "$DEMO/riscq_chain.ipynb" || { echo "bundle is incomplete: $DEMO/riscq_chain.ipynb missing"; exit 1; }

say "3/6 Python venv -> $VENV"
# Python 3.12, the version the demos were tested with on the lab server (uv fetches it if Arch's python is newer)
uv venv --allow-existing --python 3.12 "$VENV"
uv pip install --python "$VENV/bin/python" numpy scipy matplotlib jupyterlab ipykernel nbformat nbclient

say "4/6 RISC-V toolchain wrappers -> $BIN"
mkdir -p "$BIN"
cat > "$BIN/riscv64-unknown-elf-clang" <<'EOF'
#!/bin/sh
# bare-metal RISC-V through the system clang + lld (the compiler passes -march=rv32im -mabi=ilp32)
exec clang --target=riscv64-unknown-elf -fuse-ld=lld "$@"
EOF
printf '#!/bin/sh\nexec llvm-objcopy "$@"\n' > "$BIN/riscv64-unknown-elf-objcopy"
printf '#!/bin/sh\nexec llvm-nm "$@"\n'      > "$BIN/riscv64-unknown-elf-nm"
chmod +x "$BIN"/riscv64-unknown-elf-{clang,objcopy,nm}

say "5/6 network for the board (192.168.2.99)"
if [[ -n "$IFACE" ]] && command -v nmcli >/dev/null; then
    if nmcli -t -f NAME con show | grep -qx zcu216; then
        sudo nmcli con modify zcu216 connection.interface-name "$IFACE"
    else
        sudo nmcli con add type ethernet ifname "$IFACE" con-name zcu216 \
            ipv4.method manual ipv4.addresses 192.168.2.1/24 ipv6.method disabled connection.autoconnect yes
    fi
    echo "profile 'zcu216' set on $IFACE: plug in the board's cable and run 'nmcli con up zcu216'"
else
    cat <<EOF
skipped (give the board's ethernet interface as the first argument to set it up with NetworkManager).
Find it with 'ip link' after plugging in the cable / USB adapter, then either rerun:
    ./install_arch.sh <interface>
or set it by hand for this boot:
    sudo ip addr add 192.168.2.1/24 dev <interface> && sudo ip link set <interface> up
EOF
fi

say "6/6 launcher and self-test"
cat > "$BIN/riscq-demo" <<EOF
#!/usr/bin/env bash
# Start JupyterLab on the RISC-Q demos. Asks for the board password once; it is kept only in this process.
set -euo pipefail
export PATH="$BIN:\$PATH"
if [[ -z "\${BOARD_PW:-}" ]]; then read -rsp "ZCU216 password (xilinx@192.168.2.99): " BOARD_PW; echo; fi
export BOARD_PW
ping -c1 -W1 192.168.2.99 >/dev/null 2>&1 && echo "board reachable" || echo "board NOT reachable: notebooks will show saved captures (check the cable / 'nmcli con up zcu216')"
cd "$DEMO"
exec "$VENV/bin/jupyter" lab riscq_chain.ipynb
EOF
chmod +x "$BIN/riscq-demo"

cd "$DEMO"
PATH="$BIN:$PATH" "$VENV/bin/python" - <<'EOF'
import riscq_demo as rd
from qick.asm_riscv import RvAveragerProgram

class Test(RvAveragerProgram):
    def _initialize(self, cfg):
        self.declare_gen(ch=0, nqz=1)
        self.declare_readout(ch=0, length=2.0)
        self.add_pulse(ch=0, name="p", ro_ch=0, style="const", freq=500, phase=0, gain=0.5, length=0.05)
        self.add_readoutconfig(ch=0, name="ro", freq=500, gen_ch=0)
        self.send_readoutconfig(ch=0, name="ro", t=0)
    def _body(self, cfg):
        self.trigger(ros=[0], t=0)
        self.pulse(ch=0, name="p", t=0)

c = rd.compile_program(Test(rd.make_soccfg(), reps=1, final_delay=0.5, cfg={}), "selftest")
print("self-test OK:", c.summary())
print("bitstream:", (rd.BUILD / "PulseTableSoc.bit").exists(), "| compiler:", rd.COMPILER)
EOF

grep -q "$BIN" <<<"$PATH" || echo "note: add ~/.local/bin to your PATH (e.g. in ~/.bashrc) to run 'riscq-demo' by name"
say "done. Plug in the board, then run:  riscq-demo"
