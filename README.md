# AMBA APB4 CSR, dynamic TrustZone memory, and reusable UVM RAL VIP
This repository contains a 1KB AMBA APB4 slave combining a 4-register CSR bank (`0x000..0x00F`) with a dynamically partitioned TrustZone RAM (`0x010..0x3FF`), verified with a reusable UVM 1.2 VIP, explicit-prediction RAL, concurrent SVA, and functional coverage. Hardware types (`rtl/apb_pkg.sv`) stay isolated from UVM (`tb/apb_tb_pkg.sv`), and DUT-specific components (`apb_scoreboard`, `tb/ral/`, `tb/sequence/`) live outside `vip/` so the APB4 agent, driver, monitor, coverage subscriber, and SVA can drop into other SoC blocks unchanged.

## Key specifications and CSR register map

| Parameter | Value | Notes |
|---|---|---|
| `ADDR_WIDTH` / `DATA_WIDTH` | 32-bit / 32-bit | Word-aligned (`addr[1:0] == 2'b00`), byte-lane masking via `PSTRB[3:0]` |
| Address space | 1KB (`0x000..0x3FF`) | `0x000..0x00F`: CSR bank; `0x010..0x3FF`: slave RAM |
| Protection (`PPROT[2:0]`) | `PPROT[1]` enforced | `1'b0` = Secure, `1'b1` = Non-Secure |
| Error response | `PSLVERR` | Asserted only on `ACCESS && PREADY && sec_violation` |
| Simulation clock | 100 MHz (`#5ns` half period) | 0-wait-state, 1-wait-state (`wait_en`), and back-to-back transfers |

| Offset | Register | Access | Reset value | Bit fields |
|---|---|---|---|---|
| `0x000` | `CTRL` | `RW` | `32'h0000_0001` | `[0]` `TZ_EN` enables RAM TrustZone gating; `[31:1]` reserved (`0`) |
| `0x004` | `SEC_BASE` | `RW` | `32'h0000_0200` | `[9:2]` dynamic Secure RAM base (`sec_base_q`); `[31:10]` and `[1:0]` reserved (`0`) |
| `0x008` | `ERR_STAT` | `W1C` | `32'h0000_0000` | `[0]` `SEC_ERR` latched by hardware on violation, cleared by writing `1`; `[31:1]` reserved (`0`) |
| `0x00C` | `ERR_ADDR` | `RO` | `32'h0000_0000` | `[31:0]` latches offending `PADDR` on violation; software writes are ignored |

## Architecture and repository structure

`apb_slave_mem` splits incoming transfers into CSR (`PADDR <= 32'h0000_000F`) and RAM (`PADDR > 32'h0000_000F`). Non-Secure accesses to the CSR bank always trigger `sec_violation`, even when `CTRL.TZ_EN` is cleared. RAM accesses trigger `sec_violation` when `tz_en` is high, `PADDR >= {22'd0, sec_base_q, 2'b00}`, and `PPROT[1]` is high.

![APB4 CSR and dynamic TrustZone architecture](docs/architecture/apb4_csr_architecture.png)

On the testbench side, `apb_reg_block` connects to `agent.seqr` through `apb_reg_adapter` (`reg2bus` and `bus2reg`) with `set_auto_predict(0)`. Every bus transaction captured by `apb_monitor` broadcasts to `apb_scoreboard`, `apb_coverage`, and `uvm_reg_predictor` so the RAL mirror stays synchronized with hardware traffic.

![APB4 UVM RAL explicit prediction architecture](docs/architecture/apb4_uvm_ral_architecture.png)

