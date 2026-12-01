"""Helpers for the RISC-Q multi-pulse demo notebook (site visit).

Compiles QICK programs (the normal AveragerProgramV2 Python API) to RISC-V with the RISC-Q compiler, runs them on
the ZCU216 through bringup.py, and loads / plots the loopback captures.

Board cabling (two loopback cables, as for the slot-table results):
    gen 0 (gate gen)    DAC 3_228 -> ADC 2_226  = capture "gen0"
    gen 1 (readout gen) DAC 1_228 -> ADC 0_226  = capture "gen1"

The board password is never stored: it is read from $BOARD_PW, or asked for once with getpass and kept in memory.
If the board can't be reached, run_on_board(..., offline=True) shows the saved capture from cache/ instead.
"""
import getpass
import os
import re
import shutil
import subprocess
import sys
import tempfile
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np
from scipy.signal import hilbert

HERE = Path(__file__).resolve().parent
BB = HERE.parent                                        # risc-q/board-bringup
REPO = BB.parent.parent                                 # HRL_clinic
# the compiler checkout: $RISCQ_COMPILER, else ~/HRL_clinic_compiler on the lab server, else this repo (laptop bundle)
COMPILER = Path(os.environ.get("RISCQ_COMPILER") or next(
    (p for p in (Path.home() / "HRL_clinic_compiler", REPO) if (p / "qick_lib/qick/asm_riscv.py").exists()), REPO))
BUILD = Path(os.environ.get("RISCQ_BUILD", REPO / "risc-q/build/riscvsoc-bd-qick-2loop-s32st-spread"))
TOOLCHAIN = Path(os.environ.get("RISCQ_TOOLCHAIN", Path.home() / ".local/opt/riscv-llvm/riscv/bin"))
BOARD = os.environ.get("BOARD_HOST", "xilinx@192.168.2.99")
REMOTE = "riscq-demo"
OUT = HERE / "build"
CACHE = HERE / "cache"
FS = 2e9                                                # ADC sample rate

for p in (COMPILER / "risc-q/software", COMPILER / "qick_lib"):
    if str(p) not in sys.path:
        sys.path.insert(0, str(p))
if TOOLCHAIN.is_dir() and str(TOOLCHAIN) not in os.environ["PATH"].split(os.pathsep):
    os.environ["PATH"] = f"{TOOLCHAIN}{os.pathsep}{os.environ['PATH']}"

import qick.riscv_toolchain as _tc                      # noqa: E402
_tc.FLAGS[0] = "-march=rv32im"                          # as the board programs were built
if "-Wl,--build-id=none" not in _tc.FLAGS:
    _tc.FLAGS.append("-Wl,--build-id=none")             # keep .text at the reset address
_tc.CACHE = OUT / ".toolchain"                          # compiler scratch space, kept next to the demo
_tc.CACHE.mkdir(parents=True, exist_ok=True)
from qick.asm_riscv import CompiledOnly                 # noqa: E402
from qick.riscq_config import RvConfig                  # noqa: E402
from qick.riscv import _socmap, DEFAULT_SOC             # noqa: E402
from qick.riscv_toolchain import build_image            # noqa: E402


def make_soccfg():
    """The RISC-Q board config (32 pulse slots per generator)."""
    cfg = RvConfig(_socmap(DEFAULT_SOC))
    cfg.equs["RQ_GATE_PULSE_NUM"] = 32
    return cfg


# ─────────────────────────────── compile ───────────────────────────────

@dataclass
class Compiled:
    name: str
    dir: Path
    cls: str
    asm: str
    envs: dict = field(default_factory=dict)            # "gate" / "ro" -> env file

    @property
    def elf(self):
        return self.dir / f"{self.cls}.elf"

    def size(self):
        return (self.dir / f"{self.cls}.bin").stat().st_size

    def body(self):
        """The real-time part of the program: the `reps` loop the CPU runs once per repetition."""
        lines = [l.rstrip() for l in self.asm.splitlines()]
        i = lines.index("reps:")
        j = next(k for k in range(i, len(lines)) if re.search(r"\bb\w*\s.*\breps$", lines[k]))
        return "\n".join(lines[i:j + 1])

    def summary(self):
        body = self.body().splitlines()
        stores = sum(1 for l in body if l.strip().startswith("sw "))
        return (f"{self.cls}: {self.size()} bytes of RISC-V code; the real-time loop is {len(body) - 1} "
                f"instructions, {stores} of them stores to the pulse hardware")


