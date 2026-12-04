# VLSIT CAN FD Controller - Design Verification Specification

| Item | Value |
|---|---|
| Document | VLSIT_CAN_FD_CONTROLLER_DV_SPEC.md |
| IP | CAN FD controller, top module `m_canfd_top` (folder `016_CAN_Controller`) |
| Version | 0.1 (first issue) |
| Date | 2026-12-04 |
| Status | Draft for engineering review. No part of this document is a sign-off. |
| Companion documents | `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` (design specification, "HDS"), `spec/VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` (RTL bug findings and verification of the fixes), `spec/VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md` (confirmation and fix of each bug) |
| Diagram source | `spec/figures/dv_env/dv_env_diagram.drawio` (3 pages), written by `verification/env/tools/make_dv_env_diagram.py` |

**How to read this document.** Every number in this document was read from a file of the IP tree on 2026-12-04. File references use the form `path:line`, with paths relative to the IP root `016_CAN_Controller/` (or to `verification/` where the context makes this clear). Where no file shows a fact, the document says "unknown" or "not measured". Sections 1 to 6 describe the environment and the method. Sections 7 to 9 give the test inventory, the latest results and the coverage status. Section 10 lists the gaps and inconsistencies found while writing this document, and section 11 gives recommendations. No RTL or test file was changed to write this document.

---

## 1. Introduction

### 1.1 Purpose

This document describes how the CAN FD controller IP is verified: the simulation environment, its components, how a test is written, how the environment ensures that a passing test means a correct DUT, the complete list of tests with their latest results, and the coverage status. Its aim is a deep review of the environment and the method by a verification engineer who has not seen the code.

### 1.2 Scope

In scope:

- the RTL of `rtl/` as listed in `rtl/filelist.f`, top `m_canfd_top`, including the build options selected by defines (time-triggered CAN, safety mechanisms, timestamp width, interrupt injection, Tx handler pipeline stages);
- the verification assets in `verification/`: independent models, unit testbenches, oracle qualification benches, the Tx handler pipeline bench, the system environment with three DUT nodes, the reference node, the passive bus monitor and the bus scoreboard;
- the results stored in `verification/sim/` up to 2026-12-03.

Out of scope (not done for this IP; see section 10):

- formal verification and SystemVerilog assertions (none exist in the code, section 9.2);
- gate-level simulation, power-aware simulation, X-propagation checks;
- measured code or functional coverage (scripts exist, no result exists, section 9.1).

### 1.3 References

| Key | Document |
|---|---|
| ISO | ISO 11898-1:2024, Road vehicles - Controller area network (CAN) - Part 1: Data link layer and physical coding sublayer |
| HDS | `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`, design specification; section 15 is the verification chapter, section 19 the requirement trace |
| BUG | `spec/VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md`, RTL bug findings by phase and verification of the fixes |
| BUGFIX | `spec/VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md`, confirmation and fix of each RTL bug |
| CMP | `research/tbd076_pre_fix/regression_compare_20261203.md`, 62-build regression before and after DEC-173 |

### 1.4 Abbreviations

| Term | Meaning |
|---|---|
| BFM | Bus functional model; here the reference node `can_bfm` |
| BRS, ESI, FDF, DLC | Bit rate switch, error state indicator, FD format, data length code (ISO fields) |
| BUSMON | The passive bus monitor `can_bus_monitor`; also the prefix of its log lines |
| DUT | Design under test, one instance of `m_canfd_top` |
| SB | The bus scoreboard in `sys_env.svh`; log prefix `BUSMON-SB` |
| SYS-C-nn / SYS-F-nn | Scenario IDs of the system test tables in HDS 15.5.4 |
| TDC | Transmitter delay compensation (ISO 7.3.2) |
| TT | Time-triggered CAN (ISO 11898-4 based option of the IP) |
| tq, tn | Time quantum; nominal bit time |
| TEST-nnn, REQ-xxx-nnn, DEC-nnn, TBD-nnn | Test, requirement, decision and open-item rows of the HDS |

---

## 2. Verification strategy

### 2.1 Goals

1. Every frame that a DUT puts on the wire follows ISO 11898-1:2024 coding and timing, judged by a checker that never reads a DUT signal.
2. Every frame on the wire is one that software asked for (or is declared as built by hardware).
3. Every DUT receives, stores, acknowledges and signals the frames of the other nodes and of an independent reference node as the HDS register and memory map defines.
4. The error, fault-confinement, mode, power, time-triggered, timestamp, DMA, interrupt and safety features behave as the HDS states, under the disturbances the HDS names.
5. Each RTL bug fix comes with a test that fails on the RTL before the fix and passes after it (applied from fix phase P8 on; see BUG section 2.3 and section 6.6 below).

