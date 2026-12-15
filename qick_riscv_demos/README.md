# QICK demo notebooks for RISC-Q

QICK's own demo notebooks, changed as little as possible so they compile for a RISC-Q core with the RISC-V
compiler (`qick_lib/qick/asm_riscv.py`, `asm_v2_riscv.py`) instead of running on tProc.

| Path | What |
|---|---|
| `tprocv2/00_intro.ipynb`, `01_gens-and-readouts.ipynb` | the tProc v2 demos from `qick_demos_sho/tprocv2`, adapted for RISC-Q |
| `tprocv2/02_test-cases.ipynb` | the compiler team's test cases |
| `tprocv2/build_notebooks.py` | regenerates the adapted notebooks from `qick_demos_sho/tprocv2` (`QICK_DEMOS_SHO`, default: a sibling of the repo). Every change is listed in its `EDITS` table. |
| `tprocv2/run_notebooks.py` | runs the notebooks against the RISC-V backend and reports per notebook (`--out`, default `out/`) |
| `build_notebooks.py` | the same for the tProc v1 demos in `docs/qick_demos/` |

```bash
export PYTHONPATH=$PWD/qick_lib:$PWD/risc-q/software PATH=$HOME/.local/opt/riscv-llvm/riscv/bin:$PATH
python qick_riscv_demos/tprocv2/run_notebooks.py          # all notebooks, artifacts in qick_riscv_demos/tprocv2/out/
```

The compiled programs that were run on the board are in `risc-q/board-bringup/` (see its README §5).