def _patch_readout_len(text, ro_len_us):
    """The compiler doesn't write the readout window length yet: add the one store that sets it."""
    dur = int(round(ro_len_us * 500))
    if not 0 < dur < 1 << 16:
        raise ValueError(f"readout length {ro_len_us} us does not fit the 16-bit window field")
    m = re.search(r"^(\s*)li t1, RF_CH2\n(?:\s*sw \w+, \d+\(t1\)\n)+", text, re.M)
    if not m:
        raise RuntimeError("no readout (RF_CH2) setup found to patch")
    ind = m.group(1)
    patch = (f"{ind}li t2, {dur << 16}    # readout window = {dur} cycles ({ro_len_us} us)\n"
             f"{ind}sw t2, 28(t1)\n")
    return text[:m.end()] + patch + text[m.end():]


def compile_program(prog, name, ro_len=2.0):
    """QICK program -> RISC-V assembly -> ELF. Returns a Compiled with the assembly text."""
    raw = OUT / name / "raw"
    final = OUT / name
    shutil.rmtree(final, ignore_errors=True)
    raw.mkdir(parents=True)
    os.environ["QICK_RV_OUT"] = str(raw)
    try:
        prog.acquire(prog.soccfg)
    except CompiledOnly:
        pass
    s = next(raw.glob("*.s"))
    cls = s.stem
    text = _patch_readout_len(s.read_text(), ro_len)
    img = build_image(text, _socmap(DEFAULT_SOC))
    (final / s.name).write_text(text)
    (final / f"{cls}.elf").write_bytes(img.elf)
    (final / f"{cls}.bin").write_bytes(img.data)
    envs = {}
    for gen, k in (("gate", 0), ("ro", 1)):
        e = raw / f"{cls}_gen{k}.env"
        if e.exists():
            shutil.copy(e, final / e.name)
            envs[gen] = final / e.name
    return Compiled(name, final, cls, text, envs)


# ─────────────────────────────── board ───────────────────────────────

_pw = None
_board_ready = False


def _password():
    global _pw
    if not _pw:
        _pw = os.environ.get("BOARD_PW") or getpass.getpass(f"password for {BOARD}: ")
        if not _pw:
            raise RuntimeError("no board password given")
    return _pw


def _check_auth(r):
    """Forget a rejected password, so the next run asks again instead of failing the same way."""
    global _pw
    err = r.stderr or ""
    # ssh: "user@host: Permission denied (publickey,password)."; sudo -S: "sudo: 1 incorrect password attempt"
    if "Permission denied (" in err or "incorrect password attempt" in err:
        _pw = None
        if "BOARD_PW" in os.environ:
            print("the board rejected the password in $BOARD_PW")


def _ssh_env(tmp):
    ask = Path(tmp) / "ask.sh"
    ask.write_text('#!/bin/sh\nprintf "%s\\n" "$BOARD_PW"\n')
    ask.chmod(0o700)
    env = dict(os.environ, SSH_ASKPASS=str(ask), SSH_ASKPASS_REQUIRE="force",
               DISPLAY=os.environ.get("DISPLAY", ":0"), BOARD_PW=_password())
    return env


_OPTS = ["-o", "PreferredAuthentications=password", "-o", "PubkeyAuthentication=no",
         "-o", "ConnectTimeout=10", "-o", "StrictHostKeyChecking=accept-new",
         "-o", "NumberOfPasswordPrompts=1",                       # a wrong password fails at once
         "-o", "ServerAliveInterval=10", "-o", "ServerAliveCountMax=3"]   # a pulled cable fails in ~30 s
_ENVS = ("source /etc/profile.d/pynq_venv.sh; source /etc/profile.d/xrt_setup.sh; "
         "source /etc/profile.d/boardname.sh")


def _ssh(env, cmd, sudo=False, timeout=300):
    if sudo:
        cmd = f"cd {REMOTE} && sudo -S -p '' bash -c '{_ENVS}; {cmd}'"
        inp = _password() + "\n"
    else:
        inp = None
    r = subprocess.run(["ssh", "-T", *_OPTS, BOARD, cmd], input=inp, env=env, text=True,
                       capture_output=True, timeout=timeout, stdin=None if inp else subprocess.DEVNULL)
    _check_auth(r)
    return r


def _ssh_ok(env, cmd, timeout=60):
    """Unprivileged ssh command that must succeed."""
    r = _ssh(env, cmd, timeout=timeout)
    if r.returncode != 0:
        raise RuntimeError(f"ssh {BOARD} failed: {(r.stderr or r.stdout).strip() or f'exit {r.returncode}'}")
    return r


def _scp(env, srcs, dst, timeout=300):
    r = subprocess.run(["scp", "-q", *_OPTS, *map(str, srcs), dst], env=env, text=True, capture_output=True,
                       stdin=subprocess.DEVNULL, timeout=timeout)
    _check_auth(r)
    if r.returncode != 0:
        raise RuntimeError(f"scp to/from {BOARD} failed: {r.stderr.strip() or f'exit {r.returncode}'}")


