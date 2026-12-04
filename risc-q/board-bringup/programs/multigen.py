"""Compile a test program that plays one flat-top pulse on each of several QICK gens of a many-gen build.

Gen i of --gens (a compiler gen channel: 0, 1, 3, 4, ..; 2 is the demod) plays a flat-top at 100 + 50 i MHz, gain 0.5,
0.1 us flat, starting 0.1 i us after the first, with Gaussian ramps (0.2 us table) of sigma SIGMA0 + SIGMA_STEP * i us,
so every gen has its own carrier, start time and envelope. Run it with QickMultiGenSim and check it with
check_multigen_sim.py.

    multigen.py <SocParams json> <outdir> [--gens 0,1,3,9,16] [--sigma0 0.015] [--sigma-step 0.015]

Environment as for compile_mpp.py (PYTHONPATH = qick_lib + risc-q/software, the RISC-V LLVM toolchain on PATH).
"""
import argparse
from pathlib import Path

from qick.riscq_config import RvConfig
from qick.riscv import _socmap
from qick.asm_riscv import RvAveragerProgram as AveragerProgramV2

ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
ap.add_argument("config")
ap.add_argument("out")
ap.add_argument("--gens", default="0,1,3,9,16")
ap.add_argument("--sigma0", type=float, default=0.015)
ap.add_argument("--sigma-step", type=float, default=0.015)
a = ap.parse_args()
GENS = [int(x) for x in a.gens.split(",")]
out = Path(a.out)
soccfg = RvConfig(_socmap(a.config))
print(soccfg)


class MultiGen(AveragerProgramV2):
    def _initialize(self, cfg):
        self.declare_readout(ch=0, length=1.0)
        for i, g in enumerate(GENS):
            self.declare_gen(ch=g, nqz=1)
            self.add_gauss(ch=g, name=f"ramp{g}", sigma=a.sigma0 + a.sigma_step * i, length=0.2, even_length=True)
            self.add_pulse(ch=g, name=f"ft{g}", ro_ch=0, style="flat_top", envelope=f"ramp{g}",
                           freq=100 + 50 * i, length=0.1, phase=0, gain=0.5)
        self.add_readoutconfig(ch=0, name="myro", freq=100, gen_ch=GENS[0])
        self.send_readoutconfig(ch=0, name="myro", t=0)

    def _body(self, cfg):
        self.trigger(ros=[0], t=0.4)
        for i, g in enumerate(GENS):
            self.pulse(ch=g, name=f"ft{g}", t=0.1 * i)


prog = MultiGen(soccfg, reps=1, final_delay=0.5, cfg={})
prog.write_all(out)
print(sorted(p.name for p in out.iterdir()))
