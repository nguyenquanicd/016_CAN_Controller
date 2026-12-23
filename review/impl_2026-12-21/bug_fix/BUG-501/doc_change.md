# BUG-501 - document change (HDS updated to match the RTL)

| Item | Value |
|---|---|
| Bug | BUG-501 (review F-02, `review/impl_2026-12-21/vlsit_impl_2026-12-21.md`) |
| Engineer decision | Update document (Nguyen Quan, 2026-12-22) |
| Document | `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` |
| HDS sections | 3 (REQ-ERR-005); 9 (data representation table, nominal bit-time CSR fields); 9 (paragraph after the data representation table); 10.6.1 (timing check paragraph); 11.2 (software sequence, step S03); 12 (error table, ERR-011) |
| Other documents | DV spec and `spec/README.md` checked: they do not state the corrected fact; not changed |
| RTL baseline | 1853791 (no RTL change) |
| Date / author | 2026-12-22 / Claude for Nguyen Quan |

## RTL evidence

- `rtl/m_canfd_btl.sv:227-235`: `w_data_valid` checks the data total (5..385 tq), `dbrp` = `nbrp`, IPT/SJW rules and data total <= nominal total; `w_cfg_tuple_valid = w_nom_valid & ((PARA_CANFD_FD_EN == 0) | w_data_valid)`, so with FD_EN = 1 the data tuple is always checked, whatever `fdoe`.
- `rtl/m_canfd_btl.sv:326-330`: `if (i_cfg_check) reg_timing_cfg_valid <= w_cfg_tuple_valid; reg_cfg_fix_event <= w_scalar_fix | ~w_cfg_tuple_valid;` and `reg_cfg_fix_event <= 1'b0` in every other clock (line 326): the result is held, the fix flag exists only while the check runs.
- `rtl/m_canfd_bsp.sv:772`: `o_cfg_check = i_cfd_ctrl_init` (the check is driven by the frame engine with the INIT level, not by `m_canfd_pwr`).
- `rtl/m_canfd_bsp.sv:582-588, 595-603`: `w_tx_start` and `w_tx_join` require `i_timing_cfg_valid`; `rtl/m_canfd_bsp.sv:797-799`: `o_sts_init_ack = i_cfd_ctrl_init | ~i_cdc_ready_can | ~i_timing_cfg_valid | i_btl_cfg_fix_event | (state == INTEG)`.
- `rtl/m_canfd_bsp.sv:607-610`: `w_rx_sof_start` does not use `i_timing_cfg_valid` (receive path not gated).
- `rtl/m_canfd_top.sv:3360-3364` and `rtl/m_canfd_cfgfix.sv`: `cfd_sts.cfg_fix = btl cfg_fix_event | eml cfg_fix`.
- Reset values: all `cfd_nbt`/`cfd_dbt` fields 0, so dprop 0, dphs1 1 tq, dphs2 clamped to 2 tq: data total 1+0+1+2 = 4 tq < 5 (`m_canfd_btl.sv:205-220`).
- No RTL path holds the CSR bit INIT because of an illegal tuple (the INIT hardware set sources are bus-off, clock stop and safety, `m_canfd_safe.sv:226-228`).

## Changes

### 1. Section 3 (REQ-ERR-005)

Old text:

```text
| REQ-ERR-005 | Scalar timing values outside their individual legal ranges shall be clamped to the nearest legal effective value and set `cfd_sts.cfg_fix`; the CSR write itself shall not raise a bus error. A cross-field timing tuple that violates REQ-BTL-001 to REQ-BTL-005 shall keep INIT asserted and set `cfg_fix` until software corrects the tuple. |
```

New text:

```text
| REQ-ERR-005 | Scalar timing values outside their individual legal ranges shall be clamped to the nearest legal effective value and set `cfd_sts.cfg_fix` while INIT is set; the CSR write itself shall not raise a bus error. A cross-field timing tuple that violates REQ-BTL-001 to REQ-BTL-005 shall set `cfg_fix` while INIT is set and, after software clears INIT, shall keep `cfd_sts.init_ack` at 1 and prevent any transmission until software sets INIT again and corrects the tuple; the CSR bit INIT itself is not held by hardware and the receive path is not gated (10.6.1). With PARA_CANFD_FD_EN = 1 the FD data tuple is part of the check even when FD frames are not used. |
```

