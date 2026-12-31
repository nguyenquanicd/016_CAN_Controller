# BUG-508 - document change (HDS updated to match the RTL)

| Item | Value |
|---|---|
| Bug | BUG-508 (review F-24, `review/impl_2026-12-21/vlsit_impl_2026-12-21.md`) |
| Engineer decision | Update document (Nguyen Quan, 2026-12-22) |
| Document | `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` |
| HDS sections | 3 (REQ-PN-002); 10.15.5 (wake-up source table, bus activity); 11.2 (software sequence, step S15) |
| Other documents | DV spec and `spec/README.md` checked: they do not state the corrected fact; not changed |
| RTL baseline | ed45112 (no RTL change) |
| Date / author | 2026-12-22 / Claude for Nguyen Quan |

## RTL evidence

- `rtl/m_canfd_wake.sv:63-85`: the bus detector counts dominant CAN clocks when `i_wake_bus_en` is set; no `pn_on` input.
- `rtl/m_canfd_pwr.sv:125-128`: `w_wake_bus_ev = i_wake_bus_event & w_wake_listen` (SLEEP_PEND or SLEEP); nothing gates it with `pn_on`.
- `rtl/m_canfd_top.sv:3367-3370` (u_wake): `.i_wake_bus_en (w_cfg_can[118])` (the `wake_bus` configuration bit only).

## Changes

### 1. Section 3 (REQ-PN-002)

Old text:

```text
| REQ-PN-002 | A dominant bit on the bus during the sleep state shall raise the wake-up request when partial networking is not enabled. |
```

New text:

```text
| REQ-PN-002 | When `cfd_wake.wake_bus` is set, a dominant level on the bus of the `wup_len` length during the sleep state shall raise the wake-up request. The IP does not disable this source when partial networking is enabled (`pn_on` = 1): software that uses partial networking shall keep `wake_bus` = 0, otherwise any dominant level wakes the node. |
```

### 2. Section 10.15.5 (wake-up source table, bus activity)

Old text:

```text
| Bus activity | A dominant level of at least `wup_len` x 8 CAN clock periods when `wake_bus` is set and the partial networking is not used (0 = any dominant sample point) |
```

New text:

```text
| Bus activity | A dominant level of at least `wup_len` x 8 CAN clock periods when `wake_bus` is set (0 = any dominant sample point); `pn_on` does not disable this source, so software keeps `wake_bus` = 0 when it uses the partial networking |
```

### 3. Section 11.2 (software sequence, step S15)

Old text:

```text
`cfd_wake.wake_bus` is write-protected: it is set beforehand in the configuration window (INIT = 1, CCE = 1), not in this step |
```

New text:

```text
`cfd_wake.wake_bus` is write-protected: it is set beforehand in the configuration window (INIT = 1, CCE = 1), not in this step; keep `wake_bus` = 0 with partial networking, because `pn_on` does not disable the bus-activity wake-up (REQ-PN-002) |
```
