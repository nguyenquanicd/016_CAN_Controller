# CAN Controller Review — 2026-11-14

This is the single consolidated specification and Register-Transfer-Level (RTL) review for the CAN Controller intellectual-property block. The active findings are RV-001 through RV-011 below. Historical reviews are retained in Appendix A onward for traceability; they are dated evidence, not additional claims about the current source tree.

**Precedence:** the active 2026-11-14 review takes precedence for current integration findings. A historical report's “fixed”, “pending” or “not reviewed” status describes its own review date. Historical test counts and source line numbers were not revalidated during consolidation. Do not reopen a corrected defect solely because its original report appears in an appendix. Conflicting historical opinions require the later disposition or an explicit new check.

**Protocol scope:** Classical Controller Area Network (CAN), Bosch non-ISO CAN with Flexible Data Rate (CAN FD), and International Organization for Standardization (ISO) CAN FD. CAN with Extra Long frames (CAN XL) remains excluded. Historical suggestions to extend XL support are retained as rejected scope proposals, not action items.

## Consolidation inventory

Seven Markdown review files were incorporated and their separate copies removed after writing this file. Source hashes below identify the inputs before consolidation. The pre-fix Hardware Design Specification snapshot and raw lint logs remain separate evidence artifacts; they are not review reports.

| Former review path, relative to research | SHA-256 source-content fingerprint |
|---|---|
| `hds_critical_review_2026-11-08.md` | `b6f2970d5bee88d98e4a5a3267be5820e5317eee4f5e0540ccfb450e550fec05` |
| `hds_rtl_review_vs_iso_2026-11-11.md` | `8546a70f3a34785ee4531a34ac935e827fbb5f6139f2c1ca36de20b118f7c03b` |
| `hds_spec_review_2026-11-11.md` | `473e3311ab10af7907b0a90f84dfaa4fb85a67e497b169865810c8c7e5ab4450` |
| `rtl_review_2026-11-09.md` | `ff5ab73faeb2128bf8a57b8193afa26edbe948c9b0035f3e69dd179a2d69ef3a` |
| `rtl_review_2026-11-09_post_fix_rule_check.md` | `0f566afd0e9c12d182ebbc2547b2e735e674b9120500b76ecd5f4762114512e3` |
| `rtl_review_2026-11-09_pre_fix/rtl_review_2026-11-09.md` | `28f70a3c92ed6130161011dbab23766244dc73727ae5c2950f9ad9b7b7801955` |
| `spec_rtl_review_2026-11-14.md` | `da8fa67c0a66f663b9a80c9d918e46dc33da4fca2c0571e46ae3c02d08bc4678` |

SHA-256 means Secure Hash Algorithm with a 256-bit output. It identifies the original bytes; it is not a claim that every archived technical conclusion is correct.

## Historical interpretation and terminology

The historical H2/R10 timing-ceiling argument was revised by later direct standard review and F6: do not treat a separate nominal/data prescaler as an approved requirement. F1–F13 have later recorded correction/evidence dispositions. The historical H1 throughput and H3 independent-conformance concerns remain leads for requirement/evidence checks; they are not newly reproduced failures. Safety concerns overlap RV-005/RV-007. Historical input counts of 525, 473 or 313 are superseded by the current single undriven status input, RV-006.

Additional terms used in the historical records: CC means Classical CAN; CRC means Cyclic Redundancy Check; SBC means Stuff Bit Count; DLC means Data Length Code; IDE means Identifier Extension; FDF means FD Format; ESI means Error State Indicator; LEC/DLEC mean Last Error Code/Data-phase Last Error Code; TEC/REC mean Transmit Error Counter/Receive Error Counter; SSP means Secondary Sample Point; tq means time quantum and tq.min means minimum time quantum; IPT means Information Processing Time; TSEG means Time Segment; PROP/PHASE/SEG mean Propagation/Phase/Segment; BRP means Bit Rate Prescaler. STUF, EML and RST denote Stuffing, Error Management Logic and Reset modules.

SoC means System on Chip; MCU means Microcontroller Unit; CPU means Central Processing Unit; ECU means Electronic Control Unit; SRAM means Static Random-Access Memory; DFF means D-type Flip-Flop; FF means Flip-Flop. AUTOSAR means AUTomotive Open System ARchitecture; SRS/SWS mean Software Requirements Specification/Software Specification; ASIL means Automotive Safety Integrity Level; FMEDA means Failure Modes, Effects and Diagnostic Analysis; DFA means Dependent Failure Analysis; FTTI means Fault-Tolerant Time Interval; SDC means Synopsys Design Constraints; PVT means Process, Voltage and Temperature. CTU denotes Czech Technical University, the institution associated with the referenced open CAN core. Product names such as M_CAN, GRCANFD, FlexCAN and RS-CANFD are preserved as vendor designations.

TEST, COV, WF, REF, ASM, TBD and SM are identifier prefixes for Test, Coverage, Waveform, Reference, Assumption, To Be Determined and Safety Mechanism. ID means Identifier. PASS/FAIL/WARN describe recorded check results. JSON means JavaScript Object Notation; SVG means Scalable Vector Graphics; HTML means HyperText Markup Language; PDF means Portable Document Format; MHz means megahertz, ns means nanosecond and us means microsecond. Historical checker identifiers such as CMT-01 and PAR-03 are rule codes, not protocol terminology: their finding text explains the check.

---

## Active specification and RTL review

Report date: **2026-11-14**. Status: **open findings; integrated behavior is not ready for design freeze**.

This revision replaces the earlier bilingual report with an English-only report, rechecks its seven findings and adds four findings from deeper integration review. No design source, specification or register workbook was changed.

## 1. Scope, terminology and confidence

The design under review is the Controller Area Network (CAN) controller described in `../VLSIT_CAN_FD_CONTROLLER_HDS.md`. Its supported protocol scope is Classical CAN, Bosch non-ISO CAN with Flexible Data Rate (CAN FD), and International Organization for Standardization (ISO) CAN FD. CAN with Extra Long frames (CAN XL) is excluded. Time-Triggered CAN (TTCAN) findings concern the project's optional scheduling profile; they do not imply certification against a time-triggered protocol standard.

The review follows connections through the structural top and relevant leaf modules. It is a focused integration review, not an exhaustive audit of every line, every parameter combination, or the complete protocol standard. Earlier protocol fixes and existing simulation results do not establish correctness of the integration paths reviewed here.

### Terminology used in prose and source identifiers

| Term | Expansion and meaning |
|---|---|
| RTL | Register-Transfer Level: the hardware source describing state updates and combinational logic. |
| HDS | Hardware Design Specification: the project's main design document. |
| IP | Intellectual Property: the reusable controller hardware block. |
| FD / XL | Flexible Data Rate / Extra Long: different CAN protocol families; XL is excluded. |
| ISO / non-ISO | International Organization for Standardization / the older Bosch FD format that predates the ISO format. |
| TT / TTCAN | Time Triggered / Time-Triggered Controller Area Network: schedule-based operation. |
| CDC | Clock-Domain Crossing: transfer between independently clocked logic domains. |
| CSR | Control and Status Register: a software-visible control, status or command register. |
| APB | Advanced Peripheral Bus: the register-access interface used by the controller. |
| BUS / CAN domain | Logic clocked by `i_clk_bus` / logic clocked by `i_clk_can`. BUS is a domain label, not an acronym. |
| Tx / Rx | Transmit / Receive. Source identifiers also use `tx` and `rx`. |
| TXH / RXH | Transmit Handler / Receive Handler: message-processing modules. |
| BSP | Bit Stream Processor: the frame-processing module `m_canfd_bsp`. |
| BTL | Bit Timing Logic: the module generating bit timing and sampling controls. |
| SOF / EOF | Start Of Frame / End Of Frame. |
| ACK | Acknowledge: a protocol acknowledgement or a hardware transaction acknowledgement, as specified by context. |
| INIT / CCE | Initialization mode / Configuration Change Enable: controls used to stop the protocol engine and permit protected configuration changes. |
| IRQ | Interrupt Request: notification to software; `irq` appears in register and signal names. |
| RAW / EN / STS / INJ | Raw interrupt state / Enable / Status / Injection, as used in source names. |
| FIFO | First In, First Out: an ordered queue. |
| RAM / MRAM | Random-Access Memory / Message RAM, the external storage for messages and filters. |
| DMA | Direct Memory Access: hardware-assisted movement of data. |
| ECC | Error-Correcting Code: memory-error detection and correction information. |
| TDC | Transmitter Delay Compensation: correction for the delayed receive echo of a transmitted FD bit. |
| PN | Partial Networking: selective wake-up through configured frame filters. |
| WDT | Watchdog Timer: a counter that detects a request taking too long. |
| W1C | Write One to Clear: software clears selected status bits by writing ones. |
| FSM | Finite-State Machine: state-based control logic. |
| PPA | Power, Performance and Area. |
| REQ / DEC / SVA / RV | Requirement / Design Decision / SystemVerilog Assertion / Review finding identifier prefixes. |
| CFG / SAF / FLT / COR / UNC | Configuration / Safety / Fault / Correctable / Uncorrectable, used in source identifiers. |
| P1 / P2 | Review priorities: P1 must be resolved before integrated design freeze; P2 must be resolved or explicitly restricted before integration acceptance. |

Literal signal, register and parameter names are preserved to make the evidence searchable. A source label such as `master_st` means master state; `ram_flt` means message-memory fault; `tx_pause` means transmit pause. These names are references to the implementation, not additional unexplained protocol terminology.

### Evidence categories

- **Confirmed structural defect:** the source connection or parameter use is directly visible. The stated failure follows from that structure under the described conditions.
- **Confirmed specification mismatch:** the implemented path contradicts a stated requirement. The exact external timing still needs a directed simulation where indicated.
- **Implementation-completeness concern:** the source exposes a gap, but a broader mechanism-by-mechanism audit is needed before declaring the full feature unsupported.

All eleven findings below remain open. Proposed corrections and checks are recommendations, not changes already implemented or verification results already measured.

## 2. Findings summary

| Identifier | Priority | Finding | Evidence category |
|---|---|---|---|
| RV-001 | P1 | Scheduler permission does not gate ordinary transmission | Structural defect |
| RV-002 | P1 | External wake request depends on the BUS clock | Specification mismatch |
| RV-003 | P1 | Sleep does not stop the frame engine or enforce recessive outputs | Specification mismatch |
| RV-004 | P1 | Power decisions omit portions of pending transmit work | Structural defect |
| RV-005 | P1 | Safety-stop timing conflicts with the integrated reaction path | Specification mismatch |
| RV-006 | P2 | Time-master status has no driver | Structural defect |
| RV-007 | P2 | Advertised safety options lack complete detector traceability | Implementation-completeness concern |
| RV-008 | P1 | Handler address-rejection events do not reach the required memory-fault interrupt | Structural defect; added in deeper review |
| RV-009 | P2 | Disabling interrupt injection does not disable its behavior | Structural defect; added in deeper review |
| RV-010 | P1 | CAN-domain transmit permission directly controls BUS-domain state | Clock-domain crossing defect; added in deeper review |
| RV-011 | P1 | BUS clock-stop acknowledgement does not establish BUS-domain idle | Specification mismatch; added in deeper review |

### RV-001 — Scheduler permission does not gate ordinary transmission