def board_busy():
    """Other people's bring-up / QICK jobs running on the board (empty string if idle)."""
    with tempfile.TemporaryDirectory() as tmp:
        r = _ssh(_ssh_env(tmp), "ps -eo user,etime,args | grep -E 'bringup|qick|python3' | grep -v grep; who; true",
                 timeout=30)
    if r.returncode != 0:
        raise RuntimeError(f"can't reach {BOARD}: {r.stderr.strip()}")
    return r.stdout.strip()


def setup_board():
    """Copy the bitstream + bring-up script to the board; the first run programs the FPGA and the clocks."""
    global _board_ready
    # pynq / bringup.py want <name>.hwh next to <name>.bit: the build's riscq_bd.hwh goes up as PulseTableSoc.hwh
    for f in (BB / "bringup.py", BB / "LMK04828_500.0.txt", BUILD / "PulseTableSoc.bit",
              BUILD / "bd/riscq_bd/hw_handoff/riscq_bd.hwh"):
        if not f.exists():
            raise RuntimeError(f"missing {f}")
    with tempfile.TemporaryDirectory() as tmp:
        env = _ssh_env(tmp)
        _ssh_ok(env, f"mkdir -p {REMOTE}/programs {REMOTE}/results")
        _scp(env, [BB / "bringup.py", BB / "LMK04828_500.0.txt"], f"{BOARD}:{REMOTE}/")
        _scp(env, [BUILD / "PulseTableSoc.bit"], f"{BOARD}:{REMOTE}/PulseTableSoc.bit")
        _scp(env, [BUILD / "bd/riscq_bd/hw_handoff/riscq_bd.hwh"], f"{BOARD}:{REMOTE}/PulseTableSoc.hwh")
    _board_ready = "copied"
    print(f"bitstream {BUILD.name} copied to the board; the next run programs the FPGA")


@dataclass
class Capture:
    name: str
    t: np.ndarray                                       # ns
    runs: dict                                          # "gen0" / "gen1" -> samples x runs
    status: str
    source: str

    @property
    def nruns(self):
        return self.runs["gen0"].shape[1]

    def envelope(self, gen, run=None, smooth=8):
        """Pulse envelope (ADC counts): one run, or the average over all runs (run=None)."""
        x = self.runs[gen].astype(float)
        cols = range(x.shape[1]) if run is None else [run]
        envs = []
        for r in cols:
            y = x[:, r] - np.median(x[:, r])
            e = np.abs(hilbert(y))
            envs.append(np.convolve(e, np.ones(smooth) / smooth, "same"))
        return np.mean(envs, axis=0)


def _load_csv(path):
    status = "?"
    lines = []
    for l in open(path):
        if l.startswith("# pulse_status:"):
            status = l.split(":", 1)[1].strip()
        elif l[:1].isdigit():
            lines.append(l)
    a = np.loadtxt(lines, delimiter=",")
    return a[:, 1], a[:, 3:], status