### 2.2 Levels

The work is done at four levels. Page 2 of the diagram (Figure 2) shows the oracle of each level and how it is qualified.

| Level | Scope | Location | Simulator | Oracle |
|---|---|---|---|---|
| 0 Models | Independent Python models written from ISO and the HDS | `verification/models/` | Python | Self-tests; reference vectors for levels 1 and 3 |
| Qualification | The oracles themselves, without any DUT | `verification/tests/env_qual/`, `run_busmon_qual.py`, `run_txh_functions.py` | Verilator, iverilog | Model vectors, deliberate faults, package mutants |
| 1 Unit | One module or a small cluster (bit timing, stuffing, protocol engine, CDC, TT, interrupt, wake) | `verification/tests/unit/`, `run_regression.py` | Verilator | Pass pattern per test; model co-simulation for the protocol engine |
| 2 Block | Tx handler arbitration pipeline with RAM and CDC | `verification/tests/txh_pipeline/` | iverilog | Self-checking bench with a checker qualification |
| 3 System | Three complete DUT nodes, a reference node, a bus model, a passive monitor and a scoreboard | `verification/env/system/`, `verification/tests/system/` | Verilator | Test checks + monitor + scoreboard (section 6) |

### 2.3 Principles

- **Independent oracles.** The checker of the wire (monitor) and the reference node are written from ISO only and share no code with the RTL. Their common coding package `can_iso_pkg` is qualified against the independent model `can_frame_model.py` before it is trusted (section 6.2).
- **The tools judge, not the author.** A system run passes only on the five machine-checked conditions of `run_system.py` (section 6.4). No result is entered by hand.
- **Fail before, pass after.** A fix is accepted with a test that detects the old RTL (BUG section 2.3; levels E2 and E3).
- **Evidence is kept.** Each run folder keeps `run.log`, `build.log`, `receipt.json`, `command.json`, `input_hashes.json` and `tool_versions.json` (section 4.10); build intermediates are deleted after each run.
- **Time budget.** One test, build plus run, must finish within 30 minutes. On 2026-12-03 the longest run was `tb_sys_bfm` with 603.6 s, and the longest build of the 62-build regression was `tb_sys_fifo` with 603.1 s (section 8).

### 2.4 Method allocation

| Feature group (HDS) | Unit level | System level | Reference node | Monitor checks | Status of the method |
|---|---|---|---|---|---|
| Frame coding (Classic, FD, CRC, stuffing, stuff count) | bsp_frame_tx / rx co-simulation, bsp_iso_rx, bsp_rand, stuf_fixed_form | fd, fd5, arb, smoke and every other test | B1, B2 | 4, 6, 13, 15 | Measured |
| Bit timing, synchronisation, oscillator tolerance, TDC | btl_* (22 rows), tdc_* | fd5, lbkfd5 (TDC), clock offsets ±0.3 % in all tests | B1-B3 (clock ±0.3 %) | 1, 2 | Measured |
| Arbitration, join at SOF (TBD-076) | - | arb | B3, B8 (join counters) | 1, 4 | Measured |
| Error detection, error frames, fault confinement, bus-off | bsp_events_*, bsp_ack_tolerance | err, boff, delerr, fderr, fdrep, ovl, integ, esi | B4-B7 | 3, 7-12 | Measured; TEC / REC not modelled in the reference node |
| Operating modes (monitoring, restricted, loopback) | - | mode, monitor, lbkfd, lbkfd5 | - | all | Measured |
| Rx filtering, FIFOs, Tx handler | rxh_nd_pair | flt, fifo, tout, txh pipeline bench | B1 | - | Measured |
| Interrupts, timestamps, DMA | irq_event_map | irq, rvinj, ts, tsx, tsx16, dma | - | - | Measured |
| Power, wake-up, partial networking | wake_faddr, pwr_eml_dec112 | pwr, pnwake, rv | - | - | Measured |
| Time-triggered CAN | tt_cmd_done, tt_extsync* | tt, ttb, ttg, ttm, ttn, ttr, ttw, trgp, txcp, san | - | all | Runs; 11 builds fail on the scoreboard (section 8.2) |
| Safety mechanisms SM-03 ... SM-16 | init_pnf, wprot_init_hold, cdc_cmd_stop | saf*, safev, clkm, regp, fsmc, dcls*, e2e, dma, trgp, txcp, san, rvstop, prot, lock, srst | - | all | Runs; e2e, dcls, rvstop, san fail (section 8.2) |
| Parameter configurations | param_elab (35 configurations) | defines of system_tests.txt | - | - | Elaboration result not retained |
| Code and functional coverage | run_bsp_coverage.py | run_sys_coverage.py | - | - | Not measured |
| Assertions (SVA) | - | - | - | - | Not implemented |

