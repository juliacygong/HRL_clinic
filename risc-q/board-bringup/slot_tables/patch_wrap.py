import runpy, sys
import qick.riscv_toolchain as tc
tc.FLAGS[0] = "-march=rv32im"; tc.FLAGS.append("-Wl,--build-id=none")
sys.argv = ["patch_readout_len.py"] + sys.argv[1:]
from pathlib import Path
runpy.run_path(str(Path(__file__).resolve().parents[1] / "programs" / "patch_readout_len.py"), run_name="__main__")