def run_on_board(c, repeat=20, offline=False):
    """Run a compiled program `repeat` times on the board and capture both loopback ADCs.

    With offline=True (or if the board can't be reached) the saved capture in cache/ is shown instead."""
    global _board_ready
    cache = CACHE / c.name
    if not offline:
        try:
            if not _board_ready:
                setup_board()
            with tempfile.TemporaryDirectory() as tmp:
                env = _ssh_env(tmp)
                rdir = f"{REMOTE}/programs/{c.name}"
                _ssh_ok(env, f"rm -rf {rdir} && mkdir -p {rdir} && rm -f {REMOTE}/results/{c.name}_*.csv")
                _scp(env, [c.elf, *c.envs.values()], f"{BOARD}:{rdir}/")
                args = ["--lmk LMK04828_500.0.txt --no-mts --dac-nyquist 1 --qick-status",
                        f"--repeat {repeat} --elf programs/{c.name}/{c.elf.name}",
                        f"--capture results/{c.name}_gen1.csv --capture2 results/{c.name}_gen0.csv"]
                if _board_ready == "programmed":
                    args.append("--skip-clocks --no-download")
                args += [f"--env {g}=programs/{c.name}/{p.name}" for g, p in c.envs.items()]
                r = _ssh(env, "python3 bringup.py " + " ".join(args), sudo=True, timeout=240)
                if r.returncode != 0:
                    raise RuntimeError((r.stdout + r.stderr).strip()[-1500:] or f"bringup.py exit {r.returncode}")
                _board_ready = "programmed"
                # fetch into a scratch dir and check it loads before replacing the saved capture
                new = Path(tmp) / "new"
                new.mkdir()
                _scp(env, [f"{BOARD}:{REMOTE}/results/{c.name}_gen0.csv",
                           f"{BOARD}:{REMOTE}/results/{c.name}_gen1.csv"], str(new) + "/")
                for g in ("gen0", "gen1"):
                    _load_csv(new / f"{c.name}_{g}.csv")
                cache.mkdir(parents=True, exist_ok=True)
                for g in ("gen0", "gen1"):
                    shutil.move(str(new / f"{c.name}_{g}.csv"), str(cache / f"{c.name}_{g}.csv"))
            source = f"ZCU216 board, live run ({repeat} runs)"
        except Exception as e:                          # noqa: BLE001 — never lose the demo to a board error
            if _board_ready == "programmed":
                _board_ready = "copied"                 # board state unknown now: reprogram FPGA + clocks next run
            lines = [l for l in str(e).strip().splitlines() if l.strip()] or [type(e).__name__]
            print(f"board run failed: {type(e).__name__}: " + "\n    ".join(lines[-4:]))
            print("showing the saved capture instead")
            offline = True
    if offline:
        if not (cache / f"{c.name}_gen0.csv").exists():
            print(f"no saved capture for '{c.name}' yet: run this cell once with the board connected")
            return None
        source = "ZCU216 board, saved capture"
    t, g0, status = _load_csv(cache / f"{c.name}_gen0.csv")
    _, g1, _ = _load_csv(cache / f"{c.name}_gen1.csv")
    return Capture(c.name, t, {"gen0": g0, "gen1": g1}, status, source)


# ─────────────────────────────── plots and tables ───────────────────────────────

import logging                                           # noqa: E402
import warnings                                          # noqa: E402

import matplotlib.pyplot as plt                          # noqa: E402

# QICK compares pulse end times in floating-point µs, so pulses that exactly touch (e.g. 0.006 µs pulses every
# 0.006 µs) set off a spurious "appears to conflict" warning. The notebook checks for overlaps in whole clocks instead.
logging.getLogger("qick.asm_v2").addFilter(lambda r: "appears to conflict with previous pulse" not in r.getMessage())

BLUE, ORANGE, INK2, GRID = "#2a78d6", "#eb6834", "#52514e", "#e4e3df"
plt.rcParams.update({"axes.spines.top": False, "axes.spines.right": False, "axes.grid": True,
                     "grid.color": GRID, "grid.linewidth": 0.6, "font.size": 10})


def plot(cap, panels, title, xlim=None, run=0):
    """One row per generator: the raw ADC trace of one run (light) and the run-average envelope (dark).

    panels: list of (gen, label, colour)."""
    if cap is None:
        return
    fig, axes = plt.subplots(len(panels), 1, figsize=(11, 2.9 * len(panels)), sharex=True, squeeze=False)
    for ax, (gen, label, colour) in zip(axes[:, 0], panels):
        raw = cap.runs[gen][:, run].astype(float)
        ax.plot(cap.t, raw - np.median(raw), color=colour, alpha=0.35, lw=0.6, label=f"run {run + 1}, raw ADC")
        ax.plot(cap.t, cap.envelope(gen), color=colour, lw=1.6, label=f"envelope, average of {cap.nruns} runs")
        ax.set_ylabel(f"{label}\nADC counts")
        ax.legend(loc="lower right", bbox_to_anchor=(1, 1), ncol=2, fontsize=8, frameon=False)
    axes[-1, 0].set_xlabel("time from readout trigger (ns)")
    if xlim:
        axes[-1, 0].set_xlim(*xlim)
    fig.suptitle(f"{title}\n{cap.source} · late / dropped-pulse flags: {cap.status}", fontsize=11)
    fig.tight_layout()
    plt.show()


def _fold(f_mhz):
    """Where a carrier shows up in the 2 GS/s capture: (MHz between 0 and 1000, and +1 or -1: the sign its phase
    is seen with, since folding from an even Nyquist zone mirrors the spectrum)."""
    nyq = FS / 2e6
    f = float(f_mhz) % (2 * nyq)
    return (2 * nyq - f, -1) if f > nyq else (f, 1)