---

## 3. Environment architecture

### 3.1 System environment

![Figure 1 - System simulation environment](figures/dv_env/dv_env_p1_system.svg)

*Figure 1 - System simulation environment (page 1 of `dv_env_diagram.drawio`).*

One system test is one SystemVerilog module `tb_sys_NAME` in `verification/tests/system/`. It includes `sys_env.svh`, which instantiates:

- three DUT nodes `n0`, `n1`, `n2` (`can_node`, each one complete `m_canfd_top` with its own clocks, reset, APB driver and message RAM model);
- one reference node `bfm` (`can_bfm`), connected to bus port 3;
- one bus model `bus` (`can_bus`), which instantiates the passive monitor `bus.mon` (`can_bus_monitor`).

The bus scoreboard is code inside `sys_env.svh`. Tests of the error and receive groups also include `sys_err_env.svh` (SOF-counted injector) and `sys_rx_env.svh` (filters and FIFOs).

The node clocks differ on purpose: the CAN clock half periods are 12.5375 / 12.5 / 12.4625 ns (40 MHz ±0.3 %) unless a test sets the macros `CAN_HALF_N0..2` (43 of 62 sources use 12.5 ns for all three nodes; inventory in section 7.1.1). The CAN resets are released 0 / 37 / 81 ns after the bus reset, so the nodes never start in phase.

### 3.2 Verification levels and oracles

![Figure 2 - Verification levels and oracles](figures/dv_env/dv_env_p2_levels.svg)

*Figure 2 - Verification levels, the oracle of each level, and the status of 2026-12-03 (page 2).*

### 3.3 Verdict flow

![Figure 3 - Verdict of a run](figures/dv_env/dv_env_p3_verdict.svg)

*Figure 3 - How a run and a suite get their verdict (page 3).*

### 3.4 File map

| File | Lines | Role |
|---|---|---|
| `verification/env/system/sys_env.svh` | 305 | Instances, verdict bookkeeping, node wrappers, frame helpers, bus scoreboard |
| `verification/env/system/can_node.sv` | 327 | One DUT node: clocks, reset, APB driver, RAM model, knobs, watches |
| `verification/env/system/can_bus.sv` | 93 | Wired AND, per-port delay, forcing, edge recorder, monitor instance |
| `verification/env/system/can_bus_monitor.sv` | 427 | Passive ISO monitor, 15 checks, excuse rule, frame records |
| `verification/env/system/can_bfm.sv` | 335 | Reference node (ISO BFM) |
| `verification/env/system/can_iso_pkg.sv` | 365 | ISO coding package: encoder, CRC, stuffing, streaming decoder |
| `verification/env/system/sys_err_env.svh` | 62 | Error injector and helpers |
| `verification/env/system/sys_rx_env.svh` | 69 | Filter and FIFO helpers |
| `verification/env/system/dcls_wave.svh`, `e2e_wave.svh` | 50, 89 | Optional VCD windows (`VCD_N=1`) |
| `verification/env/run_system.py` | 125 | One-test runner and pass rule |
| `verification/env/run_system_suite.py` | 48 | Serial suite runner |
| `verification/env/system_tests.txt` | 66 | 62 build entries of the system regression |
| `verification/env/run_regression.py` | 219 | Unit regression (51 rows) |
| `verification/env/run_busmon_qual.py` | 129 | Qualification of the package and the monitor |
| `verification/tests/env_qual/tb_iso_pkg_qual.sv`, `tb_busmon_qual.sv` | 119, 201 | Qualification benches |
| `verification/models/can_frame_model.py` | 253 | Independent ISO frame model |
| `verification/env/run_sys_coverage.py`, `run_bsp_coverage.py` | 148, 108 | Coverage scripts (no result exists) |