```text
apb4-uvm-vip/
├── rtl/
│   ├── apb_pkg.sv                 # Hardware enums (apb_write_e, apb_state_e, apb_csr_e)
│   ├── apb_if.sv                  # APB4 interface with PPROT, cb_drv (#1ns), cb_mon (#1step)
│   └── apb_slave_mem.sv           # CSR bank, dynamic TrustZone firewall, 1KB RAM, wait_en FSM
├── vip/
│   ├── apb_seq_item.sv            # Word-aligned address, soft PSTRB, and PPROT[1] constraints
│   ├── apb_sequencer.sv           # UVM sequencer parameterized on apb_seq_item
│   ├── apb_driver.sv              # Back-to-back driver using try_next_item and cb_drv
│   ├── apb_monitor.sv             # Passive cb_mon observer broadcasting via analysis_port
│   ├── apb_agent.sv               # Configurable UVM_ACTIVE / UVM_PASSIVE agent
│   ├── apb_coverage.sv            # uvm_subscriber covergroup (per_instance = 1) and crosses
│   └── apb_sva.sv                 # Protocol, dynamic PSLVERR, read-strobe assertions & covers
├── tb/
│   ├── ral/
│   │   ├── apb_reg_block.sv       # CTRL, SEC_BASE, ERR_STAT, ERR_ADDR models & default_map
│   │   └── apb_reg_adapter.sv     # Translates uvm_reg_bus_op <-> apb_seq_item (Secure mode)
│   ├── sequence/
│   │   ├── apb_sequence.sv        # Base sequence with write_tx / read_tx helper tasks
│   │   ├── apb_csr_seq.sv         # Directed CSR reset, RW/reserved, strobe, W1C/RO, bypass
│   │   ├── apb_strb_seq.sv        # RAM partial byte-strobe overwrite checks
│   │   ├── apb_sec_seq.sv         # RAM Secure / Non-Secure attack checks
│   │   └── apb_rand_seq.sv        # 200 write/read pairs across 0x0010..0x032C
│   ├── apb_ral_seq.sv             # RAL reset mirror, uvm_reg_bit_bash_seq, set/update, cleanup
│   ├── apb_scoreboard.sv          # Dynamic CSR mirror, sparse RAM model, PSLVERR checker
│   ├── apb_environment.sv         # Wires agent, scoreboard, coverage, RAL, and reg_predictor
│   ├── apb_test.sv                # Runs apb_ral_seq followed by csr, strb, sec, and rand seqs
│   ├── apb_tb_pkg.sv              # Testbench package importing uvm_pkg and apb_pkg
│   └── apb_tb_top.sv              # 100 MHz clock, reset, random wait_en, DUT, white-box SVA
├── sim/
│   └── filelist.f                 # +incdir paths and compilation order
└── docs/
    ├── architecture/
    │   ├── apb4_csr_architecture.png
    │   └── apb4_uvm_ral_architecture.png
    └── evidence/
        ├── waveform/
        │   └── apb4_csr_waveform.png
        └── result/
            └── apb4_csr_sim_passed.png
```

## RTL design and verification details

### RTL (`rtl/apb_slave_mem.sv`)

`apb_slave_mem` decodes `current_state` combinationally from `PSEL` and `PENABLE` while keeping `PREADY` registered (`always_ff`). During `SETUP`, `rd_en` latches `PRDATA` from either the selected CSR or `mem[PADDR[9:2]]` (masked to `'0` on `sec_violation`), and `PREADY` updates to `!wait_en`. On the final `ACCESS` cycle (`current_state == ACCESS && PREADY`):

1. When `sec_violation` is high, `wr_en` stays `0`, `PSLVERR` asserts for that single cycle, and `always_ff` latches `sec_err <= 1'b1` and `err_addr <= apb.PADDR`. `PREADY` still asserts so the bus never stalls.
2. When `wr_en` is high on a CSR address, byte lanes follow `PSTRB`: `CTRL` checks `PSTRB[0]`, `SEC_BASE` updates `sec_base_q[5:0]` on `PSTRB[0]` and `sec_base_q[7:6]` on `PSTRB[1]`, `ERR_STAT` clears `sec_err` only when `PSTRB[0] && PWDATA[0]` is high (`W1C`), and writes to `ERR_ADDR` (`RO`) do nothing.
3. Because `wr_en` requires `!sec_violation`, hardware error latching and software `W1C` clearing never contend on the same clock edge, and back-to-back reads see updated CSR values on the immediately following `SETUP` cycle.

### UVM VIP, RAL, SVA, and coverage (`vip/`, `tb/`)