def measure(cap, gen, scheduled_ns, length_ns=None, freq_mhz=None, delay_ns=None):
    """Measure every scheduled pulse in every run, in a window around its scheduled time.

    With delay_ns (where program time 0 sits on the capture's time axis, as returned by plot_with_model) and
    length_ns (each pulse's length), every pulse is measured inside its own scheduled interval, so pulses that touch
    stay apart. Otherwise the delay is found by lining the schedule up with the capture, and each window runs to the
    next pulse.

    A pulse's start is where it first reaches half of its own peak, so weak and strong pulses are timed alike. It is
    blank (NaN) when the window opens above half the peak, i.e. the pulse touches the one before and has no rising
    edge of its own; the length likewise needs a falling edge. Pulses too weak to see above the noise (gain near 0)
    keep only their peak. The carrier is the average rate of phase change of the analytic signal (as the ADC sees
    it). The phase is measured at the programmed carrier freq_mhz (folded into the capture's band, sign-corrected),
    or else at the measured carrier rounded to 5 MHz.
    Returns arrays (pulses x runs): start (ns, absolute), length above half peak (ns), carrier (MHz), phase (deg),
    peak (ADC counts)."""
    sched = np.asarray(scheduled_ns, float)
    n, dt = len(sched), 1e9 / FS
    x = cap.runs[gen].astype(float)
    z = hilbert(x - np.median(x, axis=0), axis=0)       # analytic signal of every run
    envs = np.array([np.convolve(np.abs(z[:, r]), np.ones(6) / 6, "same") for r in range(z.shape[1])]).T
    avg = envs.mean(1)
    if delay_ns is None or length_ns is None:
        on = avg > 0.05 * avg.max()
        gaps = np.diff(sched)
        w = max(2, int(0.4 * (gaps.min() if len(gaps) else 100) / dt))
        idx = np.round(sched / dt).astype(int)
        best, lag0 = -1, 0
        for lag in range(0, len(avg) - idx[-1] - w):
            score = sum(on[k + lag:k + lag + w].mean() for k in idx)
            if score > best + 1e-9:
                best, lag0 = score, lag
        guard = int(4 / dt)                              # 4 ns: timing jitter is well under 1 ns
        a = idx + lag0 - guard
        b = np.r_[idx[1:], len(avg) - lag0] + lag0 - guard
    else:
        L = np.broadcast_to(np.asarray(length_ns, float), sched.shape)
        gap = sched[1:] - sched[:-1] - L[:-1]           # ns from one pulse's end to the next one's start
        before, after = np.r_[np.inf, gap], np.r_[gap, np.inf]
        a = np.round((sched + delay_ns - cap.t[0] - np.minimum(4, before / 2)) / dt).astype(int)
        b = np.round((sched + delay_ns - cap.t[0] + L + np.minimum(4, after / 2)) / dt).astype(int)
    out = {k: np.full((n, x.shape[1]), np.nan) for k in ("start", "length", "freq", "phase", "peak")}
    for i in range(n):
        lo, hi = max(a[i], 0), min(b[i], len(avg))
        if hi - lo < 3:
            continue
        if freq_mhz is not None:
            f_ref, sign = _fold(freq_mhz[i])
        for r in range(x.shape[1]):
            e = envs[lo:hi, r]
            pk = e.max()
            above = np.nonzero(e > 0.5 * pk)[0]
            j, k = above[0], above[-1]
            zs = z[lo + j:lo + k + 1, r]
            f = np.angle(np.sum(zs[1:] * np.conj(zs[:-1]))) / (2 * np.pi * dt) * 1e3
            if freq_mhz is None:
                f_ref, sign = round(f / 5) * 5, 1
            nn = np.arange(lo + j, lo + k + 1)
            out["phase"][i, r] = sign * np.degrees(np.angle(np.sum(zs * np.exp(-2j * np.pi * f_ref * 1e-3 * nn * dt))))
            out["freq"][i, r] = abs(f)
            out["peak"][i, r] = pk
            if j > 0:                                    # a rising edge inside the window
                out["start"][i, r] = cap.t[lo] + (j - 1 + (0.5 * pk - e[j - 1]) / (e[j] - e[j - 1])) * dt
                if k < len(e) - 1:                       # and a falling edge
                    out["length"][i, r] = (k - j + 1) * dt
    with warnings.catch_warnings():
        warnings.simplefilter("ignore", RuntimeWarning)
        weak = np.nanmean(out["peak"], 1) < 3 * np.percentile(avg, 5)    # 5th percentile: the noise alone
    for key in ("start", "length", "freq", "phase"):
        out[key][weak] = np.nan
    return out


def _wrap(deg):
    """Angle in (-180, 180]."""
    return 180 - (180 - np.asarray(deg, float)) % 360