Make targets (`Makefile:25-80`): `make verify` (unit regression), `make system TB=tb_sys_NAME`, `make system-suite SYSTEM_TESTS=...`, `make system-all`, `make txh-pipeline`, `make txh-baseline`, `make txh-negative`, `make txh-functions`, `make lint`, `make rule`, `make elaborate`, `make dead-reg`.

---

## 4. Component description

The sub-sections follow the files. Each lists the purpose, the interface, the behaviour, and the limitations that the file itself states.

@@INV8@@


---

## 5. How to write a system test

### 5.1 File template

Each test is one file `verification/tests/system/tb_sys_NAME.sv` with one module of the same name. The file starts with a header comment that the review uses as the test contract. `tb_sys_esi.sv:1-19` is a complete example:

```systemverilog
`timescale 1ns/1ps
// ---------------------------------------------------------------------------------------------------------------
// Testcase  : tb_sys_esi (SYS-F-ESI, review finding F-7)
// Purpose   : what behaviour is checked and why it matters
// Priority  : high / medium / low, with the reason (which defect it would let through)
// Config    : nodes, options, bit rates, TDC, clocks
// Flow      : A ..., B ..., C ...   (the software-visible sequence of each case)
// Checks    : C1 ..., C2 ...         (one line per checkpoint, each mapped to chk() calls)
// Oracle    : ISO clause and HDS section that give the expected values
// Defect    : the RTL defect the test is designed to detect
// Replay    : python verification/env/run_system.py tb_sys_esi
// Waveform  : not captured / file name and window
// ---------------------------------------------------------------------------------------------------------------
`define BUS_D0 0            // optional macros before the include: bus delays, clock half periods, data rate
`define CAN_HALF_N0 12.5
module tb_sys_esi;
`include "sys_env.svh"      // plus "sys_err_env.svh" / "sys_rx_env.svh" when needed
  initial begin
    #2000;
    fork n_configure(0, 32'h000000C0, 2, 8'd0); n_configure(1, ...); n_configure(2, ...); join
    #40000;                                     // bus integration
    case_begin("SYS-F-ESI", "title");
    ...                                         // stimulus, then chk(cond, "what, expected value") per checkpoint
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #100000000; $display("TB FAIL watchdog at %0t", $time); $finish; end   // test watchdog
endmodule
```

Not every existing file follows the template: `tb_sys_smoke` has no header, and several headers have no check list (section 7.1.2, column "Checks listed in header").

### 5.2 Build-time configuration

| Macro or define | Where | Effect |
|---|---|---|
| `BUS_D0..BUS_D3` | test file, before the include | One-way delay per bus port in ns (port 3 = reference node) |
| `CAN_HALF_N0..2` | test file | CAN clock half period per node; default ±0.3 % around 12.5 ns |
| `TXH_PIPE_N0..2` | test file or `+define+` | Tx handler pipeline stages per node (default 0) |
| `DATA_MBIT`, `FD_OPTS`, `FD_TDCO` | test file | Data rate 2 or 5 Mbit/s, FD options word, TDC offset |
| `BFM_DEV` | test file | Clock deviation of the reference node |
| `TT_EN_N`, `SAF_MASK_N`, `SAF_LOCK_N`, `TS_W_N`, `TS_EXT_N`, `IRQ_INJ_N`, `DCLS_HELD_N` | `system_tests.txt` entry `test,DEFINE=value` | DUT build parameters (decoded in `can_node.sv:2-29`; `SAF_MASK_N` bit map in section 7.1.1) |
| `VCD_N` | `+define+VCD_N=1` | dcls and e2e write a small VCD |
| `RB_TRACE` | build define | rand_big may write a VCD window |

### 5.3 Environment API