- `apb_driver` calls `seq_item_port.try_next_item(req)` right after `item_done()`. If another item is queued, the bus transitions straight from `ACCESS` to `SETUP` with zero `IDLE` cycles; otherwise `PSEL` and `PENABLE` drop to `0`.
- `apb_scoreboard` mirrors all four CSRs (`tz_en_m`, `sec_base_m`, `sec_err_m`, `err_addr_m`) alongside sparse RAM (`bit [31:0] mem [int]`). It predicts `exp_slverr` dynamically, latches `sec_err_m` and `err_addr_m` on any violating read or write, checks `item.pslverr`, and verifies `PRDATA` against masked CSR or RAM values.
- `apb_sva` runs five concurrent assertions (`a_setup_to_access`, `a_stable_access` with `$stable(PPROT)`, `a_pslverr_check`, `a_no_early_error`, and `a_rd_strobe`) plus cover properties for read/write, back-to-back transitions (`##1`), `PSTRB` patterns, `PSLVERR`, and CSR access. `tb_top` feeds `dut.tz_en` and `{22'd0, dut.sec_base_q, 2'b00}` into `u_sva` via hierarchical references so the RTL port list stays free of testbench-only pins.
- `apb_coverage` extends `uvm_subscriber #(apb_seq_item)` with `option.per_instance = 1` inside `apb_cg`, sampling `pwrite`, `pstrb`, `pprot[1]`, address region (`csr`, `ram_low`, `ram_high`), `pslverr`, `cx_access`, and `cx_wr_pstrb` (`iff (item.pwrite == APB_WRITE)`).

## How to run

Run with `sim/filelist.f` on any SystemVerilog/UVM 1.2 simulator supporting assertions (VCS, Questa, Xcelium, or Riviera-PRO):

```bash
vcs -full64 -sverilog -ntb_opts uvm-1.2 -assert enable_diag -f sim/filelist.f -R +UVM_TESTNAME=apb_test
```

On EDA Playground, paste `rtl/apb_pkg.sv`, `rtl/apb_if.sv`, and `rtl/apb_slave_mem.sv` into `design.sv`, inline `tb/apb_tb_pkg.sv` (with its included `vip/` and `tb/` classes), `vip/apb_sva.sv`, and `tb/apb_tb_top.sv` into `testbench.sv`, enable UVM 1.2, and select Synopsys VCS.

## Verification coverage and simulation evidence

`apb_test` executes five sequences back-to-back for 905 total transactions on **Synopsys VCS 2025.06-SP1** (`UVM 1.2`):

| Sequence / check | What is exercised | Result |
|---|---|---|
| `apb_ral_seq` | Reset mirror check on all 4 CSRs, `uvm_reg_bit_bash_seq` across all 4 registers, `SEC_BASE` write/mirror, `ERR_ADDR` `RO` protection, `CTRL` `set()`/`update()` desired-vs-mirrored sync, default restore | Passed (0 errors) |
| `apb_csr_seq` | CSR reset readback, `32'hFFFF_FFFF` reserved-bit masking, partial CSR strobes (`4'b0001`, `4'b0010`, `4'b0000`), Non-Secure CSR blocking, dynamic `SEC_BASE = 0x100` boundary check (`0x100` blocked, `0x0FC` allowed), `W1C`/`RO` behavior, `TZ_EN = 0` RAM bypass while CSR stays locked | Passed (0 errors) |
| `apb_strb_seq` | 10 loops of base write (`4'b1111`), random partial overwrite, and readback in `0x010..0x1FC` | Passed (0 errors) |
| `apb_sec_seq` | 10 loops of Secure write, Non-Secure write, Non-Secure read, and Secure read in `>= 0x200` | Passed (0 errors) |
| `apb_rand_seq` | 200 write/read pairs across `0x0010..0x032C` with random `PSTRB`, 50/50 `PPROT[1]`, and per-cycle `wait_en` | Passed (0 errors) |
| `apb_sva` | 5 protocol/security assertions across all 905 transfers | 0 assertion failures |

### Functional coverage analysis (`96.43%`)

`apb_coverage` reports **96.43%** instance coverage across seven items (five coverpoints and two crosses):

