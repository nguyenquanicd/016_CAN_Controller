# BUG-506 - document change (HDS updated to match the RTL)

| Item | Value |
|---|---|
| Bug | BUG-506 (review F-22, `review/impl_2026-12-21/vlsit_impl_2026-12-21.md`) |
| Engineer decision | Update document (Nguyen Quan, 2026-12-22) |
| Document | `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` |
| HDS sections | 3 (REQ-ERR-003); 1.4 (application table, FEAT-005); 9 (data representation table, bus-off recovery count); 10.3 (waveform note WF-009); 10.8.3 (counter rule 12) |
| Other documents | DV spec and `spec/README.md` checked: they do not state the corrected fact; not changed |
| RTL baseline | ed45112 (no RTL change) |
| Date / author | 2026-12-22 / Claude for Nguyen Quan |

## RTL evidence

- `rtl/m_canfd_eml.sv:237`: `w_restart_req = reg_init_d & ~i_init` (restart on the falling edge of INIT).
- `rtl/m_canfd_eml.sv:337-340`: `if (i_init) reg_cfg_fix <= 0; else if (w_restart_req && o_bus_off && (i_bo_cnt < 128)) reg_cfg_fix <= 1;` - the bo_cnt clamp is flagged only at a bus-off restart and is kept until INIT is set again; programming bo_cnt < 128 alone sets nothing.
- `rtl/m_canfd_btl.sv:326-330`: the BTL clamp/tuple flag is driven only while `i_cfg_check` (= INIT, `m_canfd_bsp.sv:772`) is high.
- HDS DEC-112 already describes this behaviour; REQ-ERR-003 and the tables did not.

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

### 2. Section 1.4 (application table, FEAT-005)

Old text:

```text
The accepted reset value is 129; values below 128 clamp to 128 and set `cfg_fix` (DEC-074).
```

New text:

```text
The accepted reset value is 129; values below 128 clamp to 128 and set `cfg_fix` at the bus-off restart (DEC-074, DEC-112).
```

### 3. Section 9 (data representation table, bus-off recovery count)

Old text:

```text
| Direct count | Values below 128 clamp to 128 and set `cfg_fix` |
```

New text:

```text
| Direct count | Values below 128 clamp to 128; `cfg_fix` is set at the bus-off restart that uses the clamped value and stays until INIT is set again (DEC-112) |
```

### 4. Section 10.3 (waveform note WF-009)

Old text:

```text
reset value 129 adds one occurrence. Values below 128 clamp to 128 and set `cfg_fix` (DEC-074).
```

New text:

```text
reset value 129 adds one occurrence. Values below 128 clamp to 128 and set `cfg_fix` at the restart (DEC-074, DEC-112).
```

### 5. Section 10.8.3 (counter rule 12)

Old text:

```text
adds one occurrence. Values below 128 clamp to 128 and set `cfg_fix` |
```

New text:

```text
adds one occurrence. Values below 128 clamp to 128 and set `cfg_fix` at the restart, until INIT is set again (DEC-112) |
```
