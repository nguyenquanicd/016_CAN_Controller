# BUG-502 - document change (HDS updated to match the RTL)

| Item | Value |
|---|---|
| Bug | BUG-502 (review F-06, `review/impl_2026-12-21/vlsit_impl_2026-12-21.md`) |
| Engineer decision | Update document (Nguyen Quan, 2026-12-22) |
| Document | `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` |
| HDS sections | 9 (data representation table, timeout counter) |
| Other documents | DV spec and `spec/README.md` checked: they do not state the corrected fact; not changed |
| RTL baseline | 1853791 (no RTL change) |
| Date / author | 2026-12-22 / Claude for Nguyen Quan |

## RTL evidence

- `rtl/m_canfd_ts.sv:143-180` (`p_ff_timeout`): the 16-bit counter is decremented by 1 in every `i_clk_bus` clock (`reg_tout_count <= reg_tout_count - 16'd1`); no prescaler input or counter exists.
- CSR `cfd_tout_cfg` has only `tout_on`, `tout_sel`, `tout_per` (HDS 11.3 row `cfd_tout_cfg.tout_on, tout_sel, tout_per`).

## Changes

### 1. Section 9 (data representation table, timeout counter)

Old text:

```text
| Timeout counter | 16 | Counts down in BUS clocks divided by the timeout prescaler; zero raises the flag |
```

New text:

```text
| Timeout counter | 16 | Counts down by one per BUS clock (there is no timeout prescaler); zero raises the flag |
```
