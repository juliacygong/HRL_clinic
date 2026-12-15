RISC-Q site-visit demos on an Arch Linux laptop
================================================

1. Copy riscq_site_visit_bundle.tar.gz to the laptop and unpack it:
       tar xzf riscq_site_visit_bundle.tar.gz && cd riscq_site_visit
2. Plug in the board's ethernet cable (or USB adapter), find the interface with `ip link`, then:
       ./install_arch.sh <interface>          # e.g. ./install_arch.sh enp0s20f0u2
   (without an interface it installs everything and prints how to set 192.168.2.1/24 by hand)
3. Start the demos:
       nmcli con up zcu216        # if it is not up already
       riscq-demo                 # asks for the board password, opens JupyterLab on riscq_chain.ipynb

Notebooks (in HRL_clinic/risc-q/board-bringup/site_visit_demo/):
  riscq_chain.ipynb      one pulse train, block by block: Inputs -> register words -> model -> compile + check -> board
  multipulse_demo.ipynb  the QICK-style demos (multi-pulse, virtual Z, two generators, your own train)

Before presenting: run `rd.board_busy()` in a cell to check nobody else is using the board.
No board? Set OFFLINE = True: the notebooks show the saved captures where there are any.

Network: board xilinx@192.168.2.99, laptop 192.168.2.1/24 (same as the lab server's "zcu216" profile).
