# BUG-511 - document change (HDS updated to match the RTL)

| Item | Value |
|---|---|
| Bug | BUG-511 (review F-44, `review/impl_2026-12-21/vlsit_impl_2026-12-21.md`) |
| Engineer decision | Update document (Nguyen Quan, 2026-12-22) |
| Document | `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` |
| HDS sections | 10.12.5 (result-to-next-frame budget); 10.12.5 (budget example) |
| Other documents | DV spec and `spec/README.md` checked: they do not state the corrected fact; not changed |
| RTL baseline | 1853791 (no RTL change) |
| Date / author | 2026-12-22 / Claude for Nguyen Quan |

## RTL evidence

- `rtl/m_canfd_txh.sv:1433-1459`: after a successful frame with EFC (`reg_active_header1[23]`) and `PARA_CANFD_TXEVT_EN` = 1 and event space, the handler goes to `EVT_W0_REQ`, not to IDLE.
- `rtl/m_canfd_txh.sv:1547-1592`: three words `EVT_W0/W1/W2` (REQ then WAIT for `i_tx_ram_ack`) are written before `reg_state <= ENUM_STATE_IDLE`; the scan for the next frame starts only in IDLE. Per word about 3 + W clocks (the Tx request is driven in the REQ state, DEC-125).

## Changes

### 1. Section 10.12.5 (result-to-next-frame budget)

Old text:

```text
The time `n_buf + words x (2 + W) + 12` clocks must fit in the three intermission bits for the next frame to start at the first possible SOF
```

New text:

```text
The time `n_buf + words x (2 + W) + 12` clocks, plus `3 x (3 + W)` clocks for the three Tx event words when the sent frame has EFC set and the event is written (`PARA_CANFD_TXEVT_EN` = 1; the handler writes them before it returns to idle and scans), must fit in the three intermission bits for the next frame to start at the first possible SOF
```

### 2. Section 10.12.5 (budget example)

Old text:

```text
With 32 buffers, 18 words and W = 3 the need is 134 BUS clocks; at 1 Mbit/s the three bits are 300 clocks at 100 MHz (margin 166), 150 at 50 MHz (margin 16), 75 at 25 MHz (not enough). The model computes these numbers.
```

New text:

```text
With 32 buffers, 18 words and W = 3 the need is 134 BUS clocks; at 1 Mbit/s the three bits are 300 clocks at 100 MHz (margin 166), 150 at 50 MHz (margin 16), 75 at 25 MHz (not enough). The model computes these numbers. After a frame with EFC set the event words add 18 clocks at W = 3 (152 in all): the margin is 148 at 100 MHz and the budget is not met at 50 MHz.
```