- Six items hit **100%**: `cp_pwrite`, `cp_pstrb`, `cp_pprot_ns`, `cp_region`, `cp_pslverr`, and `cx_access` (all 12 combinations of region, read/write, and Secure/Non-Secure).
- `cx_wr_pstrb` (`cp_region x cp_pstrb`, gated by `item.pwrite == APB_WRITE`) hits **9 of 12 bins (75%)**, giving `(6 * 100% + 75%) / 7 = 96.43%`.
- The three unhit bins are `ram_low x strb_rd (4'b0000)` and `ram_high x strb_rd (4'b0000)` (uninteresting bins, because RAM writes use `4'b0001`, `4'b0011`, or `4'b1111` while `4'b0000` is only exercised on a directed CSR no-op write), plus `csr x strb_2b (4'b0011)` (CSR strobe tests used `4'b0001`, `4'b0010`, `4'b0000`, and `4'b1111`).

### Waveform (EPWave)

The capture below shows continuous back-to-back transfers (`PSEL = 1`) with randomized `wait_en` stalls. `sec_base_q` updates from `8'h80` (`0x200`) to `8'h40` (`0x100`) and back to `8'h80`; a write of `32'hdead_beef` to `ERR_ADDR` (`0x0000_000c`) is ignored and reads back `32'h0000_0000`; and `tz_en` clears to `0` on `ctrl.update()` before returning to `1` during cleanup.

![EPWave CSR and RAL verification waveform](docs/evidence/waveform/apb4_csr_ral_waveform.png)

### Scoreboard, coverage, and UVM summary

![VCS UVM 905 transactions pass log with 96.43% functional coverage](docs/evidence/result/apb4_csr_ral_sim_passed.png)

```text
UVM_INFO @ 22935000: uvm_test_top.env.cov [apb_coverage] Functional Coverage : 96.43%
UVM_INFO @ 22935000: uvm_test_top.env.scb [apb_scoreboard]  ===== SCOREBOARD REPORT =====
UVM_INFO @ 22935000: uvm_test_top.env.scb [apb_scoreboard] Total Transactions       : 905
UVM_INFO @ 22935000: uvm_test_top.env.scb [apb_scoreboard] Match Transactions       : 448
UVM_INFO @ 22935000: uvm_test_top.env.scb [apb_scoreboard] Mismatch Transactions    : 0
UVM_INFO @ 22935000: uvm_test_top.env.scb [apb_scoreboard] Write Transactions       : 457
UVM_INFO @ 22935000: uvm_test_top.env.scb [apb_scoreboard] Read Transactions        : 448
UVM_INFO @ 22935000: uvm_test_top.env.scb [apb_scoreboard] Slave Error Transactions : 0
UVM_INFO @ 22935000: uvm_test_top.env.scb [apb_scoreboard]  ======>[PASSED]

UVM_INFO : 1840 | UVM_WARNING : 0 | UVM_ERROR : 0 | UVM_FATAL : 0
[apb_driver] 906 | [apb_monitor] 906 | [apb_ral_seq] 8 | [uvm_reg_bit_bash_seq] 4
```

## Debugging notes from bring-up

Four issues came up while bringing up `v2.0`:

1. `apb_reg_adapter` initially assigned `supports_byte_en = 0`, which failed VCS compilation with `Error-[IND]`; the UVM 1.2 base class field is named `supports_byte_enable`.
2. `apb_cg.get_inst_coverage()` printed `0.00%` in VCS even after 905 samples because VCS disables per-instance tracking by default. Adding `option.per_instance = 1;` inside `apb_cg` reported the actual `96.43%` coverage.
3. Hardcoding `pstrb inside {4'b0001, 4'b0011, 4'b1111}` in `apb_seq_item` conflicted with directed CSR strobe tests (`4'b0010` and `4'b0000`). Marking that constraint `soft` kept constrained-random RAM traffic unchanged while allowing directed overrides.
4. Constraining `pprot == base_pprot_ns` in `apb_sequence::read_tx` drove `3'b001` instead of setting `pprot[1]`, masking Non-Secure read tests until changed to `pprot[1] == base_pprot_ns`.

## References and license

- ARM IHI 0024C, *AMBA APB Protocol Specification v2.0 (APB4)*
- IEEE 1800.2-2020, *Universal Verification Methodology (UVM)*
- MIT License
