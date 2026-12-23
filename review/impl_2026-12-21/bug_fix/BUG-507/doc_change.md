# BUG-507 - document change (HDS updated to match the RTL)

| Item | Value |
|---|---|
| Bug | BUG-507 (review F-23, `review/impl_2026-12-21/vlsit_impl_2026-12-21.md`) |
| Engineer decision | Update document (Nguyen Quan, 2026-12-22) |
| Document | `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` |
| HDS sections | 3 (REQ-ERR-003); 3 (REQ-PWR-001); 10.1 (mode table, INIT); 10.1 (mode table, error states); 10.2 (OP-008); 10.15.4; 11.2 (software sequence, step S14) |
| Other documents | DV spec and `spec/README.md` checked: they do not state the corrected fact; not changed |
| RTL baseline | 1853791 (no RTL change) |
| Date / author | 2026-12-22 / Claude for Nguyen Quan |

## RTL evidence

- `rtl/m_canfd_safe.sv:226-228`: `o_init_set_bus = ... | (i_init_bo_event_bus & i_init_bo_en_bus) | (i_init_stp_event_bus & i_init_stp_en_bus)` - INIT is set on bus-off / clock stop only when the enable is 1.
- `rtl/csr/m_vlsit_csr_canfd.sv:2635-2636`: `init_stp_en` and `init_bo_en` reset to 1.
- `rtl/m_canfd_pwr.sv:298-300`: both clock-stop acknowledges need `i_init`, so with `init_stp_en` = 0 no acknowledge is given until software sets INIT.
- `rtl/m_canfd_eml.sv:237`: the bus-off restart is the falling edge of INIT, so with `init_bo_en` = 0 software must set and then clear INIT.
- `rtl/m_canfd_wprot.sv:230-235` with `rtl/m_canfd_top.sv:1212`: while `i_clk_stop_req` is high a write to `cfd_ctrl` has bit 0 (INIT) forced to 1, i.e. a write cannot clear INIT (a write may still set it).

## Changes

### 1. Section 3 (REQ-ERR-003)

Old text:

```text
| REQ-ERR-003 | On bus-off the IP shall set INIT and stop bus activity. Recovery shall start only after software requests normal operation and shall not complete before 128 occurrences of the 11-consecutive-recessive-bit idle condition. `cfd_bo_cfg.bo_cnt` shall accept effective values 128 to 255, clamp smaller programmed values to 128 and set `cfd_sts.cfg_fix`; its reset value is 129. When recovery completes, both error counters shall be set to zero. |
```

New text:

```text
| REQ-ERR-003 | On bus-off the IP shall stop bus activity and, when `cfd_ctrl.init_bo_en` = 1 (reset value), set INIT; with `init_bo_en` = 0 INIT is not set by hardware and software shall set INIT before it clears it. Recovery shall start only after software requests normal operation (the falling edge of INIT) and shall not complete before 128 occurrences of the 11-consecutive-recessive-bit idle condition. `cfd_bo_cfg.bo_cnt` shall accept effective values 128 to 255 and clamp smaller programmed values to 128; its reset value is 129. `cfd_sts.cfg_fix` reports the clamp from the bus-off restart that uses a value below 128 until INIT is set again (DEC-112); programming the value alone does not set it. When recovery completes, both error counters shall be set to zero. |
```

(This change is shared by BUG-506, BUG-507.)

### 2. Section 3 (REQ-PWR-001)

Old text:

```text
| REQ-PWR-001 | On a clock stop request the IP shall complete the pending transmissions, wait for the bus idle, set INIT and acknowledge with the clock stop acknowledge; register writes to INIT shall have no effect until the request is withdrawn. |
```

New text:

```text
| REQ-PWR-001 | On a clock stop request the IP shall complete the pending transmissions, wait for the bus idle, set INIT when `cfd_ctrl.init_stp_en` = 1 (reset value) and acknowledge with the clock stop acknowledge; with `init_stp_en` = 0 INIT is not set by hardware and the acknowledge is given only after software sets INIT. While the request is held, a register write shall not clear INIT. |
```

### 3. Section 10.1 (mode table, INIT)

Old text:

```text
| INIT | Reset exit, bus-off, clock stop, sleep,
```

New text:

```text
| INIT | Reset exit, bus-off (`init_bo_en` = 1), clock stop (`init_stp_en` = 1), sleep,
```

### 4. Section 10.1 (mode table, error states)

Old text:

```text
suspend transmission change with the state; bus-off forces INIT |
```

New text:

```text
suspend transmission change with the state; bus-off sets INIT when `init_bo_en` = 1 |
```

### 5. Section 10.2 (OP-008)

Old text:

```text
| OP-008 | Sleep or clock stop request | Finish the frame, set INIT, drive
```

New text:

```text
| OP-008 | Sleep or clock stop request | Finish the frame, set INIT (clock stop with `init_stp_en` = 1), drive
```

### 6. Section 10.15.4

Old text:

```text
the IP completes the pending transmissions, waits for the bus idle and sets INIT; then it gives **two acknowledges**:
```

New text:

```text
the IP completes the pending transmissions, waits for the bus idle and sets INIT when `cfd_ctrl.init_stp_en` = 1 (reset value; with 0 the acknowledges wait until software sets INIT); then it gives **two acknowledges**:
```

### 7. Section 11.2 (software sequence, step S14)

Old text:

```text
| The hardware has set INIT; software checks
```

New text:

```text
| The hardware has set INIT when `cfd_ctrl.init_bo_en` = 1 (reset value; with 0 software sets INIT first, because the restart is the clearing of INIT); software checks
```
