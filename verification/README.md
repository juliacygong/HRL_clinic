# Verification

Checks that RISC-Q produces the same pulses as QICK tProc v2, at several levels. QICK is the reference in every
check.

| Folder | What it checks | Method | Start with |
|---|---|---|---|
| [`timing/`](timing/README.md) | When commands are accepted, when pulses start, and in what order: QICK reference vs native RISC-Q | simulation, rule-by-rule timing contract | [`README.md`](timing/README.md), `riscq_vs_qick_report.txt` |
| [`control_signals/`](control_signals/README.md) | Signal-generator and readout control signals against golden tProc traces | trace comparison | `ctrl_sg_cmp.py`, `ctrl_ro_cmp.py`, `golden/` |
| [`e2e/`](e2e/RESULTS.md) | Compiler end to end: a QICK v2 Python program compiled to RISC-V makes the same pulses as on tProc v2 (QICKEmu) | differential testing | [`RESULTS.md`](e2e/RESULTS.md), then `PLAN.md` |
| [`bridge_formal/`](bridge_formal/README.md) | WaveWordBridge (RISC-Q → QICK adapter) timing, integrity and translation | SymbiYosys formal | `README.md` |

Related checks elsewhere:

- `firmware/formal/`: formal verification of `axis_signal_gen_v6` and tProc v2 → sg_v6 (PR #1).
- `emulator/models/sby/`: formal properties for the emulator models.
- `risc-q/board-bringup/`: the same comparisons on the ZCU216 board.

Raw simulation dumps aren't committed. Each folder's run scripts regenerate them.