**Evidence.** [Top line 1944](../rtl/m_canfd_top.sv#L1944) leaves `u_tt.o_tx_permit_can` unconnected. Both [BSP input at top line 1332](../rtl/m_canfd_top.sv#L1332) and [TXH input at top line 1620](../rtl/m_canfd_top.sv#L1620) take `w_tx_permit`, produced by the power module. The scheduler calculates window permission in `m_canfd_tt.sv:439–444`; the frame engine starts an ordinary frame using `i_tx_permit` in `m_canfd_bsp.sv:545–549`.

**Reason and failure scenario.** The scheduler computes the missing conditions: an open transmit window, a synchronized schedule, no active gap and no fatal schedule failure. Its output has no consumer. In an active time-triggered mode, an ordinary software request can therefore reach the frame engine while only power permission is true. Sequence-tag checks protect tagged opportunities, but do not substitute for the unused ordinary-transmission gate on all requests.

**Impact.** A new ordinary frame can start outside its permitted schedule window, conflicting with REQ-TT-006. This finding does not mean every tagged-trigger path is broken.

**Correction.** Apply scheduler permission at the ordinary-frame start boundary. Keep reference-frame admission separate: a reference frame can be required to establish a schedule, so blindly applying the ordinary-window gate to every frame can prevent schedule startup. Preserve completion of an already active frame.

**Closure evidence.** Show that an ordinary request waits outside its window, a reference message remains eligible at its trigger, and an in-window frame finishes after window expiry without an unauthorized retry.

### RV-002 — External wake request depends on the BUS clock

**Evidence.** [Top line 1199](../rtl/m_canfd_top.sv#L1199) connects `u_cdc.o_wake_bus` to external `o_wake_req`. In [CDC lines 873–880](../rtl/m_canfd_cdc.sv#L873), that signal is produced by a level synchronizer clocked by `i_clk_bus`. The retained source level is `w_wake_req`, produced by the CAN-domain power module at top line 2010.

**Reason and failure scenario.** If the BUS clock is stopped before a new wake event, the destination synchronizer cannot update. The retained source level can assert correctly while the external output remains low.

**Impact.** A system that relies on this output to restart its BUS clock can remain asleep indefinitely. REQ-PWR-002 explicitly requires the wake output to remain usable without a running BUS clock.

**Correction.** Drive the external wake output from the retained CAN-domain level and keep a separately synchronized BUS copy for register and interrupt logic. Document the destination reset controller's synchronization responsibility.

**Closure evidence.** Stop the BUS clock, generate each supported wake source, observe the external request assert and remain high, then restart the clock and acknowledge through software.

### RV-003 — Sleep does not stop the frame engine or enforce recessive outputs

**Evidence.** [Power lines 144–148](../rtl/m_canfd_pwr.sv#L144) enter sleep after frame completion and bus idle. The module's initialization request at lines 130–131 is qualified only by clock-stop request. Power lines 119–120 continue to route the frame engine's output bit. In [BSP lines 672–683](../rtl/m_canfd_bsp.sv#L672), a receiving node can drive a dominant acknowledgement; initialization mode suppresses it, but ordinary transmit permission is not part of that suppression.

**Reason and failure scenario.** Lowering permission to start a transmitted frame does not disable reception, acknowledgement or error signaling. A normal sleep request can reach the sleep state without setting initialization mode. A subsequent valid received frame can therefore cause the frame engine to drive an acknowledgement. A transceiver disabled outside the block may hide the bus effect, but the specified controller output contract is still not enforced.

**Impact.** The implemented sleep-entry sequence differs from REQ-PWR-004, and recessive output behavior required by REQ-PWR-007 is not guaranteed. The exact pin sequence needs directed simulation.

**Correction.** Define and implement initialization request/acknowledgement during sleep entry, or an equivalent explicit stopped-engine contract. Enforce recessive outputs throughout sleep and restart while preserving any reception needed by the partial-networking wake filter.

**Closure evidence.** Exercise incoming frames and errors during sleep entry, sleep and restart. Check both CAN output pins, not only the transceiver-enable pin.

### RV-004 — Power decisions omit portions of pending transmit work

**Evidence.** [Top line 1991](../rtl/m_canfd_top.sv#L1991) drives `u_pwr.i_tx_pending` only from `w_tx_frame_valid_can`. Power uses this input for sleep refusal and clock-stop entry at `m_canfd_pwr.sv:130,139,187`.

**Reason and failure scenario.** Frame-valid at the CAN destination describes one transfer stage. It is low while a request remains in software-visible pending state or the transmit handler is fetching memory. It also ceases to describe a frame after the frame engine accepts that frame into its own storage. A sleep request arriving in one of these intervals can be accepted despite pending work.

**Impact.** Accepted work can be stranded by sleep or premature clock-stop sequencing. This conflicts with the pending-transmission conditions in REQ-PWR-001 and REQ-PWR-004.

**Correction.** Define a coherent pending/drained contract covering software requests, handler work, transfers in flight, frame-engine occupancy and final results awaiting consumption. Cross the required state with a protocol that closes the race between accepting work and deciding to sleep.

**Closure evidence.** Request sleep and clock stop during memory fetch, frame transfer, pre-start frame storage, active transmission and result return. Do not treat one idle sample as proof that the entire pipeline is drained.

### RV-005 — Safety-stop timing conflicts with the integrated reaction path

**Evidence.** [Top line 2071](../rtl/m_canfd_top.sv#L2071) leaves `u_safe.o_init_set_can` unconnected. The integrated reaction uses the BUS-domain initialization hardware load and its return crossing to CAN. REQ-SAFE-006 and SVA-030 still require recessive outputs within one CAN edge after the event reaches the CAN domain. DEC-110 records that this timing statement needs revision.

**Reason and failure scenario.** A CAN fault must cross to BUS, update a register, and cross back before the frame engine sees initialization. These transfers require several edges, and cannot finish while the BUS clock is stopped. An unused local reaction output cannot meet the stated bound.

**Impact.** The implementation cannot support the current one-edge stop guarantee. This is a requirement/implementation mismatch, independently of any system-level safety certification claim.

**Correction.** Either implement a retained local stop reaction with an explicit release policy, or revise the requirement, assertion and software expectations to include the actual crossing latency and clock-availability assumptions. Specify whether stopping may truncate an active frame and how recovery is controlled.

**Closure evidence.** Measure fault-to-output latency for faults originating in each domain, including an active transmission and a stopped BUS clock. Check that clearing a report flag does not accidentally release a retained stop.

### RV-006 — Time-master status has no driver

**Evidence.** [Top line 2633](../rtl/m_canfd_top.sv#L2633) connects `i_cfd_tt_sts_master_st` to `w_open_0455`, declared at line 1025 without a driver. Verilator reports this exact net as undriven.

**Reason and failure scenario.** The register block expects an externally supplied two-bit status value, but the top provides no source. Reading it in a four-state simulator can return unknown values. A two-state simulator can hide the problem by substituting a deterministic value.

**Impact.** Software cannot reliably observe time-master state; integration is incomplete.

**Correction.** Define the status encoding and export it from the scheduling module through the status crossing. If this status is deliberately unsupported, formally reserve the field in the specification and register workbook before assigning a constant.

**Closure evidence.** Show the field in all defined master states and remove the undriven warning without merely suppressing it.

### RV-007 — Advertised safety options lack complete detector traceability

**Evidence.** [Top line 2058](../rtl/m_canfd_top.sv#L2058) supplies constants for multiple BUS fault positions; line 2059 supplies a sparse CAN fault vector. The safety module implements build masks, runtime qualification, injection and reactions. These functions do not themselves implement the fault detectors represented by every mask bit.

**Reason and failure scenario.** A parameter can expose a built feature and enable its reaction while its real detection source remains absent. Injecting the corresponding status validates downstream reporting, but does not demonstrate detection of the actual hardware fault.

**Impact.** Some optional configurations may advertise protection that is not implemented. This review confirms the need for a detector audit; it does not conclude that every constant fault input is erroneous or that every optional detector is absent.

**Correction.** Create a matrix for each safety mechanism: build condition, detector location, fault definition, clock domain, crossing, sticky register, interrupt and reaction. Implement missing detectors or mark the associated options unsupported and update feature readback and documentation.

**Closure evidence.** Demonstrate detection by perturbing the protected state or interface, separately from software injection. Record any mechanism that remains diagnostic-reporting infrastructure only.

### RV-008 — Handler address-rejection events do not reach the memory-fault interrupt

**Evidence.** [Receive-handler line 809](../rtl/m_canfd_rxh.sv#L809) raises `reg_rx_ram_flt_event` when its complete element span is outside memory. [Transmit-handler lines 972–980](../rtl/m_canfd_txh.sv#L972) reject an invalid span before requesting memory and raise `reg_evt_ram_flt`. These outputs reach the fault-address recorder at top lines 2910 and 2912. However, [top line 1836](../rtl/m_canfd_top.sv#L1836) supplies only `w_ram_flt_event` from the shared memory interface to interrupt bit 21. The crossed main-event vector at top line 1186 does not add the missing handler events.

**Reason and failure scenario.** Correct early rejection intentionally prevents an external memory request. Consequently, the shared memory interface never observes the rejected address and cannot generate its own memory-fault event. Updating the last-fault address does not set the required raw interrupt. A transmit cancellation event, when enabled, is not a substitute for the memory-fault cause.

**Impact.** An out-of-range receive or transmit element can be rejected without setting `cfd_irq_raw.ram_flt`, contrary to REQ-MSG-001 and DEC-063. Dedicated receive-buffer failures can therefore lose the required diagnostic notification.

**Correction.** Merge BUS-domain receive-handler and transmit-handler rejection events into the memory-fault cause, together with the shared-interface fault event. Review the time-triggered cache-failure path separately to avoid double counting or misclassifying corrected memory data.

**Closure evidence.** Force each handler's span precheck to fail. Require no external memory request, no partial write or unintended index advance, a captured fault address, and a raw memory-fault bit that sets even when the interrupt enable is zero.

### RV-009 — Disabling interrupt injection does not disable its behavior

**Evidence.** In `m_canfd_top.sv`, `PARA_CANFD_IRQ_INJ_EN` is declared at line 94 and used for feature readback at line 2141. Injection registers are still connected directly to `u_irq` at lines 1810, 1812 and 1816. The interrupt module has no injection-build parameter and detects injection edges unconditionally in `m_canfd_irq.sv:86–90,106–109`.

**Reason and failure scenario.** Setting the top parameter to zero changes the feature register, but does not remove or gate the register-to-event path. Software can write an injection bit and still create a raw event in a build that reports injection disabled.

**Impact.** Behavior contradicts REQ-IF-004 and the parameter description, including the documented minimum configuration. This is a configuration-contract defect, not a claim of an external security vulnerability.

**Correction.** Gate every injection bank by the build option and define access behavior for disabled injection registers. Keep feature readback, register documentation and generated register behavior consistent.

**Closure evidence.** For parameter values zero and one, exercise main, time-triggered and delay-compensation injection banks. Disabled injection must not create a raw event; hardware events must continue to work.

### RV-010 — CAN-domain permission directly controls BUS-domain state

**Evidence.** [Power lines 125–126](../rtl/m_canfd_pwr.sv#L125) generate `o_tx_permit` from the CAN-clocked power state and CAN initialization level. [Top line 1620](../rtl/m_canfd_top.sv#L1620) connects it directly to `u_txh.i_tx_permit`. The transmit handler evaluates this input in its BUS-domain transmit and trigger gates at `m_canfd_txh.sv:743–754`.

**Reason and failure scenario.** The clocks are separate domains. A permission transition near a BUS edge reaches decision logic without a synchronizer or handshake. Timing uncertainty can affect candidate admission and trigger expiry, and ordinary functional simulation cannot demonstrate freedom from metastability.

**Impact.** The path violates the intended clock-domain crossing discipline and can cause inconsistent transmit-handler decisions. Fixing the disconnected scheduler gate in RV-001 must not introduce another direct CAN-to-BUS control connection.

**Correction.** Define a BUS-side admission permission and transfer it with an appropriate synchronization or stop/drain handshake. Retain the authoritative start-of-frame gate in the CAN domain so synchronization delay cannot permit an out-of-window frame.

**Closure evidence.** Show a complete crossing path in structural analysis, specify assertion/deassertion latency, and exercise asynchronous permission changes with pending ordinary and tagged transmissions. Simulation supplements, but does not replace, structural crossing analysis.

### RV-011 — BUS clock-stop acknowledgement does not establish BUS idle

**Evidence.** [Power lines 259–266](../rtl/m_canfd_pwr.sv#L259) generate `o_clk_stop_ack` using only CAN-domain request, initialization, bus-idle and frame-active inputs. [Top lines 1242–1243](../rtl/m_canfd_top.sv#L1242) synchronize that level into the external BUS acknowledgement. No receive-handler, shared-memory, register-transfer or result-drain status qualifies this acknowledgement. The receive-handler idle output is unconnected at top line 1505.

**Reason and failure scenario.** A frame can have completed on the wire while the BUS domain is still storing it in external memory. The power module can see CAN idle and initialization asserted, then acknowledge clock stop while that store remains active. Synchronizing the acknowledgement changes its domain; it does not prove BUS-domain quiescence.

**Impact.** Stopping the BUS clock on this acknowledgement can pause an outstanding memory operation or strand accepted internal work. REQ-PWR-008 explicitly defines this output in terms of BUS-domain idle. This is distinct from RV-004, which concerns the transmit-pending information used before stop entry.

**Correction.** Define precisely which BUS operations must drain and generate the external BUS acknowledgement only when that condition and the synchronized CAN stop condition both hold. Specify whether new register accesses are prohibited or must be refused during stop entry. Preserve a separate CAN-clock acknowledgement.

**Closure evidence.** Request stop while receive storage is waiting for memory acknowledgement, while a transmit result is pending, and during a register access. Require the BUS acknowledgement to stay low until the documented drain conditions hold.

## 3. Specification corrections and closure order

1. Resolve the transmit admission boundaries together: RV-001, RV-004 and RV-010. Specify ordinary-frame admission, reference-frame admission, pending work and the final CAN-domain start gate.
2. Resolve the power/reset-controller contract together: RV-002, RV-003 and RV-011. Distinguish external wake level, BUS interrupt notification, sleep entry, CAN stop and BUS stop.
3. Reconcile REQ-SAFE-006, SVA-030 and the safety reaction implementation under RV-005. Do not retain a one-edge guarantee with an unbounded stopped-clock dependency.
4. Restore complete diagnostic routing under RV-008 and enforce optional injection behavior under RV-009.
5. Close the undriven status under RV-006 and complete the feature-to-detector audit under RV-007.

For each correction, update the relevant requirement, port contract, register description and verification case together. Preserve Classical CAN, Bosch non-ISO FD and ISO FD behavior. Do not add CAN XL support as part of closing these findings.

The `tx_pause` register field is an additional follow-up item: its top-level net is used in reconstruction of the protected control word but no functional consumer was found in this focused review. Its intended behavior should be established from the register workbook before classifying it as a further confirmed defect. No transmit-pause timing rule is invented here.

## 4. Validation performed and limitations

The default top was linted again during this deeper review:

```powershell
# Working directory: common_rtl/016_CAN_Controller/rtl
& C:/Tools/oss-cad-suite/bin/verilator_bin.exe --lint-only -Wall --Wno-fatal --top-module m_canfd_top -f filelist.f
```

| Diagnostic | Count | Meaning |
|---|---:|---|
| Errors | 0 | No lint error was emitted for the default elaboration. |
| PINCONNECTEMPTY | 41 | A named instance port has an empty connection; unused outputs can be intentional. |
| BLKSEQ | 12 | Blocking assignments appear in sequential processes; each requires contextual review. |
| UNUSEDSIGNAL | 14 | A signal, or part of a signal, has no effective consumer. |
| UNDRIVEN | 1 | `w_open_0455` has no source; see RV-006. |
| UNUSEDPARAM | 6 | A parameter is unused in the elaborated configuration. |
| Total warnings | **74** | Warning counts alone do not establish functional severity. |

The process exited with code zero. `--Wno-fatal` makes warnings nonfatal; this is not a warning-free result. This review did not rerun simulation, synthesis or parameter-matrix elaboration. The reproduction scenarios above are proposed closure checks, not executed test results. Existing unit and frame regressions were not used as proof of the disputed whole-top paths.

The deeper inspection included message-memory arbitration, request/acknowledgement logic, selected data-transfer handshakes, direct-memory-access re-arm logic, receive-buffer event crossing and interrupt assembly. Reading these areas without raising a finding is not a pass or exhaustive proof. In particular, repeated-event coalescing, late memory responses after timeout, independently asserted reset behavior, simultaneous software/hardware register updates and all optional configurations still need dedicated verification against their contracts.

No protocol-conformance, safety-certification, power/performance/area or tapeout-readiness conclusion is made by this report.


## Appendix A — Initial specification critique, 2026-11-08

**Historical record.** Original source: `hds_critical_review_2026-11-08.md`. Conclusions and test results below describe that date only; they were not rerun during consolidation. Later dispositions take precedence.

### Critical review of the CAN FD Controller HDS (v0.4) against Classic CAN and commercial IP

Date: 2026-11-08. Reviewed file: `VLSIT_CAN_FD_CONTROLLER_HDS.md` (v0.4, 87 decisions, 130 requirements, 69 tests, 29 assertions).
This is a review only: **the HDS, CSR and RTL were not changed.**

#### 1. What this review rests on, and what it does not

| Source | Status |
|---|---|
| The HDS itself and `research/iso_11898_1_2024_technical_extract.md` | Read in this run. The standard text is not available to this review; only the project extract is. |
| `research/commercial_canfd_ip_features.md` (Bosch M_CAN manual 3.3.1, white paper, Gaisler GRCANFD, CTU datasheet) | Read earlier from the full documents. Strongest evidence for commercial IP. |
| Web search summaries of 2026-11-08 (STM32H7 FDCAN, NXP FlexCAN, Renesas RS-CANFD, a CAN XL IP press release) | **Secondary and partial**; marked "web" below. No reference manual was opened. |
| Statements marked "general knowledge" | From the reviewer's memory; not verified in this run. Check before relying on them. |
| Numbers derived from HDS rules (section 3) | Computed here from the HDS text; the arithmetic is shown. |

Not done: no RTL was simulated, no timing or area was measured, no commercial datasheet beyond the files above was read in full.

#### 2. Comparison table

| Attribute | Classic CAN controller (general knowledge: for example STM32 bxCAN, MCP2515 class) | Commercial CAN FD IP (source) | This HDS |
|---|---|---|---|
| Protocol | CAN 2.0A/B, up to 1 Mbit/s, 8 bytes, CRC15 | ISO 11898-1:2015 FD up to 64 bytes (M_CAN, GRCANFD); NXP FlexCAN lists ISO 11898-1, FD and 2.0B (web) | CC + ISO FD 11898-1:2024, optional non-ISO FD; **no CAN XL** |
| Message storage | Few mailboxes (about 3 Tx, 2 Rx FIFOs of 3) in the IP | M_CAN: message RAM **outside** the core (128 + 64 filters, 2 Rx FIFOs of 64, 64 Rx buffers, 32 Tx buffers); the same sizes on STM32H7 with a 10 KB shared RAM (web); GRCANFD: circular buffers in external memory with DMA | External RAM, same M_CAN-class sizes, DMA request/ack; software reads the RAM directly (DEC-073) |
| Filtering | Mask/list banks | Range, dual, mask; high-priority flag (M_CAN) | Same four types, list walked sequentially after the frame ends (DEC-026) |
| Tx scheduling | Mailbox priority | By identifier, cancel, event FIFO with timestamp (M_CAN); Renesas adds TX queue and **gateway** mode (web) | By identifier or FIFO, cancel, event FIFO; **no forwarding path** |
| FD bit timing | n/a | Separate nominal and data prescaler; data prescaler 1 or 2 with TDC (M_CAN, from C1); TDC always measures | **One common prescaler** m = 1..32; TDC only with m = 1 or 2; total bit time capped at 80 tq nominal / 25 tq data (REQ-BTL-001/002/005) |
| Timestamp | Optional | 16-bit counter, external TSU (M_CAN); 64-bit in CTU | 16/32-bit, external vector, SOF sample point (DEC-068) |
| Power / wake | Sleep, wake on bus | M_CAN clock stop; NXP **pretended networking** (web) | Clock stop, two acknowledges, bit-serial wake-up filter (Classic frames only) |
| Time-triggered | Rare | Bosch TTCAN module (ISO 11898-4) | "TTCAN-like", secondary sources, **no ISO 11898-4 claim** |
| Safety | None | M_CAN: RAM error input + watchdog; a third-party CAN XL IP is announced as ISO 26262 ASIL-B certified (web press release, unverified) | 14 selectable mechanisms, ASIL-D target, **no ASIL claim**, FMEDA inputs assumed |
| Conformance evidence | Vendor test | Vendors state ISO 16845-1 and interoperability tests (general knowledge, unverified here) | **No mention of ISO 16845-1** (0 hits); own reference models |

#### 3. Findings, ranked

##### High

**H1. An acceptance test contradicts its own requirement (loss of received frames).**
`TEST-031` expects "No lost message" at the highest rates with the slowest message RAM, while `REQ-PERF-001` states "no loss-free sustained-throughput guarantee" and PERF-001/002 are "Not a current guarantee" (TBD-007, DEC-065). Section 1.2 promises "frames back to back at 100 % bus load" and the AUTOSAR needs recorded in the research (A-012, no loss at 100 % bus load) are not in the HDS (0 hits of SRS_Can_01125).
Sizing the missing guarantee is a one-line formula: the BUS side needs `f_BUS >= N_clk / T_frame_min`, with `N_clk = n_filter x (2 + W) + n_words x (2 + W)` from REQ-MSG-014. Illustration, not a result: a minimum Classic frame with 0 data bytes is 47 bit times (44 + 3 intermission), 47 us at 1 Mbit/s; a minimum FD frame at 1 Mbit/s with a 5 Mbit/s data phase is of the order of 35 us. With 128 standard filters, W = 3 and about 20 element words, N_clk is about 700 clocks, which is 14 us at 50 MHz and 35 us at 20 MHz: **at a 20 MHz BUS clock the budget is already equal to the shortest frame.**
*Action:* either state a minimum `f_BUS / f_CAN` and RAM service bound as a requirement (and make TEST-031 test exactly that), or change TEST-031 to expect `ovr` above the bound. A spec that tests what it does not promise cannot close.

**H2. Bit-timing ceilings make some mainstream FD configurations impossible.**
The HDS enforces total bit time 8..80 tq (nominal) and 5..25 tq (data), one prescaler for both phases, and TDC only with m = 1 or 2 (REQ-BTL-001, 002, 005). Derived consequences (arithmetic: `f_nominal_min = f_CAN / (m x 80)`, with TDC m <= 2):

| CAN clock | m | tq | Slowest nominal rate while TDC is usable | 250 kbit/s nominal + 5 Mbit/s data |
|---|---|---|---|---|
| 40 MHz | 1 | 25 ns | 500 kbit/s | Not possible (needs 160 tq) |
| 40 MHz | 2 | 50 ns | 250 kbit/s | Not possible for 5 Mbit/s (data bit 4 tq, below the 5 tq minimum) |
| 80 MHz | 1 | 12.5 ns | 1 Mbit/s | Not possible |
| 80 MHz | 2 | 25 ns | 500 kbit/s; 5 Mbit/s data is 8 tq | Not possible |

The HDS's own worked example (80 MHz, nominal 500 kbit/s at m = 4, data 5 Mbit/s at m = 1) is **rejected by REQ-BTL-002** because the prescalers differ. That is, the example in 10.6.1 cannot be configured. A data bit of 8 tq also limits the sample point to steps of 12.5 %. M_CAN, per the research file, keeps the data prescaler separate (0..31, 0 or 1 with TDC) so nominal 250 kbit/s with a 5 Mbit/s data phase is possible there (nominal prescaler width: general knowledge, 9 bits).
Further inconsistency: `nprop` has 9 bits for 384 tq, but a nominal total of 80 tq with PHASE_SEG1 >= 1 and PHASE_SEG2 >= 2 makes every `nprop` above 76 illegal, and the 8-bit `dprop` (documented range 0..128) is usable only up to 21 (total 25); the rest of those CSR ranges is dead.
*Open:* the extract does not contain the 8..80 and 5..25 totals; only PROP/PHASE ranges. Confirm in the standard whether these are **minimum** ranges a node must support. If they are floors, the HDS has turned a floor into a ceiling, which no commercial IP in the comparison does.
*Action:* confirm the source; separate the nominal prescaler (cost: one 9-bit field and one counter) or lift the total-bit-time ceiling; correct the 10.6.1 worked example whichever way it is decided.

**H3. No conformance test plan; the reference models share the author.**
The verification plan (section 15) relies on reference models written for this project and on directed tests of the author's reading. ISO 16845-1 (the CAN FD conformance test plan) is not mentioned (0 hits), no interoperability test with a third-party node or a known-good core is planned, TBD-030 (oscillator tolerance) and TBD-031 (edge filter model known to be wrong) are deferred (DEC-067), and the README states that no conformance claim is made. For a controller that targets automotive SoCs, the shipped evidence of the commercial cores is conformance, not a unit test count (general knowledge). A model and an RTL written from the same text fail together.
*Action:* add ISO 16845-1 as a stated verification target, with a decision on the source of the tests (licence, or a reusable open suite; whether the CTU project's tests are reusable was **not** checked), and a cross-check against an independent core (the CTU core is already in the research) at frame level.

**H4. Safety claims and structure.**
(a) The stop reaction is INIT in the CAN domain (REQ-SAFE-006); I found no independent output gate after the core in sections 6 and 18, so a stuck protocol core defeats its own stop. A one-gate Tx kill path in the top, driven by the safe-state flag, is cheap and is the first thing a safety assessor asks for (SG-03). *Confirm by reading section 18.3.2; the search found none.*
(b) 14 build parameters give 2^14 combinations; the plan builds CFG-SAFE, CFG-SAFE-L1 and CFG-SAFE-DUP only. The interactions (for example `AUTO_MASK` with a mechanism that flags a start-up condition, ASM-023) are not enumerated.
(c) The FMEDA worksheet gives a 99.4 % single-point metric at level 2. It rests on assumed coverage of SM-16 (80 %) and was tuned in the same session to close a gap (without SM-16 the same formula gives 98.5 %). It is labeled assumed everywhere, but a number of this kind is quoted out of context; consider removing the headline figure from 18.5.1 until real inputs exist.
(d) Section 18 now says "no ASIL target, compliance or certification claim" and "No quantitative safety coverage is claimed" (DEC-066), yet 18.5.1 still tabulates single-point and latent metrics (99.4 % at level 2) and the three "lessons" that depend on them. The disclaimer and the table contradict each other for any reader who sees only one. A commercial IP names the level it is certified or assessed to (the press release found names ASIL-B, unverified).

##### Medium

**M1. CAN XL excluded in a 2026 design.** ISO 11898-1:2024 now defines an implementation option with CC, FD and XL together (web, abstract only); an XL controller IP was announced in 2024 (web, press release). The HDS excludes XL (DEC recorded in 1.1) which is a legitimate scope decision, but it is not argued against the 5–10 year life of an automotive SoC. At minimum record which interfaces would change for XL (frame record, element size beyond 64 bytes (XL payload up to 2048 bytes: general knowledge), RAM layout, bit timing) so the 4×32-bit frame bundle of DEC-086 and the RAM element format do not need a second incompatible redesign.

**M2. TDC history is brute force (DEC-084).** A 287-entry shift history of `{qualified tx_point, tx_bit}` at minimum-tq resolution is about 574 flops. The ISO/Bosch rule limits delay plus offset to six data bits, so at most six bits are in flight; a small queue of transmitted bit values with a per-bit timer needs a few tens of flops (design hypothesis, **not** verified or modeled). Both are valid; the cost difference is the reason to decide it explicitly while PPA is undefined (PPA-001..003 "Not specified").

**M3. No forwarding path for gateway SoCs.** Renesas RS-CANFD routes frames from the receive rules to a transmit queue of another channel without the CPU (web); the HDS offers DMA only. Fine for a drone; for an automotive gateway SoC it is a stated non-goal worth writing down.

**M4. The redundant bus pair (FEAT-014) does not match the drone evidence.** The research says a Pixhawk-class board wires **two CAN controllers**; a controller with a selectable pair gives one active bus at a time and no simultaneous reception (HDS 1.4 states this). The Gaisler pair is a space-avionics feature. Value for the stated drone use is low compared with instantiating two controllers; the cost is verification of REQ-IF-006/007.

**M5. TTCAN-like profile.** About a dozen requirements, a trigger cache, 16 interrupts and an estimated 1.8 thousand flops (FMEDA input, assumed) for a profile that the HDS itself says is not ISO 11898-4 conformant, built from secondary sources (TBD-015, 016). Use in 2026 automotive CAN is low (general knowledge). It is off by default, but it is also a large share of the section 10 text and of the review burden. Consider marking it experimental or deferring it from the first RTL release.

##### Low (spec hygiene)

- `FEAT-016` in the application table (1.4) still cites `REQ-SAFE-001 to REQ-SAFE-005`; the feature table cites 001..012.
- Section 20 lists resolved items (TBD-001..003, 005, 008..013 and others) under type "Decision"; the open ones (TBD-006, 029, 030, 031) are only identifiable by reading each row.
- Section 18.3.2 has a damaged sentence ("...not after the fault, the integrator, sets the flag and `o_saf_err`"): a clause was lost in an edit; the bound of the stop reaction (the one-clock claim of REQ-SAFE-006) is therefore not readable.
- Traceability: all 130 requirements have a row in section 19. By a mechanical check (ranges expanded), `REQ-MSG-020` and `REQ-TT-017` are named by no test or assertion row; `REQ-BTL-011` is covered only by "system validation". The check may miss other citation forms; it is a lead, not a verdict.
- `bo_cnt` resets to 129 while ISO needs 128 (DEC-074 explains the clamp); acceptable, but the reason for 129 rather than 128 should be one sentence in the register description.
- The document is 518 KB with 87 decisions; the decision log and the normative text are interleaved. A reader cannot tell which of the 87 still bind.

#### 4. What the HDS does well (so the review is not one-sided)

- ISO 11898-1:2024 is the stated normative target, and the CRC init, stuff count, fixed stuff, CRC-error timing split (CC at EOF, FD after three bits) and reactive-overload rules are taken from it, which are the points most open-source cores get wrong.
- Feature parity with M_CAN-class IP on storage, filters, Tx scheduling, event FIFO, timestamp and DMA, with Tx-event DMA and a flush timeout (the research file does not show these in M_CAN or GRCANFD; not checked against their full manuals).
- Honest limits: no conformance, PPA or ASIL claim; deferrals recorded as DEC-067 and DEC-070; the formula check is labeled as assumed.
- Explicit CDC and reset-skew treatment (CDC-001..012, DEC-059) and reuse of the shared VLSIT CDC cells.

#### 5. Suggested order of work

1. H1: decide the minimum clock ratio and RAM service bound, or change TEST-031. (small, blocks the Rx handler design)
2. H2: confirm the 8..80 / 5..25 source; decide the prescaler split before the BTL RTL is frozen (the BTL leaf exists already).
3. H4a: add the independent Tx kill gate to the top contract before the top is written.
4. H3: choose the conformance source and add it to section 15.
5. M1, M2, M3: record decisions (XL-readiness, TDC structure, gateway non-goal).
6. Hygiene items in one pass.

Sources used for the web column: STM32H7 FDCAN driver and manual copies (indicative only); NXP FlexCAN IP page and S32K community posts; Renesas RH850/RS-CANFD application notes and leaflet; ISO 11898-1:2024 catalogue abstract; a CAN XL IP press release (design-reuse). None is a primary datasheet.


## Appendix B — Original pre-fix leaf review, 2026-11-09

**Historical record.** Original source: `rtl_review_2026-11-09_pre_fix/rtl_review_2026-11-09.md`. Conclusions and test results below describe that date only; they were not rerun during consolidation. Later dispositions take precedence.

### RTL review of the CAN FD Controller leaf modules (state of 2026-11-09)

Review only: **no RTL, HDS or CSR file was changed.** Scope, evidence level and limits first, findings after.

#### 1. Scope and evidence level

| Item | Status |
|---|---|
| Files read in full | `rtl/m_canfd_bsp.sv` (1462 lines), `m_canfd_btl.sv`, `m_canfd_tdc.sv`, `m_canfd_stuf.sv`, `m_canfd_crc.sv`, `m_canfd_eml.sv`, `m_canfd_cdc.sv`, `m_canfd_rst.sv` |
| Not read in detail | `m_canfd_sync_bit.sv`, `m_canfd_sync_hsk.sv`; the generated CSR (`m_vlsit_csr_canfd.sv`, 390 KB, 106 registers, 765 ports) only through `CSR_GENERATED.md` |
| Not existing yet | Rx filter, Rx and Tx handlers, message RAM master, timestamp, DMA, interrupts, power and partial networking, TTCAN, safety module, write protection, **top module** |
| Lint | Verilator 5.053 `-Wall` on `m_canfd_crc` + `m_canfd_stuf` + `m_canfd_bsp`: one UNUSEDSIGNAL warning (unused bits of `i_tx_frame_can`: `[127:54]` and `[47:31]`). No lint log of the BSP exists in `rtl/`. |
| Simulation | **Not done.** A small testbench was written (`research/rtl_review_tb/tb_core.sv`: BTL + BSP + EML as a minimal core, internal-loopback mode and bus-fault mode). It compiled with Verilator, but the link step failed in this environment (`ld returned 5`, the executable is truncated); Icarus Verilog cannot compile the enum assignments of the BSP. |

Consequence: every behavioral finding below comes from **reading the code against the HDS (v0.4) and the protocol rules**, not from a run. Each one names the test that would confirm or refute it. "Confirmed by reading" means the code path is explicit; "Suspected" means it depends on a reading of the standard or on a cross-module connection that does not exist yet.

#### 2. Findings that block software development or interoperability

| # | Finding | Evidence in the code | Status | Test that decides it |
|---|---|---|---|---|
| R1 | **Internal loopback cannot complete a transmission.** The own transmitted bit is looped back (`w_rx_wire_bit = lbk_int ? reg_tx_bit_sent : i_sample_val`), but the node never drives a dominant ACK slot in loopback (only a receiver does) and a recessive ACK slot is an ACK error for the transmitter; `reg_ack_seen`, required for `w_tx_end_good`, needs a dominant ACK. | bsp 409, 535-539, 633-634, 1037-1039, 655-658 | Confirmed by reading | `tb_core.sv` MODE 0: expect `tx_ok = 0`, `ack_err > 0`. Commercial IP (M_CAN, research file C1) lets internal loopback ignore the ACK; the HDS says loopback is "a functional self-test" (OP, 10.1). |
| R2 | **Classic DLC 9 to 15 is received as 0 data bytes.** `f_dlc_len` has no case for `{fd=0, dlc 9..15}` and falls to the default 0, while ISO treats these Classic codes as 8 bytes. A valid Classic frame with DLC > 8 is then parsed with no data field, the CRC is read at the wrong position and the node answers with errors. The Tx path clamps to 8 correctly (bsp 389-392). | bsp 325-358, 402 | Confirmed by reading; the rule "Classic DLC > 8 = 8 bytes" is general CAN knowledge, check the ISO clause | Directed Rx test with DLC = 9..15 Classic frames from a reference node |
| R3 | **The error delimiter does not wait for a recessive bit.** After the 6 flag bits the BSP counts 8 samples in `ERR_DEL` whatever the bus level (only a dominant-sequence counter is kept). When other nodes' flags overlap (up to 12 dominant bits on the bus), this node leaves the delimiter early, sees dominant in its own intermission and sends overload frames; its timing no longer matches the other nodes. | bsp 879-886, 1179-1184, 1373-1389 | Confirmed by reading; the delimiter rule is in HDS REQ-FUNC-014 and ISO | Two-node test with one node starting its flag later than the other |
| R4 | **Bus-off recovery cannot complete unless the top masks `i_bus_off`.** The BSP leaves `BUS_OFF` only when `i_bus_off` falls (889); `o_bus_off` of the EML falls only after 128 `evt_idle11` events (EML 141, 149-151); the BSP emits `evt_idle11` only in state `INTEG` (1368-1371), which it never enters while `i_bus_off` is high (680-683, 670-673). The HDS port table (14.2.5) says only "error-management state"; no document defines the masking. | bsp 670-683, 887-889, 1368-1371; eml 141-151 | Confirmed for the module pair as written; may be solved at the top, which does not exist | `tb_core.sv` MODE 1: after the fault is released and `restart_req` pulsed, `bus_off` must fall within about 128 x 11 bit times |
| R5 | **Transmit error counting differs from HDS 10.8.3 (rules 3 and 4, exceptions 1 and 2).** (a) For an error-active transmitter a first bit error raises both `evt_tx_err_count` and `evt_tx_bit_err_flag` in the same cycle (bsp 1330-1334) and the EML adds 8 for each, so TEC rises by 16 where rule 3 gives 8 (rule 4 is for a bit error *while sending a flag*). (b) `evt_tx_err_count` is suppressed for the whole error-passive state (1331), not only for exception 1; a passive transmitter's form or stuff error is then never counted. (c) Exception 2 (stuff error in arbitration on a recessive stuff bit) is not implemented. | bsp 1330-1334; eml 97-108 | Confirmed by reading against HDS text; the HDS says the BSP "excludes exceptions 1 and 2" and implements dedicated events for rules 4 to 6 | `tb_core.sv` MODE 1 prints each TEC step: expect +8 per failed attempt |
| R6 | **CC CRC error: the error flag starts one bit late.** HDS REQ-ERR-001: first EOF bit. In the RTL the transition to `ERR_FLAG` happens on the sample of the first EOF bit (idx 0), so the flag is driven from the second EOF bit. The FD path (wait of 3 samples) is consistent with the HDS. | bsp 845-851, 829-831 | Suspected (depends on the exact convention of "first EOF bit" in WF-071) | Directed test with a Classic frame with a bad CRC, compare with WF-071 |
| R7 | **A dominant bit in the third intermission bit is not taken as SOF.** The FSM moves to `IDLE` on the third intermission sample whatever its level (871) and `w_rx_sof_start` needs state `IDLE` at the sample (420-422) with `idle_count >= 11`, which a dominant sample has just reset (1225). A frame that starts in that bit (allowed by the standard for a node with a pending request) is then not acknowledged by this node. | bsp 863-873, 420-422, 1225 | Suspected (check the ISO clause on intermission) | Two nodes, one starting SOF exactly in the third intermission bit |

R1 to R5 should be fixed before any verification work, because each of them changes what software sees: the self-test, the Rx data length, the error counters and the bus-off recovery are the first things a driver exercises.

#### 3. Findings that matter for integration and safety

| # | Finding | Evidence | Note |
|---|---|---|---|
| R8 | **REC is capped at 127 and error-passive is declared at 127.** HDS rule 9 says passive at a counter of at least 128, rule 8 says REC saturates at 127; both cannot hold. The RTL resolves it with `REC >= 127` as passive, one count earlier than ISO (passive when the counter exceeds 127). | eml 86-96, 207-209 | Decide in the HDS; a 7-bit REC plus a sticky flag (the M_CAN way, research C1) or a full 8-bit REC fixes it. |
| R9 | **The counter "mirror" of SM-06 shares the next-state logic.** `reg_tec_mirror/reg_rec_mirror` are loaded from the same `w_tec_nxt/w_rec_nxt` (eml 222-236): a fault in that logic hits both copies and is not detected. The FMEDA worksheet assumes 99 % coverage for SM-06 as a full duplicate. | eml 82-132, 222-236; `verification/models/can_safety_model.py` COVER | The assumed coverage is higher than what this structure gives. Duplicate the logic, or lower the assumption (ASM-021). |
| R10 | **The timing ceilings of the HDS are in the RTL**: total bit time 8..80 tq nominal and 5..25 tq data, one prescaler for both, data total no larger than nominal total (btl 22-26, 222-233). The HDS limits TDC to m = 1 or 2 (REQ-BTL-005, DEC-082), which makes a 250 kbit/s nominal rate with a fast data phase impossible to configure at 40 or 80 MHz. The BSP, however, has no prescaler input: `o_tdc_frame_active` and `o_tdc_measure_start` (bsp 591-601) are not qualified by m, so the RTL does not implement the m = 1 or 2 condition that DEC-082 assigns to it. The port `i_cfd_nbt_nbrp` is 9 bits but only 0..31 is used (btl 174-179). | btl; see `hds_critical_review_2026-11-08.md` H2 | Same decision as H2; the RTL only inherits it. |
| R11 | **Out-of-range timing values are clamped silently and the node starts.** A scalar field above its limit is replaced and only `cfg_fix` is set; `timing_cfg_valid` stays 1 when the clamped tuple is legal (btl 153-236, 317-319; bsp 583-585). The node then runs with a bit rate that software did not program, on a live bus. | btl, bsp | For a drone or a vehicle a wrong bit rate disturbs the bus. Either hold INIT for any clamp (as for an illegal tuple) or make `cfg_fix` sticky and documented in the driver flow. |
| R12 | **The TDC delay line is two shift registers of 287 bits plus two 287-to-1 selectors** (tdc 45-46, 107, 110): about 574 flops and a wide mux in the CAN clock. | tdc | Known as M2 in the HDS review; the timing of the 287:1 select at the CAN clock has to be checked in synthesis. |
| R13 | **Tx metadata is mostly not consumed by the BSP.** Lint shows `i_tx_frame_can[127:54]` and `[47:31]` unused: the Tx event, message marker and similar fields must be kept by the (missing) Tx handler. The Rx bundle words 1-3 are zero except the flags (bsp 554-565): the SOF timestamp word is left to the missing timestamp block. | bsp 554-565; lint | Not a defect today; it fixes what the handler must do. |
| R14 | **Transmit start depends on the frame waiting at the CDC output.** The BSP accepts a Tx frame only in `IDLE` or `INTEG` (bsp 410-413) and starts at the next transmit point (415-419). Back-to-back transmission without a gap therefore needs the frame already presented by the 4-phase CDC handshake before the intermission ends. | bsp 410-419; cdc 217-233 | The latency of the handshake (two 2-flop crossings each way) against the shortest intermission has to be a stated requirement (REQ-MSG-016). |

Positive findings from the same reading: the CRC polynomials, initial values and the serial update are as in the ISO extract (crc 14-19, 48-53); the ISO FD stuff count is Gray coded with parity and counts only dynamic stuff bits (stuf 63-66, 138-144); dynamic stuffing and fixed stuff slots follow the field map (bsp 428-476); the reactive overload conditions and the two LLC-requested overloads follow HDS 10.8.2 (bsp 863-874, 845-859); the CC/FD CRC-error timing is split (bsp 819-831); ESI is sent from the error state (bsp 503); the reset-ready exchange and the soft-reset drain are simple and clear (rst 95-138).

#### 4. Comparison with Classic CAN controllers and commercial CAN FD IP

"M_CAN" and "GRCANFD" come from the documents read earlier (`commercial_canfd_ip_features.md`); "web" means a search summary only; "general" means the reviewer's memory, not verified here.

| Function | Classic CAN controller (general) | Commercial CAN FD IP | RTL today | Fit |
|---|---|---|---|---|
| 11/29-bit frames, RTR, DLC 0..8 | Yes; DLC 9..15 = 8 bytes | Yes (M_CAN) | Tx yes; **Rx DLC 9..15 wrong (R2)** | No until R2 |
| Arbitration, ACK, error and overload frames | Yes | Yes | Present; delimiter and 3rd-bit SOF issues (R3, R7) | Not yet |
| Fault confinement | 2.0 rules | ISO 8.1.4 rules, bus-off 128 x 11 | Counters present; deviations (R5, R8); recovery blocked (R4) | No |
| Internal loopback for self-test | Often (bxCAN: loop-back and silent modes, general) | M_CAN: internal loopback ignoring ACK (C1) | Does not complete (R1) | No |
| Bit timing, SJW, hard and soft sync | Prescaler, TS1, TS2, SJW | M_CAN: separate nominal and data prescaler; wide ranges | Rules implemented as in the ISO extract, but with ceilings (R10) | Partly |
| TDC, SSP | n/a | M_CAN: delay measured every frame, SSP = delay + offset | Implemented (brute force, R12); no run verification | Unverified |
| Message storage, filters, FIFOs, Tx scheduling | 3 mailboxes, 14 filter banks (bxCAN, general) | M_CAN-class RAM, 128+64 filters; FlexCAN enhanced Rx FIFO with DMA (web) | **Not in the RTL yet** | n/a |
| Timestamp, DMA, interrupts | Optional | Yes | **Not in the RTL yet** | n/a |
| Sleep, wake-up, partial networking | Basic | NXP pretended networking (web) | **Not in the RTL yet** | n/a |
| Safety | None | RAM error input, watchdog (M_CAN); ISO 26262 claims by some vendors (web) | Counter mirror only, with shared logic (R9) | Weak |

#### 5. Is the RTL usable for integration, software development, and a drone?

**Integration.** Not yet. There is no top, no message handling and no message RAM master, so there is nothing to connect the register block to. What exists is a protocol core (BTL, BSP, STUF, CRC, TDC, EML), a CDC hub and a reset block, each with a stable-looking port list, and the generated register block (106 registers). The module contracts (named-field ports of 14.2.5) are good for integration; R4 shows that at least one contract (`i_bus_off`) is incomplete.

**Software development.** Not yet, and four of the findings would hit the first driver tests: loopback (R1), Rx length of Classic DLC > 8 (R2), TEC values (R5) and bus-off recovery (R4). Software can already be written against the register map, but the behavior behind the map is not there. The register model and the driver can start from the CSR workbook, which is the source of truth.

**Drone (DroneCAN over Classic CAN at 1 Mbit/s with 29-bit identifiers, Cyphal over Classic or FD; from the research file, partly inference).** The Classic path of the core is what a DroneCAN node uses first, so R2, R3, R5 and R7 matter more for a drone than the FD path. DroneCAN nodes are expected to recover from bus faults on their own; R4 and R5 decide that. Hardware timestamps and the priority Tx queue, which the research marks as needs of a flight controller, are not in the RTL yet. The 80-tq nominal ceiling is no obstacle at 1 Mbit/s (R10), but the clamp policy (R11) matters on a small drone where a wrong bit rate disturbs every other node.

#### 6. Suggested order

1. Fix R1 to R5 in the BSP and EML (small, local); decide R6 and R7 against the ISO text.
2. Get a working simulation: the Verilator link failure here is an environment problem (`ld returned 5`, truncated executable); the testbench in `research/rtl_review_tb/` can then be run in MODE 0 and MODE 1, and extended with a second node model for R3, R6 and R7.
3. Add a stated rule for `i_bus_off` at the top (R4) and for the Tx handshake latency (R14).
4. Decide R8 to R11 in the HDS (counter width, safety duplicate, prescaler policy, clamp policy).
5. Only then write the missing blocks; each of them will otherwise inherit these behaviors.


## Appendix C — Approved leaf-review disposition, 2026-11-09

**Historical record.** Original source: `rtl_review_2026-11-09.md`. Conclusions and test results below describe that date only; they were not rerun during consolidation. Later dispositions take precedence.

### CAN Controller RTL review disposition (2026-11-09)

#### Scope and evidence

This is the post-review disposition for the approved change set. The review compared the BSP/EML RTL and HDS with the supplied ISO 11898-1:2024 technical extract. Bosch CAN FD Specification 1.0 is not present in the project, so Bosch non-ISO FD behavior remains source-limited.

The approved profile set is Classic-only, ISO CAN FD, and selectable Bosch non-ISO CAN FD. Classical CAN remains supported in FD-capable builds. CAN XL is excluded from every profile.

“RTL corrected” below means the code was changed and passed static rule-check/lint. No simulation was run, so waveform-level behavior remains unverified.

#### Findings

| ID | Disposition | Review result |
|---|---|---|
| R1 | RTL corrected; simulation pending | Internal and external loopback now provide a virtual dominant ACK to the transmit-side monitor. The virtual ACK does not change the physical CAN output. The self-transmitted frame can complete and enter the receive/filter path as required by REQ-FUNC-013/019. |
| R2 | RTL corrected; simulation pending | Classic DLC codes 9–15 now decode to 8 data bytes. FD DLC decoding is unchanged. |
| R3 | RTL corrected; simulation pending | The error delimiter counts from the first sampled bit after the six-bit flag for both TX and RX. It completes after eight consecutive recessive samples; any dominant sample resets the run, and a dominant sample at the final delimiter position starts a reactive overload. No role-specific delimiter-sample skip is used. Overlapping-flag and delimiter waveforms are still required. |
| R4 | Deferred to top-level integration | BSP bus-off exit waits for its i_bus_off input to fall, while EML recovery needs idle events that BSP currently produces only in integration state. No top exists to define the required recovery handshake/masking. Do not connect the leaves directly without resolving this contract. |
| R5 | RTL and HDS corrected; simulation pending | A transmit error now generates one generic +8 event, avoiding the previous +16 double count. The passive-transmitter ACK exception is deferred until the passive flag has been observed. Exception 2 suppresses TEC only for the specified arbitration stuff-error wire condition. Dedicated TX/RX events now represent bit errors while sending active error/overload flags. HDS §10.8.3 and TEST-040 describe the cases. |
| R6 | Deferred to waveform confirmation | No RTL change. The Classic CRC-error flag start still needs comparison against WF-071 and the exact sample/bit-transition convention before deciding whether it is late. |
| R7 | RTL and HDS corrected; simulation pending | A dominant SOF at the third intermission bit is accepted directly while the FSM is in INTERM with the third-bit count selected. No pending-boundary state is needed because detection and the state transition use the same bus sample. |
| R8 | RTL and HDS corrected; simulation pending | REC can now reach and saturate at 255; error-passive begins at 128. +8 REC events saturate at 255. A successful reception sets REC above 127 to the product-selected value 127, per the ISO rule and HDS decision. |
| R9 | HDS risk classification corrected; RTL unchanged | The EML mirror registers use the same next-state logic as the primary counters. They can detect a stored-state mismatch but cannot detect a common fault in that logic. HDS no longer grants independent logic-fault coverage credit. Independent counter-update logic needs a separate design review before any FMEDA credit. |
| R10 | Review arithmetic corrected; TDC gate deferred | The non-XL Table 13 timing ranges are not the issue claimed in the original review. At 40 MHz, m=2 and 80 tq produce 250 kbit/s nominal timing. At 80 MHz with m<=2, 250 kbit/s would require 160 tq, beyond the 80-tq nominal maximum; this is a product clock/TDC constraint, not a general protocol-range defect. The missing RTL qualification of TDC by m=1/2 remains open until top-level integration. |
| R11 | Not an RTL defect | Scalar timing clamp plus cfg_fix is the approved behavior in REQ-ERR-005/DEC-074. Illegal cross-field tuples keep INIT asserted. No change was made. |
| R12 | PPA risk, not a functional finding | The two 287-entry delay histories imply roughly 574 state bits plus selection logic. The actual cell area and timing depend on synthesis, library, and constraints; no PPA claim is made. |
| R13 | Integration dependency | The BSP does not consume all Tx metadata because the Tx handler is absent. This is not a leaf-module bug. The handler must retain and use the metadata needed for Tx events and message markers. The existing unused-field lint warning remains visible. |
| R14 | Requirement exists; implementation proof deferred | REQ-MSG-016 already requires the next candidate to start no later than the end of intermission. The missing Tx handler/top prevents proving CDC prefetch latency meets that requirement. |

#### RTL changes

- rtl/m_canfd_bsp.sv: virtual loopback ACK, Classic DLC mapping, consecutive-recessive error delimiter without a role-specific sample skip, direct third-intermission SOF acceptance, and role/exception-qualified counter events.
- rtl/m_canfd_eml.sv: 8-bit REC behavior through 255, passive threshold at 128, saturation on +8, and successful-reception recovery from REC above 127.
- VLSIT_CAN_FD_CONTROLLER_HDS.md: clarified profiles, loopback ACK, DLC mapping, delimiter/SOF behavior, counter rules, safety mirror limits, and approved deferrals.

#### Static validation

- VLSIT RTL rule checker: 2 files, 0 errors, 29 warnings. The warning count matches the pre-fix baseline; warning classes are existing comment, hierarchy, naming, and parameter-literal findings.
- Verilator BSP lint: 0 errors, 1 existing UNUSEDSIGNAL warning for unused Tx-bundle fields.
- Verilator EML lint: 0 errors, 0 warnings.
- Simulation was not run. The earlier diagnostic testbench is not assertion-based verification evidence.
- Bosch non-ISO FD conformance is not claimed because its normative source is unavailable.

Logs: research/rtl_review_2026-11-09_post_fix_rule_check.md, research/rtl_review_2026-11-09_post_fix_bsp_lint_final_2.log, and research/rtl_review_2026-11-09_post_fix_eml_lint_final_2.log.



## Appendix D — Historical post-fix rule-check evidence, 2026-11-09

**Historical record.** Original source: `rtl_review_2026-11-09_post_fix_rule_check.md`. Conclusions and test results below describe that date only; they were not rerun during consolidation. Later dispositions take precedence.

### RTL rule check

Files: m_canfd_bsp.sv, m_canfd_eml.sv

| Level | Rule | File:line | Finding |
|---|---|---|---|
| WARN | CMT-01 | m_canfd_bsp.sv:411 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:424 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:430 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:435 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:622 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:624 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:626 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:629 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:631 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:642 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:645 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:647 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:662 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:673 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:676 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:688 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:690 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:1309 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:1473 | no functional comment before this assign group |
| WARN | HIE-02 | m_canfd_bsp.sv:14 | module has instances and also logic; a structural top should contain instances only (HIE-02) |
| WARN | NAM-08 | m_canfd_bsp.sv:103 | port 'o_tx_result_error' spells out 'error'; NAM-08 writes 'err' |
| WARN | PAR-03 | m_canfd_bsp.sv:33 | literal 32'd32 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:339 | literal 7'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:340 | literal 7'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:341 | literal 7'd4 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:342 | literal 7'd5 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:343 | literal 7'd6 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:344 | literal 7'd7 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:345 | literal 7'd8 may be a magic number (P10); name it with a parameter, localparam or enum member |

Rules failed: none
Rules warned: CMT-01, HIE-02, NAM-08, PAR-03
Rules clean: ARI-04, CMT-05, COM-02, COM-03, COM-04, COM-06, COM-07, ENM-01, ENM-03, ENM-04, ENM-05, ENM-06, FIL-01, FIL-02, FIL-03, FIL-04, FIL-05, FIL-06, HIE-01, HIE-03, HIE-05, NAM-07, NAM-09, NAM-TBL, P1, P11, P12, P13, P14, P17, P18, P19, P2, P20, P21, P22, P24, P25, P26, P27, P29, P3, P30, P4, P6, P7, PAR-01, PAR-02, R-019, R-027, R-032, R-035, R-036, R-038, R-071, R-072, SCP-01, SEC-8.1, SEQ-01, TYP-02, TYP-06


## Appendix E — Protocol review and recorded correction status, 2026-11-11

**Historical record.** Original source: `hds_rtl_review_vs_iso_2026-11-11.md`. Conclusions and test results below describe that date only; they were not rerun during consolidation. Later dispositions take precedence.

### CAN FD Controller: design review against ISO 11898-1:2024 (2026-11-11)

The review itself changed nothing; the fixes listed in section 3a were applied afterwards, one at a time, and are regression-tested in `../verification/` (`python run_regression.py`, 13 tests). The patch of F1 as first proposed is kept in `review_probe_2026-11-11/`.

#### 1. Evidence used

| Source | How it was used |
|---|---|
| `ISO_11898-1_2024(en).pdf` (converted with `pdftotext`; clause numbers below are the standard's) | Read directly for 6.6.11.5, 6.6.13, 6.6.21, 7.3.2 to 7.3.5, 8.1.4. Earlier reviews (2026-11-08/09) worked from the project extract only. |
| `rtl/m_canfd_crc.sv`, `m_canfd_stuf.sv`, `m_canfd_btl.sv`, `m_canfd_tdc.sv`, `m_canfd_eml.sv`, parts of `m_canfd_bsp.sv` | Read in full (first five) or at the quoted lines (BSP). |
| HDS `VLSIT_CAN_FD_CONTROLLER_HDS.md` | Searched for the points below; not read in full (619 KB). |
| One simulation | `tb_btl_edge.sv` drives `m_canfd_btl` with an ideal transmitter (finding F1). |

Not reviewed: the rest of BSP (1786 lines), TXH, RXH, MRAM, DMA, PN, TT (ISO 11898-4 is not supplied), safety, the CSR workbook, `m_canfd_top.sv` (3322 lines). The table in 7.3.3 (Table 13) came out of the PDF garbled, so only its prose sentences are quoted.

#### 2. Verified correct (so the review is not one-sided)

- CRC polynomials 0x4599 / 0x1685B / 0x102899 and the start values (CRC15 all zero; CRC17 and CRC21 with the single 1 in the MSB) match 6.6.4.4. The shift-register update matches the standard's pseudo-code.
- The stuff-count code (Gray code of the count modulo 8 plus parity bit) matches Table 8; only dynamic stuff bits are counted; a fixed stuff bit has priority over a dynamic one (6.6.13.3.1).
- Error counting in `m_canfd_eml.sv` matches 8.1.4.2 rules a) to h), the 127/128 and 255/256 limits, REC set to 127 after a good frame above 127, and bus-off recovery after 128 occurrences of 11 recessive bits (8.1.4.4).
- The dominant-bit run rule f) (8 after a passive flag, 14 after an active flag or overload flag, then every 8 more) is implemented by counting 8 dominant samples inside the delimiter.
- ESI is sent recessive when error-passive; a dominant last EOF bit is not a form error; a dominant 8th delimiter bit starts an overload frame; the CC FCRC error flag starts at the first EOF bit and the FD one three bits after the CRC delimiter (6.6.21.3.1).
- The prescaler restriction (one prescaler for nominal and data) is what 7.3.3 literally requires ("There shall be one prescaler m for the three sets"). The 8..80 and 5..25 totals are minimum ranges ("at least"), so a cap at those values is allowed. The 2026-11-08 review (H2) overstated this point.

#### 3. Findings, ranked

##### High

**F1. The bit-time logic stalls one clock on every edge that lands in Sync_Seg, so the sample point moves by one clock (simulated).**
`m_canfd_btl.sv`, in `p_ff_btl_state`: the chain is `if (w_edge_accept) ... else if (w_tick) ... else div+1`. When an accepted edge falls in the sync segment (`ENUM_SEG_SYNC`), or in SEG1 while `i_tx_dom` blocks resynchronization, the case does nothing except set `reg_synced`. Because the tick branch is the `else`, `reg_div` and `reg_t` do not advance on that clock.
Evidence: ideal transmitter, N clocks per bit, alternating bits, `i_cfd_nbt_nsjw` = 1, no frame logic.

| Prescaler m | Bit length | Sample point, clocks after the synchronized edge, bits 4..13 |
|---|---|---|
| 1 | 17 clk | 13, 13, 14, 14, 13, 13, 14, 14, 13, 13 |
| 2 | 34 clk | 26, 26, 27, 27, 26, 26, 27, 27, 26, 26 |

An ideal stream should give a constant value. With m = 1 the error is a full time quantum (about 6 % of a 17-tq bit, 12.5 % of an 8-tq data bit), and it shifts the SSP reference too, because `o_min_tq_tick` is also suppressed on the stalled clock (`!w_edge_accept`). An ISO 16845-1 sample-point test would see it.
Fix, verified with the same stimulus (all bits 13 and 26): run the normal counter update when the edge causes no synchronization. The patch is `review_probe_2026-11-11/m_canfd_btl_sync_stall_fix.patch` (4 lines of logic). Rerun the BTL lint and the 8-tq data-phase case before adopting it.

**F2. A stuff-count (SBC) mismatch is treated as an immediate stuff error; the standard makes it an FCRC error.**
6.6.21.2 c): the FCRC error includes "the SBC of an FD frame does not match ... or the SBC parity does not match", checked at the sample point of the CRC delimiter; 6.6.21.3.1: no ACK, error flag three bit-times after the CRC delimiter.
RTL: `m_canfd_bsp.sv:779` `w_stuff_err = i_sample && (w_rx_stuff_err || w_rx_sbc_err)`, which feeds `w_err_detect`, so the FSM goes to `ENUM_ST_ERR_FLAG` from the CRC field and the code is STUFF. The same event also sets `reg_crc_bad`, so the intent of the CRC path is there but is overruled.
HDS: row 635 says "A mismatch is an FD CRC error", while `ERR-002` (line 2009) lists "a stuff count mismatch (ISO)" under STUFF. The HDS contradicts itself and `REQ-ERR-001` does not say which. In a healthy network the SBC always matches, so this shows only under a disturbance; there the node would send a flag about 15 bits too early and other nodes see stuff and form errors instead of one flag after the delimiter.
Action: remove `w_rx_sbc_err` from `w_stuff_err`, let it join the CRC-error path, and fix `ERR-002`.

**F3. A wrong fixed stuff bit is reported as a stuff error; the standard says form error.**
6.6.13.3.1 ("It shall detect a form error if the fixed stuff bit has the same value as its preceding bit"), 6.6.21.2 b) NOTE and d).
RTL: `m_canfd_stuf.sv` raises `o_rx_stuff_err` for a fixed slot, and BSP maps it to the stuff event. HDS `ERR-002` also says "a violated fixed stuff bit" is STUFF. The counters are the same for both classes, but the last-error code (LEC/DLEC) and any test that checks it differ.
Action: give the fixed slot its own `o_rx_form_err` output.

**F4. The CRC delimiter is always one bit; the standard requires the transmitter to accept two.**
6.6.11.5: "In FD frames, the CRC delimiter may consist of one or two recessive bits. A transmitter ... shall accept two recessive bits before the edge from recessive to dominant that starts the acknowledge slot."
HDS: no sentence about it (searched "two recessive", "second ... delimiter"); frame tables list one bit. RTL: `ENUM_ST_CRC_DEL` goes straight to `ENUM_ST_ACK`, and `w_ack_err` fires if the ACK slot sample is recessive. If a receiver's dominant ACK starts one bit late (it "sends its acknowledge bit after the first CRC delimiter bit" as seen at its own sample point), the transmitter reports an ACK error.
Action: add the tolerance to the HDS and to the transmit-side ACK-slot detection (this is where a small directed test is cheapest).

**F8. The transmitter deadlocked at the first fixed stuff bit of an ISO FD frame (found while testing F4, fixed).**
`m_canfd_bsp.sv`: `w_tx_field_step = i_sample && reg_tx_adv`, and `reg_tx_adv` is cleared on a fixed stuff slot, so the FSM never left `ENUM_ST_FIX_PRE` and no ISO FD frame could be transmitted (simulation: state stuck at FIX_PRE for the whole run; non-ISO FD frames, which have no fixed stuff bits, completed). Fix: register `reg_tx_fixed` at the transmit point and let it step the field like `reg_tx_adv`. The receive path was already correct (`w_rx_field_step` includes `w_fixed_slot`).

##### Medium

**F5. TDC counts in time quanta, the standard counts in minimum time quanta (clock periods).**
7.3.2: "The minimum time quantum (tq.min) shall be one node clock period long"; 7.3.4 gives the SSP offset (1..160), the measured delay and the 95 compensation range in tq.min, and says that with m = 2 an odd SSP value "may be determined by dividing ... by 2".
HDS REQ-BTL-012 and `m_canfd_tdc.sv`: `o_min_tq_tick` is one pulse per prescaled quantum (`w_tick`), and `tdco`, `tdcf`, `tdcv` and the 287-entry history all count those pulses. At m = 1 the two agree. At m = 2 the offset is doubled (`tdco` = 3 puts the SSP 6 clocks after the measured delay, not 3), `tdcv` reads half the loop delay in clocks, and a driver written for an ISO or M_CAN style register would mis-place the SSP. TDC with m = 2 is allowed by REQ-BTL-005, so this is reachable.
Action: either count clocks in TDC (history shifts per `i_clk_can`, indexes halve) or rename the unit and say so in the CSR description and the HDS, with a worked m = 2 example.

**F6. Bit-timing limits are stated as ceilings and the CSR ranges exceed them.**
7.3.3: the totals 8..80 and 5..25 are minimums. The HDS makes them maxima (`REQ-BTL-001/002`). That is legal, but `nprop` is 9 bits (up to 384) while a total of 80 makes every `nprop` above about 76 illegal, and `dprop` allows 128 while total 25 allows 21. The dead range is silently turned into `cfg_fix`. Also state which table is claimed: Table 13 lists per-segment ranges (Prop_Seg up to 384) that this implementation does not meet; Table 12 (2015-compatible) allows separate prescalers. If 2015 interoperability is a goal, a separate data prescaler is cheap (one 5-bit field already exists: `dbrp`, it is just forced equal).

**F7. Verification evidence does not match the amount of review effort.**
The folder has about 270 lint logs and 60 rule reports but no RTL simulation (DEC-067). A 60-line testbench found F1 in the first run. The Python models in `verification/models/` are not co-simulated against the RTL. Recommendation: before any further leaf work (TT, safety), simulate BTL, STUF, CRC and the BSP frame path against the model for Classic and FD frames, and run the ISO 16845-1 style sample-point and error cases for F1 to F4.

##### Low

- README "Status (2026-11-10)" says `m_canfd_top.sv` is absent; the file exists (3322 lines) with `rtl_rule_report_top_20261110.md`. Update the status text.
- `bo_cnt` reset 129 vs 128 (earlier review) is still undocumented in one sentence.
- Earlier review R10 is right about the 80-tq total at 80 MHz: it is a product clock constraint, not a protocol defect.

#### 3a. Status of the fixes (2026-11-11)

| Finding | State |
|---|---|
| F1 | Fixed in `m_canfd_btl.sv`; probe shows a constant sample point. |
| F2, F3 | Fixed in `m_canfd_stuf.sv` and `m_canfd_bsp.sv`; STUF probe passes; BSP only linted. |
| F4 | Fixed in `m_canfd_bsp.sv` (second CRC delimiter bit for the transmitter, dominant ACK phase of up to two bits for all nodes; ISO FD only). `tb_bsp_ack_tolerance.sv`: 9 of 9 cases pass; with the tolerance forced off the late and two-bit cases fail, so the test is sensitive. HDS: REQ-FUNC-013, REQ-ERR-007, TEST-083. |
| F8 | Fixed in `m_canfd_bsp.sv`. |
| F5 | Fixed: `m_canfd_tdc.sv` counts tq.min (one `i_clk_can` period); the unused `o_min_tq_tick` port is removed from BTL, BSP and the top. `tb_tdc_unit.sv`: before the fix m = 2 read `tdcv` = 6 for a 10-clock delay and missed an echo flipped at the SSP; after it both prescalers pass for delays 7, 10, 11, 15 and offsets 1, 4, 5, 6. HDS: REQ-BTL-005, REQ-BTL-012, DEC-104 (DEC-081 superseded), WF-073 redrawn, TEST-067. |
| F6 | Fixed: `m_canfd_btl.sv` now accepts totals 8..641 and 5..385 tq (the CSR field maxima) instead of 8..80 and 5..25. `tb_btl_range.sv`: 5 of 8 cases failed before and all 8 pass after; the 641-tq bit keeps a constant sample point. The remaining excess `nbrp[8:5]` and `dprop` above 128 is documented as clamped with `cfg_fix`; narrowing those CSR fields was not done (it changes the register map). HDS: REQ-BTL-001, section 10.6.1, DEC-105, TEST-084. |
| F7 | Done: `verification/` holds a regression (`run_regression.py`, `Makefile`) with unit tests and a frame co-simulation of `m_canfd_bsp` against `verification/models/can_frame_model.py`, an independent encoder written from the standard. 96 frames in both directions pass. HDS: section 15.1, DEC-106, TEST-085. Open: whole-top, two-node, error-injection, arbitration and ISO 16845-1 style tests. |
| F9 | Found by the co-simulation, fixed in `m_canfd_stuf.sv`: the transmit stuffing run did not count the SOF bit (the clear and the SOF transmit point coincide), so an identifier starting with four dominant bits was sent without its stuff bit. |
| F10 | Found by the co-simulation, fixed in `m_canfd_bsp.sv`: a node that was only receiving drove its stale transmit identifier and, through the transmit stuffing, dominant stuff bits onto the bus. Now only the transmitter, the ACK bit and the error and overload flags drive the pin. |
| F11 | Found, fixed in `m_canfd_bsp.sv`: the DLC to DATA decision of a receiver used the length register one clock before it was written, so every received frame with data skipped its data field. |
| F12 | Found, fixed in `m_canfd_bsp.sv`: the FIX state reset the field index, so the CRC bit index of an ISO FD frame restarted after every fixed stuff bit (wrong CRC on transmit, no valid CRC check on receive). |
| F13 | Found, fixed in `m_canfd_bsp.sv`: the r0 bit of an extended Classic frame was skipped because the FDF state looked at the current bit instead of the latched IDE bit. |

#### 4. Suggested order

1. F1 (verified fix), then add the sample-point test to a regression.
2. F2 and F3 together (both live in the BSP/STUF error classification) and the `ERR-002` row.
3. F4 (new requirement, new test).
4. F5 decision (unit), before the CSR is frozen further.
5. F6 documentation; F7 plan.

#### 5. Reproduce F1

```
verilator_bin.exe --binary --timing -Wno-fatal -Wno-lint -Wno-style --top-module tb_btl_edge -GNBRP=0 \
  --Mdir build -f ../../rtl/filelist.f ../verification/tb/tb_btl_edge.sv
```
Run from `rtl/`; `-GNBRP=1` gives m = 2. On Windows add the ucrt64 `bin` folder to PATH to start the binary.


## Appendix F — Specification editorial review, 2026-11-11

**Historical English rendering of `hds_spec_review_2026-11-11.md`.** The original review examined version 0.4, dated 2026-11-10, with 3,633 lines. These observations and measurements are retained as historical evidence and are not asserted to remain current without rechecking.

### Method and recorded strengths

The author read all 22 sections, ran `vlsit_spec_tool.py check`, compared figure references with files, compared register names with `regs_canfd.json`, and checked identifier definitions against references. The checker exited 1 with two errors across 22 sections. There were 126 unique figure references, of which 125 existed. All 111 referenced register names existed. All 134 requirements had traceability rows; mechanical completeness did not establish correctness of the row contents.

The historical identifier audit reported TEST-001 through TEST-086; SVA-001 through SVA-030; COV-001 through COV-013; WF-001 through WF-080; DEC-001 through DEC-110; CDC-001 through CDC-017, with no identifier gaps or duplicate decision identifiers. SVA-001 shared a row with COV-001, producing 29 standalone assertion rows. Referenced research artifacts existed at that time.

The review credited explicit reference precedence, restrained conformance claims, recording of unresolved connections rather than invented constants, separation of safety build/runtime/report/reaction controls, and the draft timing-constraint rationale for avoiding broad clock-group exceptions that could hide bundled-data maximum-delay constraints. It connected protocol findings F1–F13 with DEC-104 onward, corrected stuff-count/fixed-stuff error classification, and the relevant tests and waveform updates. These are historical observations, not new verification results.

### Historical priority-one editorial findings

| Reference | Finding and reason | Proposed correction |
|---|---|---|
| E1 | DEC-105 through DEC-110 appeared at lines 761–766 inside the six-column waveform table, using four-column decision formatting, and were absent from section 20. The renderer and the authoritative decision register therefore disagreed. | Move the six rows into section 20, preserving identifiers, dates, sources and dispositions. |
| E2 | Section 19 rows REQ-MSG-007 and REQ-MSG-018 at lines 3321/3332 had shifted columns. The module column contained requirement prose of 859/1176 characters; sources, configuration and test identifiers occupied the wrong columns. Identifier-count checks consequently gave a misleading impression of complete traceability. | Restore the five-column module/test/method/configuration mapping and inspect rendered tables. |
| E3 | `figures/wf_080.svg` was missing; only the waveform's JSON and HTML files existed. | Generate the required figure and rerun the specification checker. |
| E4 | DEC-107 retained `w_<signal>`, which the checker treated as a template placeholder. | Use a concrete naming-pattern description and rerun the checker. |

The two reported checker errors were `section 10: template placeholder left: <signal>` and `section 10.3: WF-080: figure figures/wf_080.svg not found`.

### Historical priority-two inconsistencies

| Reference | Observation | Reason for correction |
|---|---|---|
| E5 | Section 15.1 and TEST-086 still stated 525 undriven inputs after decisions reduced the count to 473 and then 313. | Integration summaries must describe the same baseline as the decision log; current RV-006 supersedes these counts. |
| E6 | Section 1 said simulation was deferred, while DEC-106 and section 15.1 recorded simulation and 96 frame checks. | Readers need to distinguish previously deferred work from work actually executed. |
| E7 | REQ-SAFE-006, SVA-030 and TEST-063 retained the one-CAN-edge stop bound although DEC-110 said to include crossing latency. | The normative requirement and acceptance check must match the implemented reaction path; see current RV-005. |
| E8 | Version 0.4 and last-updated 2026-11-10 preceded decisions dated 2026-11-11. | Document metadata must identify the reviewed revision. |
| E9 | DEC-019 appeared after DEC-104 at line 3519. | Restore identifier order to make decisions discoverable. |
| E10 | Section 14.2.5.2 preceded 14.2.5.1 at lines 2405/2440. | Restore heading order and check references. |
| E11 | An isolated item 4 appeared at line 2785, separated from port-contract notes 1–3 at lines 2730–2732. | Rejoin the list so the implementation contract is readable. |
| E12 | An empty verification-backlog heading appeared at line 1029. | Supply the intended backlog or remove the empty heading. |
| E13 | A power-scope bullet at line 1763 ended in an incomplete semicolon clause. | Complete the sentence without inventing a power claim. |
| E14 | TEST-083–086 were inserted between TEST-064/065; coverage and assertion rows were out of order. | Sort identifiers while preserving content and references. |

### Historical technical concerns and limits

1. The then-current 313 missing connections affected status snapshots, interrupt hardware loads and differently named controls. Pending DEC-110 workbook changes could leave section 11 inconsistent with generated registers. Mark pending interface changes explicitly rather than relying solely on a decision-log note.
2. The requested IP version value was 32-bit while its field was 16-bit; the provisional value `16'h0001` needed confirmation. The `data_max` feature encoding also lacked a complete table at that time.
3. Bosch non-ISO FD and time-triggered primary sources were missing; the peripheral-bus and functional-safety references had not been verified in that review. Product-profile descriptions must not become unsupported conformance claims.
4. DEC-105 extended nominal/data bit-time totals to 641/385 time quanta. Remaining excess register codes were clamped and flagged rather than changing the register map. Software documentation and boundary tests must cover these codes.
5. Planned acceptance criteria and executed results appeared together without an explicit status column. Add executed/backlog status so “No failure; all hit” is not mistaken for a measured result. Recorded examples were 9 acknowledgement-tolerance cases, 8 timing-range cases and 96 frame checks.

### Historical rule assessment and proposed actions

The original review recorded compliance with the 22-section structure, identifier traceability, four-register interrupt groups, reference precedence and explicit unresolved-input recording. It recorded a template-placeholder violation and a missing figure; it also identified misplaced decisions and safety requirement drift. The proposed order was: relocate decision rows; repair the two traceability rows; generate the missing figure and remove the placeholder; synchronize metadata and simulation/input-count summaries; reconcile safety timing; repair headings/lists/sentences; and distinguish executed verification from backlog. The author's effort estimate was one to two hours of editorial work followed by a checker rerun; that estimate is historical, not a current commitment.

The original conclusion called the listed document-structure defects editorial rather than architectural and suggested advancing to version 0.5 after correction. That conclusion applied only to that editorial review's scope; it does not override the active integration findings RV-001 through RV-011.

---

## Appendix G — Closure of the active findings, 2026-12-01

**Record of the order of the designer on 2026-12-01 ("fix all bugs and update the specification to describe all fixed points").** Decision DEC-171 of the specification holds the full text; this appendix is the index. Each finding of section 2 and each open item of Appendix C has a disposition, the changed file, and the check that shows it. Tests are system simulations (`verification/env/legacy_sys`, Verilator); the line numbers of sections 2 and 3 describe the code before the change.

| Finding | Disposition | Change | Evidence |
|---|---|---|---|
| RV-001 scheduler permission | Already fixed (TBD-062); the frame engine start permission is power AND scheduler AND pause-ok | `m_canfd_top` `w_bsp_tx_permit` | `tb_sys_tt` pass (regression of 2026-12-01) |
| RV-002 wake request on the BUS clock | Fixed | `o_wake_req` = CAN-domain level; BUS copy `w_wake_bus` for the interrupt | TEST-125 case A |
| RV-003 sleep and recessive outputs | Closed by DEC-138 (silent sleep) | none in this round | `tb_sys_pwr` 75 checks, `tb_sys_pnwake` 60 checks |
| RV-004 pending work in the power decisions | Fixed: late refusal in the sleep entry; the request bits already cover the pipeline until the result | `m_canfd_pwr` | TEST-125 cases C and C2 |
| RV-005 safety stop timing | Fixed in the RTL and the requirement restated: a local retained stop in the top forces INIT for the CAN domain at once (pin recessive 2 CAN clocks after the event, with or without the BUS clock); the BUS-domain INIT follows and releases it | `m_canfd_top` `reg_local_stop`, `w_init_eff_can`; lockstep wrapper generated again; REQ-SAFE-006, SVA-030, 18.3.2 | TEST-127 |
| RV-006 time-master status | Already fixed (status bundle, DEC-160) | none | listed in DEC-171 |
| RV-007 detector traceability | Closed by DEC-162 to DEC-168 and the fault tests SYS-C-30 to SYS-C-39 | none in this round | `tb_sys_dcls` 177 checks |
| RV-008 handler rejection and `ram_flt` | Fixed | `m_canfd_top` `w_ram_fault_cause` | TEST-125 case E |
| RV-009 interrupt injection option | Fixed | `m_canfd_irq` parameter `PARA_CANFD_IRQ_INJ_EN` | TEST-126, both builds |
| RV-010 CAN permission read in the BUS domain | Fixed | new synchronizer `u_canfd_sync_bit_txperm` (CDC-018) | structural; TEST-125 |
| RV-011 BUS clock stop acknowledge | Fixed | `m_canfd_top` `w_bus_quiet`, registered acknowledge | TEST-125 case B |
| `tx_pause` without consumer | Implemented | new `m_canfd_txpause`, CDC-019, REQ-FUNC-021 | TEST-125 case F |
| R4 bus-off recovery | Fixed earlier (DEC-122) | none | `tb_sys_boff` 60 checks |
| R6 Classical CAN CRC error flag one bit late | Confirmed by simulation (6075 ns instead of 4000 ns from the ACK slot) and fixed | `m_canfd_bsp` | TEST-125 case G |
| R10 TDC with m above 2 | Fixed | `m_canfd_top` `w_tdc_ena_eff`; lockstep wrapper generated again | TEST-125 case H |
| R9 counter mirror shares logic | Fixed: the mirror has its own copy of the next-state logic; no FMEDA credit claimed (synthesis must keep the copies apart; the event inputs stay shared) | `m_canfd_eml` | `tb_sys_safev`, `tb_sys_err`, `tb_sys_boff`, `tb_sys_dcls` pass |

Checks that the new tests can fail: the tests were run against a build with the fixes undone (the wake source, the acknowledge qualification, the pause, the CRC flag position, the `ram_flt` merge, the TDC gate, the sleep late refusal). Each case failed in that build and passes in the fixed one; the CRC case printed the old distance of 6075 ns.

Limits of this closure: the system tests are simulations of the RTL; the clock-domain crossings were checked by reading the new connections (a level synchronizer each) and by a structural scan of the top that found no direct CAN-to-BUS connection (`lint/structural_checks_20261201.md`), not by a commercial CDC tool; a generic synthesis completes (115548 generic cells, no latch) but no timing, area or formal result is claimed. The full system regression after this change is recorded in section 15.5 of the specification.