def table(cap, gen, scheduled_ns, names=None, programmed_phase=None, length_ns=None, freq_mhz=None, delay_ns=None):
    """Scheduled vs measured, per pulse: start (relative to the first pulse), run-to-run spread, length, carrier,
    phase (relative to the first pulse) and peak. length_ns / freq_mhz / delay_ns are passed on to measure().
    A dash marks a value that can't be measured; the notes under the table say why."""
    if cap is None:
        return
    m = measure(cap, gen, scheduled_ns, length_ns, freq_mhz, delay_ns)
    sched = np.asarray(scheduled_ns, float)
    n = len(sched)
    names = names or [f"pulse {i + 1}" for i in range(n)]
    seen = ~np.isnan(m["freq"]).all(1)
    ref = int(np.argmax(seen))                           # times and phases are relative to the first pulse seen
    one_carrier = freq_mhz is None or np.ptp(freq_mhz) == 0
    show_phase = one_carrier and n > 1
    with warnings.catch_warnings():
        warnings.simplefilter("ignore", RuntimeWarning)     # rows that are all NaN just print a dash
        rel = np.nanmean(m["start"] - m["start"][ref], 1) + sched[ref] - sched[0]
        ph = _wrap(np.degrees(np.angle(np.nanmean(np.exp(1j * np.radians(m["phase"] - m["phase"][ref])), 1))))
        rows = [[names[i] if i < len(names) else "?", sched[i] - sched[0], rel[i], np.nanstd(m["start"][i]),
                 np.nanmean(m["length"][i]), np.nanmedian(m["freq"][i])] for i in range(n)]
        for i, row in enumerate(rows):
            if show_phase:
                row.append(ph[i])
                if programmed_phase is not None:
                    row.append(_wrap(programmed_phase[i] - programmed_phase[ref]))
            row.append(np.nanmean(m["peak"][i]))
    cols = [("pulse", 12, "", "s"), ("scheduled", 11, "(ns)", ".1f"), ("measured", 10, "(ns)", ".1f"),
            ("spread", 9, "(ns)", ".2f"), ("length", 9, "(ns)", ".1f"), ("carrier", 9, "(MHz)", ".0f")]
    if show_phase:
        cols.append(("phase", 8, "(deg)", ".0f"))
        if programmed_phase is not None:
            cols.append(("programmed", 12, "(deg)", ".0f"))
    cols.append(("peak", 10, "(counts)", ".0f"))
    cell = lambda v, w, f: f"{'–':>{w}}" if isinstance(v, float) and np.isnan(v) else f"{v:>{w}{f}}"
    print("".join(f"{c:<{w}}" if k == 0 else f"{c:>{w}}" for k, (c, w, _, _) in enumerate(cols)))
    print("".join(f"{u:<{w}}" if k == 0 else f"{u:>{w}}" for k, (_, w, u, _) in enumerate(cols)))
    for row in rows:
        print(f"{row[0]:<{cols[0][1]}}" + "".join(cell(v, w, f) for v, (_, w, _, f) in zip(row[1:], cols[1:])))
    what = "Start times and phases are" if show_phase else "Start times are"
    first = "the first pulse" if ref == 0 else f"{names[ref]}, the first pulse seen"
    notes = [f"Averages over {cap.nruns} runs. {what} relative to {first}; spread is the run-to-run standard "
             "deviation of each pulse's start; length is the time above half of the pulse's peak."]
    if (seen & np.isnan(m["length"]).all(1)).any():
        notes.append("– in start or length: the pulse touches its neighbour, so that edge isn't its own.")
    if not seen.any():
        notes.append("No pulse shows above the noise: check the loopback cable.")
    elif not seen.all():
        notes.append("– in every measured column but peak: the pulse is too weak to see above the noise (gain near 0).")
    if not one_carrier:
        notes.append("No phase column: the pulses have different carriers, so their phases can't be compared.")
    if freq_mhz is not None and max(freq_mhz) >= FS / 2e6:
        ex = next(f for f in freq_mhz if f >= FS / 2e6)
        notes.append(f"The ADC samples at {FS / 1e9:g} GS/s, so carriers of {FS / 2e6:g} MHz and up show up folded "
                     f"(e.g. {ex:g} MHz is seen at {_fold(ex)[0]:g} MHz).")
    print("\n" + "\n".join(notes))