| Call | Purpose |
|---|---|
| `case_begin(id, title)`, `chk(cond, what)`, `case_end()` | Verdict bookkeeping. `chk` counts a check and prints `FAIL [case] what` when `cond` is false |
| `n_configure(n, opts, data_mbit, tdco)` | Software initialisation of node n (bit timing, RAM sections, FIFO, Tx buffers); also tells the monitor the node options |
| `n_put_tx(n, buf, id29, xtd, rtr, fdf, brs, dlc, data, marker)`, `n_tx_request(n, mask)` | Write a Tx element into the RAM model and request it |
| `send_frame(s, b, f, marker)` | put + request + wait up to 3 ms + `chk` that the buffer completed |
| `n_wait_tx_done(n, b, timeout, ok)` | Poll TXB_DONE every 1 µs and clear it |
| `n_rx0_pop(n, got, w0, w1, w2, data)`, `expect_rx(r, who, f)`, `expect_rx_empty(r, who)` | Read and acknowledge the oldest Rx FIFO 0 element; compare it with a frame (`check_rx`: id, XTD, RTR, FDF, BRS, DLC, data up to the DLC) |
| `n_apb_write / n_apb_read`, `n_ecnt(n, tec, rec)` | Register access, error counters |
| `mk_std`, `mk_ext`, `mk_fd`, `rand_data`, `dlc_bytes` | Frame constructors (random data) |
| `frames_on_bus()` | Frame count of the bus edge recorder |
| `bfm.configure`, `bfm.send`, `bfm.wait_done`, `bfm.pop_rx`, `bfm.ack_en`, `bfm.err_passive`, `bfm.early_sof` | Reference node control |
| `bus.mon.allow(on, why)` | Excuse monitor coding findings for a deliberate violation (must state why) |
| `sb_allow_unmatched(why)` | Declare frames on the wire that are built by hardware (TT reference message) |
| `inj_kind`, `inj_left`, `inj_off`, `inj_len` (sys_err_env) | SOF-counted bus disturbance |
| `inj_dom`, `inj_rec`, `rxd0..2` | Direct bus or receive-pin disturbance |
| `nK.ram_extra`, `nK.bus_clk_en`, `nK.saf_inj`, `nK.mram_err_cor / unc`, `nK.tt_evt`, `nK.ts_ext`, `stop_reqK`, `trcv_wakeK` | Node knobs |

### 5.4 Rules for a test

1. **Check every expected value with `chk`.** A printed value that is not passed to `chk` is not a check. Each header checkpoint must map to at least one `chk` call with the expected value in its message.
2. **Expected values come from ISO or the HDS, never from a waveform of the DUT.** The header names the clause (`Oracle` line).
3. **Count frames on the wire when the number matters** (`frames_on_bus()`), and check Rx FIFOs for single copies (`expect_rx_empty`), so a repeated or missing frame is detected.
4. **Declare every deliberate violation.** Use the injector or `inj_dom` / `inj_rec` / `rxdN` so that the monitor opens an injection episode, or call `bus.mon.allow(1, "why")` around a deliberate coding violation, and close it with `allow(0, ...)`. Never silence the monitor for a whole test.
5. **Declare hardware-built frames.** A test whose DUT builds frames itself (TT reference message) must call `sb_allow_unmatched("why")`. None of the current TT tests does (section 10, item 3).
6. **Hierarchical writes into the DUT** (for example `n1.dut.u_eml.reg_tec = 140` in `tb_sys_esi`) are fault injection, not stimulus. List them in the header, and do not use them to reach a state that the software flow can reach.
7. **Keep the test within 30 minutes** (build plus run). The runner stops the simulation after `VLSIT_SIM_TIMEOUT_S` (1800 s) and the build after 1200 s.
8. **Register the build** in `verification/env/system_tests.txt` (`tb_sys_NAME[,DEFINE=value...]`) and add or update its TEST row in the HDS.
9. **No debug copies in the regression.** A copy with debug prints and shortened waits (the case of `dmad`, `sand`, `ttx0`, section 7.1.3) must not be a build entry.

### 5.5 Running a test

```powershell
python verification/env/run_system.py tb_sys_esi
```

```powershell
python verification/env/run_system.py tb_sys_dcls +define+SAF_MASK_N=4096 +define+VCD_N=1
```

```powershell
python verification/env/run_system_suite.py @verification/env/system_tests.txt
```

The runner prints `RESULT: <top> <status> checks= <n> run= <id>` and writes `verification/sim/<top>_<UTC stamp>/`. Environment variables: `VLSIT_SIM_TIMEOUT_S`, `VLSIT_RUN_ARGS` (plusargs), `VLSIT_MAKE_JOBS`, `VLSIT_OPT`, `VLSIT_COV`, `VLSIT_KEEP_BUILD`.

### 5.6 Review checklist for a new or changed test

