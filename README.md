[README_apb4_uvm_vip.md](https://github.com/user-attachments/files/35748550/README_apb4_uvm_vip.md)

# AMBA APB4 slave memory and reusable UVM verification IP

![Protocol](https://img.shields.io/badge/Protocol-AMBA%204%20APB-blue)
![Methodology](https://img.shields.io/badge/Methodology-UVM%201.2%20%2B%20SVA-orange)
![Simulator](https://img.shields.io/badge/Verified%20on-Synopsys%20VCS%202025.06-green)

This repository contains a 1KB AMBA APB4 slave memory written in SystemVerilog and a modular UVM 1.2 verification IP (`vip/`) built around it. Hardware enum definitions (`rtl/apb_pkg.sv`) stay isolated from UVM (`tb/apb_tb_pkg.sv`), so the RTL compiles without testbench dependencies and the `vip/` directory can drop into upcoming register-bus and SoC verification projects in either active or passive mode.

## Architecture and UVM topology

`apb_tb_top` instantiates the parameterized interface `apb_if`, the DUT (`apb_slave_mem`), and the protocol monitor (`apb_sva`). Inside the UVM environment, `apb_agent` wraps `apb_sequencer`, `apb_driver`, and `apb_monitor`. Outgoing connections match each block's color across interface driving (`cb_drv`), `#1step` bus sampling (`cb_mon`), TLM analysis forwarding, and SVA observation.

![APB4 UVM testbench and slave memory architecture](docs/architecture/apb4_uvm_architecture.png)

## Repository structure

```text
apb4-uvm-vip/
├── rtl/
│   ├── apb_pkg.sv                 # Hardware-only enums (apb_write_e, apb_state_e)
│   ├── apb_if.sv                  # APB4 interface with cb_drv (#1ns), cb_mon (#1step), modports
│   └── apb_slave_mem.sv           # 256x32-bit slave RAM with combinational bus decode & wait_en
├── vip/
│   ├── apb_seq_item.sv            # Word-aligned address and PSTRB read/write constraints
│   ├── apb_sequencer.sv           # UVM sequencer parameterized on apb_seq_item
│   ├── apb_driver.sv              # Clocking-block driver with PREADY wait-state loop
│   ├── apb_monitor.sv             # Passive cb_mon observer broadcasting via analysis_port
│   ├── apb_agent.sv               # Configurable UVM_ACTIVE / UVM_PASSIVE agent
│   ├── apb_scoreboard.sv          # Associative-array reference memory with byte-lane masking
│   └── apb_sva.sv                 # Concurrent SVA checks and write/read cover properties
├── tb/
│   ├── apb_tb_pkg.sv              # Testbench package importing uvm_pkg and apb_pkg
│   ├── apb_sequence.sv            # 250 write/read pairs (500 transfers) across 1KB space
│   ├── apb_environment.sv         # Connects apb_agent.ap to apb_scoreboard.fifo.analysis_export
│   ├── apb_test.sv                # Prints topology and runs apb_sequence with 50ns drain time
│   └── apb_tb_top.sv              # 100 MHz clock, reset, random wait_en, DUT, apb_sva, run_test
├── sim/
│   └── filelist.f                 # Compilation order and +incdir paths
└── docs/
    ├── architecture/
    │   └── apb4_uvm_architecture.png
    └── evidence/
        ├── waveform/
        │   └── apb4_waveform.png
        └── result/
            └── sim_passed.log
```

## RTL design details (`rtl/`)

The ARM APB state diagram (`IDLE` -> `SETUP` -> `ACCESS`) represents the bus states driven by the master. Tracking `current_state` in flip-flops inside the slave delays reaction by one clock edge, forcing an extra wait cycle on every transaction and breaking zero-wait-state back-to-back readiness.

To avoid that lag, `apb_slave_mem` decodes `current_state` combinationally from `PSEL` and `PENABLE`, while `PREADY` stays registered (`always_ff`):

1. During `SETUP` (`PSEL && !PENABLE`), `rd_en` asserts combinationally on reads so `PRDATA` is latched from `mem[PADDR[9:2]]` on the clock edge entering `ACCESS`. At the same edge, `PREADY` updates to `!wait_en`.
2. When `wait_en` is `0`, `PREADY` is `1` on the first cycle of `ACCESS`, completing reads and writes in two cycles total (zero wait states).
3. When `wait_en` is `1`, `PREADY` starts `0` in `ACCESS`, stalls `wr_en` (`PWRITE && PREADY && (current_state == ACCESS)`), and rises to `1` on the next clock cycle so the write commits cleanly.

Writes loop over all four lanes (`PSTRB[3:0]`), updating only masked bytes via `[i*8 +: 8]`. `PSLVERR` is tied to `1'b0` in this baseline slave.

## Reusable UVM VIP and SVA (`vip/`)

The VIP avoids race conditions between testbench stimulus and DUT sampling by separating timing into two clocking blocks inside `apb_if`:

- `cb_drv` (`default input #1ns output #1ns`) drives `PSEL`, `PENABLE`, `PWRITE`, `PADDR`, `PWDATA`, and `PSTRB`, then samples `PREADY`, `PRDATA`, and `PSLVERR` inside `do ... while (!vif.cb_drv.PREADY)` so wait states are never missed.
- `cb_mon` (`default input #1step`) captures the bus right before the active clock edge whenever `PRESETn && PSEL && PENABLE && PREADY` is high, then writes a cloned transaction out on `item_collected_port`.
- `apb_agent` inspects `get_is_active()`. In `UVM_ACTIVE` mode it builds the sequencer, driver, and monitor; in `UVM_PASSIVE` mode it instantiates the monitor only so the same agent can observe an external APB master in later system integration.
- `apb_scoreboard` models sparse memory with `bit [31:0] mem [int]`. Newly touched addresses initialize to `32'd0`, writes update only active byte lanes, and every read compares DUT `PRDATA` against the reference map.
- `apb_sva` checks two concurrent protocol properties (`a_setup_to_access` for `$rose(PSEL) && !PENABLE |=> PENABLE`, and `a_stable_access` for stable control/address/write-data/strobe throughout `ACCESS`) alongside write and read `cover property` directives.

## Verification coverage and test scenarios

| Item | What is exercised | Pass criteria |
|---|---|---|
| Asynchronous reset | `PRESETn` held low for 25ns at start | `PREADY == 0`, `PRDATA == 0`, memory cleared |
| Randomized write/readback | `apb_sequence` runs 250 pairs across `0x0010..0x03F4` | Every read matches previously written word (`250/250`) |
| Dynamic wait-state stress | `tb_top` drives `wait_en <= $urandom_range(0, 1)` per cycle | `PREADY` holds `0` on `wait_en = 1`; `wr_en` waits for `PREADY` |
| Partial/full strobe rules | `apb_sequence` drives `PSTRB = 4'b1111` on writes and `4'h0` on reads (`apb_seq_item` constrains mixed strobes when unconstrained) | No read asserts `PSTRB`; write lanes match `mem[addr]` |
| Protocol SVA | `a_setup_to_access`, `a_stable_access`, `c_apb_write`, `c_apb_read` | 0 assertion failures across all 500 transfers |

## Simulation evidence

Verified on **Synopsys VCS 2025.06** (`UVM 1.2`) with 500 constrained-random transfers and per-cycle randomized `wait_en`.

### Waveform (EPWave)

The capture below shows a write to `0x0000_00f0` (`dbeb_071a`, `PSTRB = f`), an immediate 0-wait-state readback from `0x0000_00f0` (`wait_en = 0`, returning `PRDATA = dbeb_071a`), and a 1-wait-state write to `0x0000_00f4` where `wait_en = 1` keeps `PREADY = 0` for one extra cycle before `wr_en` commits.

![EPWave verification waveform](docs/evidence/waveform/apb4_waveform.png)

### Scoreboard and UVM summary

Full simulation log: [sim_passed.log](docs/evidence/result/sim_passed.log)

![VCS UVM scoreboard pass log](docs/evidence/result/sim_passed.png)

```text
UVM_INFO @ 17795000: uvm_test_top.env.scb [apb_scoreboard]  ===== SCOREBOARD REPORT =====
UVM_INFO @ 17795000: uvm_test_top.env.scb [apb_scoreboard] Total Transactions     : 500
UVM_INFO @ 17795000: uvm_test_top.env.scb [apb_scoreboard] Match Transactions     : 250
UVM_INFO @ 17795000: uvm_test_top.env.scb [apb_scoreboard] Mismatch Transactions  : 0
UVM_INFO @ 17795000: uvm_test_top.env.scb [apb_scoreboard] Write Transactions     : 250
UVM_INFO @ 17795000: uvm_test_top.env.scb [apb_scoreboard] Read Transactions      : 250
UVM_INFO @ 17795000: uvm_test_top.env.scb [apb_scoreboard]  ======>[PASSED]

UVM_INFO : 1017 | UVM_WARNING : 0 | UVM_ERROR : 0 | UVM_FATAL : 0
[apb_driver]  501 | [apb_monitor] 501
```

## Debugging notes from bring-up

Three issues came up while bringing up the RTL and testbench:

1. Binding `module apb_sva` directly to `interface apb_if` caused Synopsys VCS `Error-[IIM]`, because SystemVerilog interfaces cannot instantiate modules. Moving `apb_sva` instantiation into `tb_top` fixed compilation.
2. Leaving `.wait_en` unconnected on `dut` caused `apb.PREADY <= !wait_en` to evaluate to `1'bx`. In SystemVerilog, `while (!1'bx)` and `if (1'bx)` both evaluate false, so `apb_driver` ran all 500 calls without hanging while `apb_slave_mem` skipped every write and `apb_monitor` captured zero packets.
3. Removing the `else` branch from `if (!req.randomize() with {...})` temporarily pulled the trailing `finish_item(req)` into the failure branch, stalling `apb_sequence` until `` `uvm_fatal `` was placed back inside the `if` body.

## How to run

Use `sim/filelist.f` with any SystemVerilog/UVM 1.2 simulator supporting assertions (VCS, Questa, Xcelium, or Riviera-PRO):

```bash
vcs -full64 -sverilog -ntb_opts uvm-1.2 -assert enable_diag -f sim/filelist.f -R +UVM_TESTNAME=apb_test
```

On EDA Playground, place `rtl/apb_pkg.sv`, `rtl/apb_if.sv`, and `rtl/apb_slave_mem.sv` in `design.sv`, place `tb/apb_tb_pkg.sv` (with `vip/` and `tb/` classes), `vip/apb_sva.sv`, and `tb/apb_tb_top.sv` in `testbench.sv`, enable UVM 1.2, and select Synopsys VCS or Aldec Riviera-PRO.

## Planned VIP extensions

This baseline (`v1.0`) validates word-aligned 1KB slave memory traffic. Planned additions for upcoming register-map and accelerator subsystem projects include:

- `apb_agent_cfg` object for configurable address windows, active/passive mode, and `expected_trans` count instead of hardcoding `500` in the scoreboard.
- `apb_coverage` (`uvm_subscriber`) covergroups for address boundaries, wait-state frequency, and `PSTRB` patterns, paired with a dedicated partial-strobe sequence.
- `PPROT[2:0]` and `PSLVERR` stimulus/checking plus a `uvm_reg_adapter` for UVM Register Abstraction Layer (RAL) CSR integration.