### 2. Section 9 (data representation table, nominal bit-time CSR fields)

Old text:

```text
Scalar out-of-range values clamp and set `cfg_fix`; cross-field violations keep INIT asserted |
```

New text:

```text
Scalar out-of-range values clamp and set `cfg_fix`; cross-field violations keep `init_ack` at 1 and block transmission (10.6.1) |
```

### 3. Section 9 (paragraph after the data representation table)

Old text:

```text
An illegal cross-field timing tuple is not repaired: INIT remains asserted and `cfg_fix` stays set until software writes a legal tuple.
```

New text:

```text
An illegal cross-field timing tuple is not repaired: `init_ack` stays 1 and no frame is transmitted, and `cfg_fix` is shown while INIT is set, until software writes a legal tuple (10.6.1).
```

### 4. Section 10.6.1 (timing check paragraph)

Old text:

```text
Before software clears INIT, the controller validates the effective timing tuple. `m_canfd_pwr` issues `i_cfg_check` to `m_canfd_btl`; on the next CAN clock, BTL registers `o_timing_cfg_valid` and pulses `o_cfg_fix_event` when a scalar value was clamped or the tuple is illegal. The power controller holds INIT until the check completes and only accepts the clear request when `o_timing_cfg_valid` is high. Out-of-range scalar fields use their nearest legal effective value and set `cfd_sts.cfg_fix`. A tuple with unequal nominal/data prescalers, invalid SJW/phase relationships, an out-of-range total bit time, or data rate below nominal is rejected: INIT remains asserted and `cfg_fix` remains set until software corrects the fields. No cross-field value is silently adjusted, and PHASE_SEG2 is never clamped to PHASE_SEG1 (DEC-061, DEC-074).
```

New text:

```text
Before software clears INIT, the controller validates the effective timing tuple. While INIT is set, `m_canfd_bsp` drives `o_cfg_check` (the INIT level) to `i_cfg_check` of `m_canfd_btl`; in every such CAN clock BTL registers `o_timing_cfg_valid` and drives `o_cfg_fix_event` high when a scalar value was clamped or the tuple is illegal. When INIT is cleared, `o_timing_cfg_valid` keeps the result of the last check and `o_cfg_fix_event` returns to 0. Out-of-range scalar fields use their nearest legal effective value and set `cfd_sts.cfg_fix`. A tuple with unequal nominal/data prescalers, invalid SJW/phase relationships, an out-of-range total bit time, or data rate below nominal is rejected. The hardware does not hold the CSR bit INIT, and software can clear it; with a rejected tuple the node stays in INIT for transmission: `cfd_sts.init_ack` stays 1 and `m_canfd_bsp` starts or joins no frame (`i_timing_cfg_valid` gates the transmit start) until software sets INIT, corrects the fields and clears INIT again. The receive path is not gated by the check (the SOF detection does not use `i_timing_cfg_valid`), so such a node can still receive with the clamped values. The BTL part of `cfd_sts.cfg_fix` is shown only while INIT is set. With PARA_CANFD_FD_EN = 1 the data tuple is always part of the check, even when FD frames are not used (`fdoe` = 0): the reset values give a data total of 4 tq (below 5) and the data prescaler must equal the nominal one, so a node that sends only Classic frames shall still program a legal data tuple. No cross-field value is silently adjusted, and PHASE_SEG2 is never clamped to PHASE_SEG1 (DEC-061, DEC-074).
```

### 5. Section 11.2 (software sequence, step S03)

Old text:

```text
scalar range clamps set `cfd_sts.cfg_fix`; a bad timing tuple keeps INIT asserted until corrected (DEC-074) |
```

New text:

```text
scalar range clamps set `cfd_sts.cfg_fix`; a bad timing tuple keeps `cfd_sts.init_ack` at 1 and blocks transmission until corrected; with PARA_CANFD_FD_EN = 1 a legal data tuple (`dbrp` = `nbrp`) is needed even for Classic-only use (10.6.1, DEC-074) |
```

### 6. Section 12 (error table, ERR-011)

Old text:

```text
an illegal tuple keeps INIT asserted and sets `cfg_fix` until software corrects it.
```

New text:

```text
an illegal tuple sets `cfg_fix` while INIT is set and keeps `init_ack` at 1 with transmission blocked until software corrects it (10.6.1).
```