| # | Question |
|---|---|
| 1 | Does the header state purpose, configuration, flow, checks, oracle, defect and replay command? |
| 2 | Does every header checkpoint have a `chk` with the expected value? |
| 3 | Are the expected values traceable to ISO or the HDS, not to observed DUT behaviour? |
| 4 | Would the test fail if the targeted defect were present? (Ideally shown by a run on the old RTL or a mutant.) |
| 5 | Are monitor allowances and `sb_allow_unmatched` limited to the deliberate part and justified? |
| 6 | Are hierarchical DUT writes listed and necessary? |
| 7 | Does the run log show `BUSMON SUMMARY ... fail=0` and `BUSMON-SB SUMMARY ... unmatched=0` with a meaningful number of checked edges and matched frames? |
| 8 | Is the run under 30 minutes and is it in `system_tests.txt` with a TEST row? |

---

## 6. How correctness is ensured

### 6.1 Three oracles at the system level

A system run is judged by three oracles that use different sources (Figure 2, lower part):

| Oracle | Source of the expected behaviour | What it reads | What it detects | What it cannot detect |
|---|---|---|---|---|
| Test checks (`chk`) | HDS register and memory map, software flows, ISO clauses named in the header | DUT registers through APB, the RAM model | Wrong stored content, flags, counters, interrupts, state | Anything the author did not check |
| Bus monitor | ISO 11898-1:2024 only, through `can_iso_pkg` | The wire and the injector controls; never a DUT signal | Coding, timing, error-flag and delimiter violations by any node, including a node that the test does not look at | Which node had to flag; content that is coded correctly but is not what software asked for |
| Bus scoreboard | The Tx elements that software wrote (testbench RAM) and the reference node log | Monitor records and the testbench RAM | Frames on the wire that nobody requested (corruption with a matching CRC, spurious or duplicated transmission) | A requested frame that never appeared; frames built by hardware unless declared |

The reference node adds a fourth, independent party: in `tb_sys_bfm` / `tb_sys_bfm5` the DUTs must exchange frames with a node written from ISO, so two DUTs cannot agree on a shared misunderstanding of the standard (the "DUT-to-DUT" risk of an environment made only of copies of the same RTL).

### 6.2 Qualification of the oracles

Before the oracles were trusted they were qualified without any DUT (section 7.3 for the details):

| Oracle part | Qualification | Result (2026-12-03) |
|---|---|---|
| `can_iso_pkg` encoder | Wire bits equal to `can_frame_model.py` for 384 vector rows, with and without ACK (E1) | PASS |
| `can_iso_pkg` decoder | Reads back every row (D1), reports a missing ACK (D2), detects every single-bit flip between SOF+1 and the ACK delimiter (D3) | 77754 of 77754 flips detected |
| `can_iso_pkg` sensitivity | 10 hand-made mutants (CRC init and polynomial, SBC parity, stuffing, decoder checks) | 10 of 10 killed (per-mutant folders) |
| Monitor, positive | clean (2 Mbit/s), clean5 (5 Mbit/s), arb, noack, driven by reference-node instances only: no finding | fail=0 in all four |
| Monitor, negative | flip (one wire bit per frame), clkdev (2 % clock error), rate (wrong data rate), dlate (F-16 flag at the data rate) | Findings in all four (16, 983, 48, 2) |
| Monitor, control | dok: same bit error with a correct nominal flag | Exactly 1 finding, no flag finding |
| Tx handler functions | 294144 comparisons against the frozen baseline Tx handler; one mutant | 0 mismatches; mutant detected |
| Tx handler pipeline bench | Known-bad observation substituted once per case | 17 of 17 detected |
| Unit bit timing benches | Rows at 4x and 6x the ISO oscillator limit must produce wrong samples | 72, 240 and 482 wrong samples as required |

### 6.3 Excuse rule of the monitor

A disturbance test makes the bus violate ISO on purpose. The monitor must then not fail, yet it must still catch a DUT that reacts wrongly. The rule (`can_bus_monitor.sv:145-155`):

- A **structural** finding (timing, flag length, dominant run, late flag) is excused only while the bus is physically forced (`inj_dom` / `inj_rec` active, or released less than 2 nominal bits ago) or when the error frame began under force.
- A **coding** finding (stuff, form, CRC, delimiter, overload position) is excused while an injection episode is open (any injector input, including `rxdN`, until bus idle after 3 intermission bits) or while the test has set an allowance with `bus.mon.allow`.
- Excused findings are counted (`excused=` in the summary) and never disappear silently.

Consequence for review: the strength of a disturbance test depends on how long its episodes and allowances stay open. `tb_sys_bfm` declares allowances only in B4, B5 and B6 (`tb_sys_bfm.sv:283-343`) and reports `excused=3`.

