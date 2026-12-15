# Controller-level control-signal comparison

Compares the control words that reach the signal generator and readout on QICK tProc v2 with the register
writes RISC-Q makes for the same pulses, field by field (frequency, phase, gain, envelope, length, mode). QICK's
32-bit fields are normalized to RISC-Q's 16-bit fields first, and each field is reported PASS or FAIL.

| File | What |
|---|---|
| `ctrl_sg_cmp.py` | signal-generator commands: a decoded tProc command CSV vs RISC-Q's RF command log (`[RFCMD]` lines from the simulation) |
| `ctrl_ro_cmp.py` | readout / demod channel configuration |
| `golden/tproc_readout_golden.csv` | reference tProc readout commands, decoded per field |

Run each script with `-h` for its inputs. This was the first verification step (Sep 2026). The end-to-end
compiler check in [`../e2e/`](../e2e/RESULTS.md) and the timing study in [`../timing/`](../timing/README.md)
came later.
