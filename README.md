# AMBA APB4 slave memory and reusable UVM verification IP
This repository contains a 1KB AMBA APB4 slave memory written in SystemVerilog and a modular UVM 1.2 verification IP (`vip/`) built around it. Version `v1.5` adds partial byte-strobe verification (`PSTRB[3:0]`), ARM TrustZone-style access protection (`PPROT[1]` and `PSLVERR`), and back-to-back transfers in `apb_driver`. Hardware enum definitions (`rtl/apb_pkg.sv`) stay isolated from UVM (`tb/apb_tb_pkg.sv`), so the RTL compiles without testbench dependencies and `vip/` can drop into register-bus and SoC testbenches in active or passive mode.

## Key specifications

| Parameter | Value | Notes |
|---|---|---|
| `ADDR_WIDTH` | 32-bit | Word-aligned (`addr[1:0] == 2'b00`) |
| `DATA_WIDTH` | 32-bit | Byte-lane writes via `PSTRB[3:0]` |
| Memory capacity | 1KB (`256 x 32-bit`) | Indexed by `PADDR[9:2]` |
| `SECURE_BASE` | `32'h0000_0200` | `0x000..0x1FC`: Non-Secure; `0x200..0x3FC`: Secure |
| Protection (`PPROT[2:0]`) | `PPROT[1]` enforced | `1'b0` = Secure, `1'b1` = Non-Secure |
| Error response | `PSLVERR` | Asserted only on `ACCESS && PREADY && sec_violation` |
| Simulation clock | 100 MHz (`#5ns` half period) | 0-wait-state, 1-wait-state (`wait_en`), and back-to-back transfers |

## Architecture and repository structure

`apb_tb_top` instantiates the parameterized interface `apb_if`, the DUT (`apb_slave_mem`), and the protocol checker (`apb_sva`). Inside the UVM environment, `apb_agent` wraps `apb_sequencer`, `apb_driver`, and `apb_monitor`. Outgoing connections match each block's color across interface driving (`cb_drv`), `#1step` bus sampling (`cb_mon`), TLM analysis forwarding, and SVA observation.

![APB4 TrustZone and byte-strobe architecture](docs/architecture/apb4_trustzone_architecture.png)

```text
apb4-uvm-vip/
├── rtl/
│   ├── apb_pkg.sv                 # Hardware-only enums (apb_write_e, apb_state_e)
│   ├── apb_if.sv                  # APB4 interface with PPROT, cb_drv (#1ns), cb_mon (#1step), modports
│   └── apb_slave_mem.sv           # 256x32-bit RAM, combinational bus decode, PPROT firewall, wait_en
├── vip/
│   ├── apb_seq_item.sv            # Word-aligned address, PSTRB, and PPROT[1] constraints
│   ├── apb_sequencer.sv           # UVM sequencer parameterized on apb_seq_item
│   ├── apb_driver.sv              # Back-to-back driver using try_next_item and cb_drv
│   ├── apb_monitor.sv             # Passive cb_mon observer capturing PSTRB, PPROT, PSLVERR
│   ├── apb_agent.sv               # Configurable UVM_ACTIVE / UVM_PASSIVE agent
│   └── apb_sva.sv                 # Protocol, security, PSLVERR timing assertions, cover properties
├── tb/
│   ├── apb_tb_pkg.sv              # Testbench package importing uvm_pkg and apb_pkg
│   ├── apb_sequence.sv            # byte_strb (60), scr_zone (40), and wr_rd (400) = 500 transfers
│   ├── apb_scoreboard.sv          # Sparse reference memory, byte-lane masking, PSLVERR checks            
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
            └── apb4_sim_passed.png
```

## RTL design and VIP details

### RTL (`rtl/apb_slave_mem.sv`)

In the ARM APB specification, `IDLE` -> `SETUP` -> `ACCESS` tracks the bus phases driven by the master. Registering `current_state` inside the slave delays reaction by one clock edge and breaks zero-wait-state readiness. To avoid that lag, `apb_slave_mem` decodes `current_state` combinationally from `PSEL` and `PENABLE`, while `PREADY` stays registered (`always_ff`):