### 6.4 Pass rule

`run_system.py:110-117` gives `pass` only if all five conditions hold: exit code 0; `TB PASS: N checks, 0 errors` with N > 0; no `TB FAIL` anywhere in `run.log`; `BUSMON SUMMARY ... fail=0`; `BUSMON-SB SUMMARY ... unmatched=0`. Any monitor or scoreboard finding is printed as `TB FAIL [BUSMON]` or `TB FAIL [BUSMON-SB]`, so condition 3 also catches findings that occur before the summary. A suite passes only if every build passes (`run_system_suite.py:47-48`).

### 6.5 Evidence and reproducibility

Each run writes `command.json` (build and run argv), `input_hashes.json` (SHA-256 of every RTL file of `filelist.f`, every environment file and every system test), `tool_versions.json` (Python, Verilator, g++, make, shell), `build.log`, `run.log` and `receipt.json` (status, exit codes, elapsed times, the two summary lines, the check count, disk use). Limits: the receipt field `waveform` is a constant string even when a VCD is written, and `peak_ram` is `not_measured` (section 10).

### 6.6 Fail-before / pass-after for bug fixes

BUG section 17 classifies the 101 RTL fixes by the strength of the evidence that the test detects the old RTL: 15 fixes have mutation or fix-undone evidence (E3), 18 a before / after measurement (E2), 54 only a first-run failure (E1) and 14 only static checks (E0). The latest fix, DEC-173 (TBD-076, join of arbitration at a foreign SOF), was checked by:

- new counters in `tb_sys_bfm` on the join signal `w_tx_join`: case B3 reports "node 0 joined 10 times (IDLE 10, INTERM 0) in 10 rounds" and checks `n_join0 > j0`; case B8 checks one join per round in INTERM;
- a full 62-build regression with the RTL before and after the fix: the same 44 builds pass and the same 18 builds fail with identical first failure lines (CMP).

### 6.7 Residual risk of the method

- Test checks are written by the same team as the RTL; a missing check is not visible to any tool except a mutation campaign, which has not been run on the DUT at the system level.
- The reference node does not model TDC, error counters, error-passive behaviour or bus-off, so these are judged only by DUT-to-DUT tests and the monitor.
- The monitor checks the wire, not which node had to react; a node that fails to flag while another node flags is not detected by the monitor.
- The scoreboard does not check that every requested frame appeared.
- No coverage is measured, so the completeness of the stimulus is not known (section 9).

---

## 7. Test inventory

### 7.1 System tests

#### 7.1.1 Build list

@@INV1.1@@

#### 7.1.2 Per-test table

@@INV1.2@@

#### 7.1.3 The four builds dmad, txcd, ttx0 and sand

@@INV3@@

#### 7.1.4 Reference node tests tb_sys_bfm and tb_sys_bfm5

@@INV1.3@@

#### 7.1.5 Constrained-random test tb_sys_rand_big

@@INV1.4@@

### 7.2 Unit tests

#### 7.2.1 Regression rows

@@INV4.1@@

#### 7.2.2 Unit testbench files

@@INV4.3@@

### 7.3 Oracle qualification

@@INV5Q@@

### 7.4 Tx handler pipeline, tools and models

@@INV6@@

---

## 8. Results

### 8.1 Summary

| Campaign | Date | Builds or rows | Pass | Fail | Not evidenced |
|---|---|---|---|---|---|
| System regression (`system_tests.txt`) | 2026-12-03 | 62 | 44 | 18 | - |
| Reference node tests (bfm, bfm5) | 2026-12-03 | 2 | 2 (4446 checks each) | 0 | - |
| Unit regression (`run_regression.py`) | 2026-12-03 | 51 | 44 with logs | 0 | 7 (no stored log) |
| Package qualification | 2026-12-03 | 384 rows | PASS | - | - |
| Package mutants | 2026-12-03 | 10 | 10 killed | - | - |
| Monitor qualification | 2026-12-03 | 9 scenarios | 9 | 0 | - |
| Tx handler pipeline | 2026-12-03 | 3 modes + negative | PASS | - | - |
| tb_sys_rand_big | - | - | - | - | No retained run |
| Coverage | - | - | - | - | Not measured |

The 18 failing system builds fail identically with the RTL before DEC-173 (CMP), so none of them is caused by the latest fix. 14 fail only on the monitor or the scoreboard, 4 also fail their own checks. None of the 18 has been triaged to a root cause yet; the observations below are what the files show.

