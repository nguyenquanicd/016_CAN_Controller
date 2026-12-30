# RDC review of m_canfd_top

Reset-Domain Crossing (RDC) review of the CAN FD controller `016_CAN_Controller`, commit b409b83, dated 2026-12-08. It is the companion of `../cdc_2026-12-08/vlsit_cdc_2026-12-08.md` and uses the same flat-netlist trace (Yosys + slang, default build and maximum build TT + EXTSYNC + TS_EXT + SAF_LEVEL 2 + DCLS). The trace resolved the asynchronous reset cone of every storage cell.

## 1. Summary

| Item | Value |
|---|---|
| Design | `m_canfd_top` |
| RTL | `rtl/filelist.f`, 45 files plus `m_canfd_regpar_map.svh`; SHA-256 in `../cdc_2026-12-08/input_hashes.txt` |
| SDC | Reference SDC of HDS 17.1.3, extracted to `../cdc_2026-12-08/m_canfd_top.sdc` (SHA-256 4ca3c3d4...) |
| Tool report | none, 0 violations |
| Waiver | absent |
| domains | 3 |
| crossings | 12 (pulse 2, level 10) |
| Mechanisms | 5 used, 0 claimed |
| Violations | 0 total, 0 active, 0 waived |
| groups | 2 |
| Verdicts | fix RTL 0, fix SDC 1, waive 1, not RDC 0 |
| Gate | `vlsit_review_gate.py metrics`: `RESULT: PASS, 3 finding(s)`, waivers 1/10 |
| Check | `RESULT: PASS (0 error(s), 0 warning(s), 9 section(s), 5 figure(s), 2 group(s))` |

**Reset structure.** The structure is clean.

- Every storage cell has exactly one asynchronous reset source:
  - the CAN reset synchroniser (1025 cells in the default build, 1059 in the maximum build);
  - the BUS reset synchroniser (1581 / 1690);
  - in the DCLS build, the sequenced shadow reset `reg_rel` (143 cells).
- The two synchroniser cells themselves are reset by the raw pins.
- No flop takes its reset from a combinational signal, from the other domain, or from a software register.

**Main result.** The CDC primitives have no protection against a reset that is asserted in one domain only:

- the event synchroniser, which pulses on any toggle change;
- the AFIFO, whose pointers reset per domain;
- the handshake, whose bundle resets per domain.

The design relies on REQ-RESET-002 ("The SoC shall assert both domain resets together") and on the HDS 7.3 sentence "Warm and partial resets are not supported". That is accepted as a waiver with a precise invalidation condition (G-01). The reset false path of the SDC names an instance that does not exist (G-02).

## 2. Inputs

| Input | Path | SHA-256 | Present |
|---|---|---|---|
| RTL | `rtl/` (filelist.f), 000_Common/rtl_lib, 001_AsyncGrayFIFO/rtl | per file in `input_hashes.txt` | yes |
| SDC | HDS 17.1.3 code block (`spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` lines 4031-4064) | 4ca3c3d40a3456853794b43d64a9a034db5009bed133ebb9bb62a00b41043209 | yes |
| Specification or reset requirement | `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` (REQ-RESET-002, 7.2 RDC-001, 7.3, DEC-059) | b2c400b6acc4637f59a7fdd2f1c267c10cae7399846d05f8811c9026aaf2855d | yes |
| Tool report | none | - | no |
| Waiver | none | - | no |

## 3. Reset domains

| Domain | Reset signal | Assertion | Flops | Clock | Source (file:line) | SDC constraint |
|---|---|---|---|---|---|---|
| RST-CAN | `o_rst_n_can` of `u_rst.u_vlsit_rst_sync_0` (`i_rst_n_can`) | asynchronous assert, synchronous release (2-FF cell `VLSIT_CELL_SYNC_2FF_RN`, D tied high) | 1025 (default), 1059 (max) | CLK_CAN | m_canfd_rst.sv:48 | false path from `i_rst_n_can`, SDC line 23 (object not found, G-02) |
| RST-BUS | `o_rst_n_bus` of `u_rst.u_vlsit_rst_sync_1` (`i_rst_n_bus`) | asynchronous assert, synchronous release | 1581 (default), 1690 (max) | CLK_BUS | m_canfd_rst.sv:48 | SDC line 23 (object not found, G-02) |
| RST-SHADOW | `w_rst_n_shadow = reg_rel[DLY-1]` | asserted with RST-CAN (`reg_rel` resets to 0), released `PARA_CANFD_DCLS_DLY` CAN clocks later | 143 (max build, `SAF_DUP_EN=1`) | CLK_CAN | m_canfd_dcls.sv:372 | none needed (registered reset, same clock) |