class Table:
    """A small table for notebooks (HTML in Jupyter, aligned text elsewhere), so the demo doesn't need pandas.

    cols: dict of column name -> list of values; index: (name, values) for the first column, or None."""

    def __init__(self, cols, index=None):
        self.cols = {k: list(v) for k, v in cols.items()}
        self.index = index

    def _rows(self):
        names = ([self.index[0]] if self.index else []) + list(self.cols)
        n = len(next(iter(self.cols.values())))
        rows = [([self.index[1][i]] if self.index else []) + [c[i] for c in self.cols.values()] for i in range(n)]
        fmt = lambda v: f"{v:.6g}" if isinstance(v, (float, np.floating)) else str(v)
        return names, [[fmt(v) for v in r] for r in rows]

    def _repr_html_(self):
        names, rows = self._rows()
        th = "".join(f"<th style='text-align:left'>{h}</th>" for h in names)
        tr = "".join("<tr>" + "".join(f"<td style='text-align:left'>{v}</td>" for v in r) + "</tr>" for r in rows)
        return f"<table><thead><tr>{th}</tr></thead><tbody>{tr}</tbody></table>"

    def __repr__(self):
        names, rows = self._rows()
        w = [max(len(str(x)) for x in col) for col in zip(names, *rows)]
        line = lambda r: "  ".join(f"{v:<{k}}" for v, k in zip(r, w))
        return "\n".join([line(names)] + [line(r) for r in rows])


# ─────────────────────────────── pulse-train notebook (riscq_chain.ipynb) ───────────────────────────────