@@INV2@@

### 8.5 Unit regression evidence

@@INV4.2@@

---

## 9. Coverage and assertion status

@@INV7@@

### 9.4 Summary of the coverage position

- **Code coverage: not measured.** The scripts exist and would give line and toggle coverage per RTL file; no output exists.
- **Functional coverage: not implemented.** No covergroup or cover property exists. The only coverage-style counters are the join counters of `tb_sys_bfm`.
- **Assertions: not implemented.** The HDS SVA rows describe intended properties; none is in the code.
- **Requirement coverage: not counted.** HDS section 19 maps requirements to TEST / SVA / COV rows, but no count and no machine-readable map exist, and 18 system builds are named by no TEST row (section 10, item 11).

---

## 10. Known gaps and inconsistencies

The items below were found while collecting the facts for this document. They are listed so that the reviewer can judge them; none has been corrected in the test files.

### 10.1 Inconsistencies between files

@@INV9@@

### 10.2 Gaps of the method

| # | Gap | Effect |
|---|---|---|
| G1 | No measured code or functional coverage | Completeness of stimulus unknown |
| G2 | No SVA, no formal | Interface and FSM properties are checked only where a test looks |
| G3 | No system-level mutation campaign on the DUT | The strength of the test checks is unmeasured |
| G4 | Scoreboard does not report requested frames that never appeared | A lost transmission is caught only if a test checks it |
| G5 | Reference node lacks TDC, TEC / REC, error passive, bus-off | These are judged only DUT-to-DUT |
| G6 | `tb_sys_rand_big` has no retained run and is not in the regression | Constrained-random stimulus is not part of the evidence |
| G7 | Watches DCLS_WATCH / HELD_WATCH are printed, not judged | A lockstep difference outside a test check does not fail the run |
| G8 | Receipt field `waveform` is constant; no waveform evidence for the priority tests | Review of timing by waveform is not possible from the stored runs |
| G9 | 18 system builds fail and are not triaged | Their features (TT, e2e, dcls, rvstop, initx, txcd, dma variant, san variant) are not verified at the system level today |
| G10 | Unit regression rows 1-7 have no stored evidence | "51 of 51" is evidenced for 44 rows only |

---

## 11. Recommendations

Ordered by the risk they remove.

1. **Triage the 18 failing builds.** For the 11 TT builds, confirm that the unmatched dlc-1 frames are TT reference messages and declare them with `sb_allow_unmatched`, or better, teach the scoreboard to accept reference messages from the TT configuration of the node. For e2e and dcls, confirm whether the flipped Tx payload explains the unmatched frames and declare it. For initx and rvstop, decide whether a mid-frame stop must be declared to the monitor or is a DUT defect. For txcd, dmad, sand and ttx0, either remove the debug copies from `system_tests.txt` or fix them; txcd is a distinct scenario and needs a TEST row.
2. **Measure coverage.** Run `run_sys_coverage.py` and `run_bsp_coverage.py` within the 30-minute budget per build, keep the merged data, and record line and toggle numbers per module in the HDS.
3. **Add a requested-but-missing check to the scoreboard.** Track every TXB_REQ and every `bfm.send`, and fail at the end of the test for any request that neither completed nor was cancelled or declared.
4. **Run a system-level mutation campaign** on a small set of RTL mutants per feature group to measure the strength of the test checks.
5. **Add SVA** for the APB interface, the message RAM interface and the CDC handshakes, at least in simulation.
6. **Bring `tb_sys_rand_big` into the evidence**: a fixed seed list, retained logs, within 30 minutes per seed.
7. **Capture waveforms** for the ten highest-risk tests in a narrow window and record the file in the receipt.
8. **Clean up the HDS verification chapter**: counts, stale TEST rows, missing paths and the coverage wording listed in section 10.1.

---

## Appendix A - Reproduction

```powershell
make verify
```

```powershell
make system-all
```

```powershell
python verification/env/run_system.py tb_sys_bfm
```

```powershell
python verification/env/run_busmon_qual.py
```

```powershell
python verification/env/run_busmon_qual.py iso_pkg_mutants
```

```powershell
make txh-pipeline
```

```powershell
python verification/env/tools/make_dv_env_diagram.py
```

Run folders appear in `verification/sim/`. The regression of 2026-12-03 is in the three suite folders `verification/sim/system_suite_20261203T150007_*`.