The domain pairs relate as follows:

- RST-CAN and RST-BUS are **asynchronous**: two pins, two synchronisers, two clocks.
- RST-SHADOW is **synchronous** to RST-CAN and sequenced after it, on the same clock and from the same source.

## 4. Reset domain crossings

| Id | Signal | From (flop, domain) | To (flop, domain) | Function | Pulse or level | Relationship | Mechanism | Evidence |
|---|---|---|---|---|---|---|---|---|
| D-01 | `i_rst_n_can` | pin | `u_rst.u_vlsit_rst_sync_0`, RST-CAN | CAN-domain reset with synchronised release | level | async (pin) | async_assert_sync_deassert | m_canfd_rst.sv:48, SDC line 23 |
| D-02 | `i_rst_n_bus` | pin | `u_rst.u_vlsit_rst_sync_1`, RST-BUS | BUS-domain reset with synchronised release | level | async (pin) | async_assert_sync_deassert | m_canfd_rst.sv:48, SDC line 23 |
| D-03 | `reg_ready_*_local` | `u_rst`, RST-CAN / RST-BUS | `u_rst.u_canfd_sync_bit_0/1`, peer domain | two-way readiness that blocks CDC traffic after release | level | asynchronous | sequencer | m_canfd_rst.sv:95, m_canfd_rst.sv:106 |
| D-04 | DCLS inputs, `w_rst_n_shadow` | main core, RST-CAN | shadow core, RST-SHADOW | shadow released later; compare enabled one clock after release | level | synchronous | sequencer | m_canfd_dcls.sv:365 |
| D-05 | event toggles, event_sync 0/3/4/5/6/7/8 | `reg_req_tgl`, RST-CAN | `reg_req_seen`, `reg_event_pulse`, RST-BUS | interrupts, TT irq, TDC timeout, command done, INIT set, faults, Rx overrun | pulse | asynchronous | none | m_canfd_cdc.sv:741 |
| D-06 | event toggles, event_sync 2/9 | RST-BUS | RST-CAN | wake acknowledge, Rx-buffer new data | pulse | asynchronous | none | m_canfd_cdc.sv:973 |
| D-07 | AFIFO write Gray pointers (Rx, trigger) | RST-CAN | `u_sync_wr_gray`, RST-BUS | read-side fill level | level | asynchronous | none | m_canfd_cdc.sv:447 |
| D-08 | AFIFO read Gray pointers | RST-BUS | `u_sync_rd_gray`, RST-CAN | write-side free space | level | asynchronous | none | m_canfd_cdc.sv:391 |
| D-09 | handshake request and bundle, hsk 1/3/4/7/8 | RST-CAN | `reg_data_dst`, RST-BUS | status, Tx result, TT address, miss masks, window sequence | level | asynchronous | none | m_canfd_sync_hsk.sv:95 |
| D-10 | handshake request and bundle, hsk 0/2/5/6 | RST-BUS | `reg_data_dst`, RST-CAN | Tx frame, PN filters, TT RAM response, SGT preset | level | asynchronous | none | m_canfd_sync_hsk.sv:95 |
| D-11 | INIT and configuration bundle | `u_csr`, RST-BUS | `u_cdc.reg_cfg_can`, RST-CAN | INIT resets to 1; the copy is taken two CAN clocks later from settled reset values | level | asynchronous | crossing_flop | m_canfd_cdc.sv:361 |
| D-12 | level synchronisers (cmd, stop request/ack, txreq, txperm, wake, tx_pause) | RST-BUS / RST-CAN | peer 2FF | levels fall to their reset value, which is the inactive value | level | asynchronous | sync | m_canfd_cdc.sv:735 |

## 5. Reset mechanisms

### 5.1 `sync`

- RTL evidence: m_canfd_cdc.sv:735. The destination 2FF of each level resets to the inactive value: the `m_canfd_sync_bit` reset value is 0, and 1 for the receive level.
- Figure: ![sync](svg/01_sync.svg)
- Crossings: D-12.
- Risk if the assumption fails: none for these levels, because their reset value is their inactive value.

### 5.2 `async_assert_sync_deassert`