1. During `SETUP` (`PSEL && !PENABLE`), `rd_en` asserts combinationally on reads so `PRDATA` is latched on the clock edge entering `ACCESS` (masked to `'0` when `sec_violation` is high). At the same edge, `PREADY` updates to `!wait_en`.
2. When `wait_en` is `0`, `PREADY` is `1` on the first cycle of `ACCESS`, completing the transfer in two cycles total.
3. When `wait_en` is `1`, `PREADY` starts `0` in `ACCESS`, stalls `wr_en`, and rises to `1` on the next clock cycle.

Security gating uses `sec_violation = (apb.PADDR >= SECURE_BASE) && (apb.PPROT[1] == 1'b1) && (current_state != IDLE)`. A violation clears `wr_en` so protected words stay untouched, forces `PRDATA <= '0` on reads, and drives `apb.PSLVERR = apb.PREADY && sec_violation && (current_state == ACCESS)`. `PREADY` still asserts on violating transfers so the bus never deadlocks. Writes loop over `PSTRB[3:0]` and update only active byte lanes via `[i*8 +: 8]`.

### Reusable UVM VIP and SVA (`vip/`)

Two clocking blocks in `apb_if` separate driving and sampling timing to avoid simulation races:

- `cb_drv` (`default input #1ns output #1ns`) drives `PSEL`, `PENABLE`, `PWRITE`, `PADDR`, `PWDATA`, `PSTRB`, and `PPROT` directly from each `apb_seq_item` without overriding constraints, allowing future negative tests. `run_phase` calls `try_next_item(req)` right after `item_done()` so consecutive transfers transition straight from `ACCESS` to `SETUP` with no extra `IDLE` cycle.
- `cb_mon` (`default input #1step`) samples the bus right before the active clock edge whenever `PRESETn && PSEL && PENABLE && PREADY` is high, then broadcasts the captured item (including `pstrb`, `pprot`, and `pslverr`) on `item_collected_port`.
- `apb_agent` checks `get_is_active()`. In `UVM_ACTIVE` mode it builds sequencer, driver, and monitor; in `UVM_PASSIVE` mode it instantiates the monitor only.
- `apb_scoreboard` keeps sparse reference memory in `bit [31:0] mem [int]` and predicts `exp_slverr = (item.addr >= SECURE_BASE) && (item.pprot[1] == 1'b1)`. It compares `exp_slverr` against `item.pslverr`, skips reference writes when blocked, masks active byte lanes on valid writes, and expects `32'd0` on violating reads.
- `apb_sva` runs four assertions (`a_setup_to_access`, `a_stable_access` including `$stable(PPROT)`, `a_pslverr_check`, and `a_no_early_error`) alongside cover properties for read/write, `PSTRB` (`4'b0001`, `4'b0011`, `4'b1111`), `PSLVERR`, and back-to-back transitions (`##1`).

## How to run

Use `sim/filelist.f` with any SystemVerilog/UVM 1.2 simulator supporting assertions (VCS, Questa, Xcelium, or Riviera-PRO):

```bash
vcs -full64 -sverilog -ntb_opts uvm-1.2 -assert enable_diag -f sim/filelist.f -R +UVM_TESTNAME=apb_test
```

On EDA Playground, place `rtl/apb_pkg.sv`, `rtl/apb_if.sv`, and `rtl/apb_slave_mem.sv` in `design.sv`, place `tb/apb_tb_pkg.sv` (with `vip/` and `tb/` classes inlined in dependency order), `vip/apb_sva.sv`, and `tb/apb_tb_top.sv` in `testbench.sv`, enable UVM 1.2, and select Synopsys VCS or Aldec Riviera-PRO.

## Verification coverage and simulation evidence

`apb_sequence` runs 500 transactions in three constrained-random scenarios:

| Scenario | What is exercised | Pass criteria |
|---|---|---|
| Asynchronous reset | `PRESETn` held low for 25ns at start | `PREADY == 0`, `PRDATA == 0`, memory cleared |
| `byte_strb()` (60 tx) | 20 loops below `0x200` (`PPROT[1] == 0`): full base write (`4'b1111`), random overwrite (`0001`/`0011`/`1111`), readback on the same `target_addr` | Untouched byte lanes match the base write |
| `scr_zone()` (40 tx) | 10 loops at `>= 0x200`: secure write, non-secure write, non-secure read, secure read on the same `target_addr` | Non-secure accesses assert `PSLVERR == 1`, return `0`, and leave secret data intact |
| `wr_rd()` (400 tx) | 200 write/read pairs across `0x0010..0x032C` with random `PSTRB` and 50/50 `PPROT[1]` | Every read matches the reference model and `PSLVERR` prediction |
| Dynamic wait-state & B2B | Per-cycle random `wait_en` and `try_next_item` back-to-back driving | `PREADY` stalls when `wait_en = 1`; `ACCESS` transitions directly to `SETUP` |
| Protocol & security SVA | `a_setup_to_access`, `a_stable_access`, `a_pslverr_check`, `a_no_early_error` | 0 assertion failures across all 500 transfers |

Verified on **Synopsys VCS 2025.06-SP1** (`UVM 1.2`).

### Waveform (EPWave)

The capture below shows continuous back-to-back transfers (`PSEL` stays high) with 1-wait-state stalls when `wait_en = 1`. At `0x0000_00a8`, base write `4544_cade` (`PSTRB = f`) followed by overwrite `888e_bba7` (`PSTRB = 1`) reads back `4544_caa7`. At `0x0000_00a4`, base write `7b36_2ba7` (`PSTRB = f`) followed by overwrite `2906_e3f1` (`PSTRB = 3`) reads back `7b36_e3f1`.

![EPWave verification waveform](docs/evidence/waveform/apb4_trustzone_waveform.png)

### Scoreboard and UVM summary

![VCS UVM scoreboard pass log](docs/evidence/result/apb4_trustzone_sim_passed.png)

```text
UVM_INFO @ 12725000: uvm_test_top.env.scb [apb_scoreboard]  ===== SCOREBOARD REPORT =====
UVM_INFO @ 12725000: uvm_test_top.env.scb [apb_scoreboard] Total Transactions     : 500
UVM_INFO @ 12725000: uvm_test_top.env.scb [apb_scoreboard] Match Transactions     : 240
UVM_INFO @ 12725000: uvm_test_top.env.scb [apb_scoreboard] Mismatch Transactions  : 0
UVM_INFO @ 12725000: uvm_test_top.env.scb [apb_scoreboard] Write Transactions     : 260
UVM_INFO @ 12725000: uvm_test_top.env.scb [apb_scoreboard] Read Transactions      : 240
UVM_INFO @ 12725000: uvm_test_top.env.scb [apb_scoreboard] Slave Error Mismatch   : 0
UVM_INFO @ 12725000: uvm_test_top.env.scb [apb_scoreboard]  ======>[PASSED]
```

## Debugging notes and roadmap

Three issues came up while bringing up `v1.0` and `v1.5`:

1. Binding `module apb_sva` directly to `interface apb_if` caused Synopsys VCS `Error-[IIM]`, because SystemVerilog interfaces cannot instantiate modules. Moving `apb_sva` instantiation into `tb_top` fixed compilation.
2. Leaving `.wait_en` unconnected on `dut` caused `apb.PREADY <= !wait_en` to evaluate to `1'bx`. In SystemVerilog, `while (!1'bx)` and `if (1'bx)` both evaluate false, so `apb_driver` ran all 500 calls without hanging while `apb_slave_mem` skipped every write and `apb_monitor` captured zero packets.
3. Moving `@(vif.cb_drv)` before signal assignments in the `try_next_item` loop stretched `ACCESS` and `SETUP` by an extra cycle. Updating signals immediately after `PREADY` and waiting on `@(vif.cb_drv)` afterward kept back-to-back timing aligned to one cycle per phase.

Planned extensions for `v2.0`:

- Replace the hardcoded `SECURE_BASE` parameter with a memory-mapped CSR bank (`CTRL`, `SEC_BASE`, `ERR_ADDR`, `ERR_STAT`).
- Add UVM Register Abstraction Layer (RAL) integration (`uvm_reg_block`, `uvm_reg_adapter`, `uvm_reg_predictor`) and run built-in reset and bit-bash sequences.
- Add `apb_coverage` (`uvm_subscriber`) covergroups and crosses for `PWRITE`, `PSTRB`, `PPROT[1]`, address regions, and wait states, plus an `apb_agent_cfg` object.

## References and license

- ARM IHI 0024C, *AMBA APB Protocol Specification v2.0 (APB4)*
- MIT License