def slot_words(asm, n_pulses, slots_per_pulse=1):
    """Read each pulse's register words back out of the compiled assembly.

    Follows register values (li, slli, mv, and `addi rd, s11, t` for times in the run) into the setup code's stores
    to generator 0's slot registers, and into the real-time loop's fire stores (slot k fires at time t). The n-th
    fire store is pulse n; its slot (and, for flat_top, the next slot: the flat part) hold that pulse's words.
    Returns {word name: list per pulse}: 32-bit words as unsigned ints, None where a word isn't found."""
    val, slots, fires = {"x0": 0}, {}, []
    field = {0: "phase word", 4: "gain word"}           # offsets in a slot's 16-byte block (gain in the top 16 bits)
    for line in asm.split("\nmain:", 1)[1].splitlines():
        ins = line.split("#")[0].replace(",", " ").split()
        if not ins or ins[0].endswith(":"):
            continue
        op, *a = ins
        if op == "sw":
            v = val.get(a[0])
            off, reg = re.fullmatch(r"(-?\d+)\((\w+)\)", a[1]).groups()
            off, base = int(off), val.get(reg)
            freq_base = isinstance(base, str) and re.fullmatch(r"RF_CH0\+RQ_SLOT_FREQ\+(\d+)", base)
            if base == "RF_CH0" and off >= 16 and (off - 16) % 16 in field and isinstance(v, int):
                v &= 0xFFFFFFFF
                slots.setdefault((off - 16) // 16, {})[field[(off - 16) % 16]] = v >> 16 if off % 16 == 4 else v
            elif freq_base and isinstance(v, int):
                slots.setdefault((int(freq_base.group(1)) + off) // 4, {})["freq word"] = v & 0xFFFFFFFF
            elif base == "RF_CH0+RQ_FIRE_AT" and isinstance(v, tuple):
                fires.append((off // 4, v[1]))
        elif op == "li":
            val[a[0]] = int(a[1], 0) if re.fullmatch(r"-?(0x[0-9a-fA-F]+|\d+)", a[1]) else a[1]
        elif op == "slli" and isinstance(val.get(a[1]), int):
            val[a[0]] = val[a[1]] << int(a[2])
        elif op == "addi" and a[1] == "s11":            # s11 holds the start time of the run
            val[a[0]] = ("t", int(a[2]))
        elif op == "mv":
            val[a[0]] = val.get(a[1])
        elif a and not (op.startswith("b") or op in ("sh", "sb", "j", "jr", "call", "tail", "fence")):
            val.pop(a[0], None)                          # any other write to a register: its value is unknown
    W = slots_per_pulse
    word = lambda i, k, f: slots.get(fires[i][0] + k, {}).get(f) if i < len(fires) else None
    out = {"time word": [fires[i][1] if i < len(fires) else None for i in range(n_pulses)]}
    for f in ("freq word", "phase word", "gain word"):
        out[f] = [word(i, 0, f) for i in range(n_pulses)]
    if W == 3:
        out["flat gain word"] = [word(i, 1, "gain word") for i in range(n_pulses)]
    return out


def compare(expected, compiled):
    """Table of expected words with ✓, or ✗ and the compiled value. Returns (Table, all_match)."""
    cols = {c: [f"{a} ✓" if a == b else f"{a} ✗ (compiled {b})" for a, b in zip(expected[c], compiled[c])]
            for c in compiled}
    ok = all("✓" in v for col in cols.values() for v in col)
    return Table(cols, index=("pulse", list(range(len(next(iter(cols.values()))))))), ok


def plot_with_model(cap, gen, model_t_ns, model_env):
    """Raw trace of run 1, the run-average envelope, and the model envelope, lined up with the measured one (the
    delay that best overlaps them) and scaled to it (least squares). Returns the delay: where the model's time 0
    sits on the capture's time axis, in ns."""
    dt = 1e9 / FS
    env = cap.envelope(gen, smooth=8)
    smooth = lambda y: np.convolve(y, np.ones(8) / 8, "same")    # as cap.envelope, so the shapes compare
    m = smooth(np.interp(np.arange(0, model_t_ns[-1], dt), model_t_ns, model_env))
    c = np.correlate(env - np.median(env), m, "valid")
    k = int(np.argmax(c))
    if 0 < k < len(c) - 1:                               # between samples: fit a parabola to the peak
        k += 0.5 * (c[k - 1] - c[k + 1]) / (c[k - 1] - 2 * c[k] + c[k + 1])
    delay = cap.t[0] + k * dt
    mm = smooth(np.interp(cap.t - delay, model_t_ns, model_env, left=0, right=0))
    scale, floor = np.linalg.lstsq(np.column_stack([mm, np.ones_like(mm)]), env, rcond=None)[0]

    fig, ax = plt.subplots(2, 1, figsize=(11, 6), sharex=True)
    raw = cap.runs[gen][:, 0].astype(float)
    ax[0].plot(cap.t, raw - np.median(raw), lw=0.5, color=BLUE, alpha=0.5, label="run 1, raw ADC")
    ax[0].set_ylabel("ADC counts")
    ax[1].plot(cap.t, env, color=BLUE, lw=1.6, label=f"measured envelope, average of {cap.nruns} runs")
    ax[1].plot(model_t_ns + delay, model_env * scale + floor, "--", color=ORANGE, lw=1.2, label="model")
    ax[1].set(xlabel="time from readout trigger (ns)", ylabel="ADC counts",
              xlim=(delay - 50, delay + model_t_ns[-1] + 50))
    for a in ax:
        a.legend(fontsize=8, loc="lower right", bbox_to_anchor=(1, 1), ncol=2, frameon=False)
    fig.suptitle(f"{cap.source} · late / dropped-pulse flags: {cap.status}", fontsize=11)
    fig.tight_layout()
    plt.show()
    return delay


def input_name(*inputs):
    """A short name for one set of notebook inputs, so a saved capture only ever matches the inputs that made it."""
    import hashlib
    return "train_" + hashlib.sha1(repr(inputs).encode()).hexdigest()[:8]


def check_inputs(soccfg, shape, n_pulses, t_us, freq, gain, length_us, ramp_us):
    """Check the notebook inputs, with plain messages, and round lengths and start times to whole clocks the way
    the generator plays them. Returns (start_ns, flat_ns, gauss_ns, pulse_ns)."""
    clk = 1e3 / soccfg["gens"][0]["f_fabric"]                                  # generator clock: 2 ns
    W = 3 if shape == "flat_top" else 1
    assert shape in ("gauss", "const", "flat_top"), "SHAPE must be 'gauss', 'const' or 'flat_top'"
    assert 1 <= n_pulses * W <= 32, f"{n_pulses} {shape} pulses need {n_pulses * W} slots; there are 32"
    assert 0 <= gain.min() and gain.max() <= 1, "gains must be between 0 and 1"
    assert gain.max() > 0, "at least one pulse needs a gain above 0"
    assert freq.min() > 0, "every carrier must be above 0 MHz"
    start_ns = np.array([soccfg.cycles2us(soccfg.us2cycles(t)) for t in t_us]) * 1e3
    flat_ns = soccfg.us2cycles(length_us, gen_ch=0) * clk                      # const, or flat_top's flat part
    gauss_ns = 2 * soccfg.us2cycles((length_us if shape == "gauss" else ramp_us) / 2, gen_ch=0) * clk
    pulse_ns = {"gauss": gauss_ns, "const": flat_ns, "flat_top": gauss_ns + flat_ns}[shape]
    assert shape == "gauss" or flat_ns >= 3 * clk, "LENGTH_US must be at least 0.006 (3 generator clocks)"
    assert shape != "gauss" or gauss_ns >= 4 * clk, "LENGTH_US must be at least 0.006 for a Gaussian"
    assert shape != "flat_top" or gauss_ns >= 6 * clk, "RAMP_US must be at least 0.012 (3 clocks up, 3 down)"
    assert all(np.diff(start_ns) >= pulse_ns), \
        f"pulses overlap: each lasts {pulse_ns:g} ns, so SPACING_US must be at least {pulse_ns / 1e3:g}"
    assert start_ns[-1] + pulse_ns <= 1800, \
        f"the train lasts {(start_ns[-1] + pulse_ns) / 1e3:g} µs; the capture shows 1.8 µs"
    return start_ns, flat_ns, gauss_ns, pulse_ns