- RTL evidence: m_canfd_rst.sv:48. `m_vlsit_rst_sync` with `PARA_RST_SYNC_TYPE=2` is one `VLSIT_CELL_SYNC_2FF_RN` cell with D tied to `VLSIT_CELL_TIEH` and RN driven by the pin (`000_Common/rtl_lib/m_vlsit_rst_sync.sv`, `gen_sync2`).
- Figure: ![async_assert_sync_deassert](svg/02_async_assert_sync_deassert.svg)
- Crossings: D-01, D-02.
- Risk if the assumption fails: a release closer than the recovery time to a clock edge is resolved by the second stage. The SDC must not time the pin to the D input (G-02).

### 5.3 `sequencer`

- RTL evidence:
  - m_canfd_rst.sv:95 and m_canfd_rst.sv:106: `reg_o_ready_*` is set only when the peer's local-ready crossed the 2FF;
  - m_canfd_dcls.sv:365: the `reg_rel` shift chain, with `reg_cmp_en` one clock later.
- Figure: ![sequencer](svg/03_sequencer.svg)
- Crossings: D-03, D-04.
- Risk if the assumption fails: the readiness sequencer handles any release skew. It does not drop readiness fast enough on an **assertion** in one domain: 2 synchroniser stages plus `reg_o_ready_*` make 3 destination clocks (see G-01).

### 5.4 `crossing_flop`

- RTL evidence: m_canfd_cdc.sv:361. The CAN copy is loaded only on a change of the synchronised INIT, two or more CAN clocks after the BUS registers reached their reset values.
- Figure: ![crossing_flop](svg/04_crossing_flop.svg)
- Crossings: D-11.
- Risk if the assumption fails: none for a BUS reset, because the source is static before the capture.

### 5.5 `none`

- RTL evidence:
  - `m_vlsit_event_sync` (000_Common): the destination pulses whenever `w_req_sync != reg_req_seen`, and the output is not gated by readiness (m_canfd_cdc.sv:741);
  - AFIFO read valid gated by `i_cdc_ready_bus` (m_canfd_cdc.sv:447), which falls one BUS clock after the synchronised write pointer;
  - handshake destination capture (m_canfd_sync_hsk.sv:95), gated by readiness that falls after the request synchroniser.
- Figure: ![none](svg/05_none.svg)
- Crossings: D-05 to D-10.
- Risk if the assumption fails: section 7.1.

## 6. Tool violation summary

| Tool | Section | Rule | Severity | Count | Waived |
|---|---|---|---|---|---|
| none | - | - | - | 0 | 0 |

No RDC tool was run, and no report or waiver exists. The archive copy `VLSIT_BK/IP/016_CAN_Controller/rdc/` holds only `.gitkeep`.

## 7. Groups by root cause

| Group | Root cause | Members | Paths | Verdict | Evidence |
|---|---|---|---|---|---|
| G-01 | single-domain or skewed reset assertion; toggle, pointer and bundle crossings have no reset-side protection | D-05..D-10 | 7 + 2 event synchronisers, 2 AFIFOs, 9 handshakes | waive | m_canfd_cdc.sv:741, m_canfd_cdc.sv:447, m_canfd_sync_hsk.sv:95, m_canfd_rst.sv:112 |
| G-02 | reset false path names a nonexistent instance | D-01, D-02 | 2 | fix SDC | SDC line 23 |

### 7.1 G-01 Single-domain reset assertion

- Members: D-05, D-06, D-07, D-08, D-09, D-10.
- Root cause: every CDC primitive resets its two halves in their own domains, and readiness is withdrawn 3 destination clocks after the other domain enters reset (m_canfd_rst.sv:112). What happens when RST-CAN asserts alone while CLK_BUS runs:
  - **Event synchronisers (D-05).** Every bit whose `reg_req_tgl` was 1, which is every bit with an odd number of past events, returns to 0 asynchronously. After two BUS clocks the destination sees `w_req_sync != reg_req_seen` and emits a pulse. There is no readiness gate on that output. The result is spurious interrupt flags, spurious safety fault flags (event_sync_7), a spurious command done that clears pending rwi commands (event_sync_5), and a spurious INIT set (event_sync_6).
  - **AFIFOs (D-07).** The write Gray pointer resets to 0. Two BUS clocks later the read side computes a non-zero fill level from its own pointer, and `o_rx_frame_valid_bus` stays high for at least one clock before readiness falls. The Rx handler can pop an entry that is not a frame.
  - **Handshakes (D-09).** A request in flight still reaches the destination through the 2FF while `reg_data_src` has already reset asynchronously. The destination can capture a changing bundle as valid.
  - **Reverse direction (D-06, D-08, D-10).** A BUS-only reset has the same effects in the reverse direction. In addition, after a destination-only reset, every event bit whose source toggle is 1 produces one pulse after release.
- Verdict: waive
- Mechanism of the crossing: none at reset level. The protection is the system requirement REQ-RESET-002 ("The SoC shall assert both domain resets together") and HDS 7.3 ("Warm and partial resets are not supported"). With simultaneous assertion, the destination half is reset before it can use the spurious value: the pulse appears only after two destination clocks.
- Risk if accepted: if a SoC resets one domain alone, the domain that keeps running receives spurious interrupts, safety faults or a garbage Rx frame, and software may act on them. Examples are a bus-fabric warm reset, a watchdog reset of the peripheral clock domain, or a reset controller that sequences the two resets several cycles apart.
- Condition that invalidates the verdict: either of the following.
  - The SoC asserts `i_rst_n_can` without `i_rst_n_bus`, or the reverse.
  - The two assertions are skewed by two or more cycles of the faster clock (20 ns at the reference 10 ns CLK_BUS).
- Owner: SoC integrator. The specification owner must add the assertion-skew bound to REQ-RESET-002, which today bounds only the release skew.
- Optional hardening, not required for the waiver: in `m_canfd_rst`, feed both reset synchronisers with `i_rst_n_can & i_rst_n_bus`, so that any assertion resets both domains asynchronously while each release stays synchronised locally. This enforces REQ-RESET-002 in hardware and removes G-01 for every integration.
- Evidence read: the RTL of `m_vlsit_event_sync`, `m_canfd_sync_hsk`, `m_canfd_cdc` and `m_canfd_rst`; HDS REQ-RESET-002, 7.3, RDC-001 and DEC-059. Missing: a simulation of a single-domain reset (TEST-029 covers release skew only) and an RDC tool run.

### 7.2 G-02 Reset false path object

- Members: D-01, D-02.
- Root cause: SDC line 23 has `set_false_path -from [get_ports {i_rst_n_can i_rst_n_bus}] -to [get_pins -hierarchical {*u_canfd_rst/*/D}]`. The instance is `u_rst` (m_canfd_top.sv:1156), and the D pin of the synchroniser cell is tied high, so the path of interest ends at RN.
- Verdict: fix SDC
- Mechanism of the crossing: async_assert_sync_deassert
- Risk if accepted: the collection is empty, so the exception is dropped or rejected. Recovery and removal of the raw pins into the synchroniser are then timed against an arbitrary clock and show false violations.
- Condition that invalidates the verdict: the reset synchroniser is renamed or moved out of `u_rst`.
- Owner: SDC owner
- SDC command (for `fix SDC`): `set_false_path -from [get_ports {i_rst_n_can i_rst_n_bus}] -to [get_pins -hierarchical {u_rst/u_vlsit_rst_sync_*/*}]`. The RTL is correct without a timing check on this path, because the assertion is asynchronous by design and the release is resynchronised by the two-stage cell. The synchronised outputs `o_rst_n_can` and `o_rst_n_bus` stay timed (recovery and removal) in their own clocks.
- Evidence read: SDC lines 21-23, m_canfd_top.sv:1156 and m_canfd_rst.sv:48. Missing: an STA run.

## 8. SDC gaps

| Gap | What is missing | Where it should be added | Effect on the review |
|---|---|---|---|
| Reset false path | an existing object (`u_rst/u_vlsit_rst_sync_*`) | SDC line 23 | G-02 |
| Recovery and removal of the synchronised resets | nothing to add: `o_rst_n_can` and `o_rst_n_bus` must stay timed in their own clocks; the review only confirms that no exception removes them | none | none |
| Assertion-skew bound | not an SDC item: REQ-RESET-002 gives the release skew only | HDS REQ-RESET-002 and the SoC reset constraints | condition of G-01 |

## 9. Open questions and limits

- Does the target SoC (for example the integrating SoC) ever reset the CAN clock domain and the bus clock domain separately? This blocks the G-01 waiver for that SoC. The default assumed here is that it does not, per REQ-RESET-002.
- Not analysed:
  - a single-domain reset simulation (TEST-029 covers release skew only);
  - the message RAM, which is not reset (HDS 7.3) and is outside the IP;
  - `CELL_TYPE` = 1 and the other parameter sets beyond the two elaborated builds;
  - an RDC tool run (none is available).
- Audit: the deterministic sample (`vlsit_review_gate.py sample`, 10 %) drew F-02 (G-02), judged `tp`. False-positive rate 0/1; the false-negative rate cannot be measured without a tool report.
- Inputs unchanged: the SHA-256 values at the start and the end match (`../cdc_2026-12-08/input_hashes.txt`). The work folder was deleted.
