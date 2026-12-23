# BUG-514 - document change (HDS updated to match the RTL)

| Item | Value |
|---|---|
| Bug | BUG-514 (review F-77, `review/impl_2026-12-21/vlsit_impl_2026-12-21.md`) |
| Engineer decision | Update document (Nguyen Quan, 2026-12-22) |
| Document | `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` |
| HDS sections | 10.13.2 (NTU) |
| Other documents | DV spec and `spec/README.md` checked: they do not state the corrected fact; not changed |
| RTL baseline | 1853791 (no RTL change) |
| Date / author | 2026-12-22 / Claude for Nguyen Quan |

## RTL evidence

- `rtl/m_canfd_tt.sv:367-368, 375-376`: `w_acc_sum = reg_ntu_acc + 8 x DenomCfg`; `w_micro_tick = (NumAct != 0) & (w_acc_sum >= NumAct)` - at most one micro tick per CAN clock, eight micro ticks per NTU, so the NTU is at least 8 CAN clocks (NumCfg >= 8 x DenomCfg).
- `rtl/m_canfd_tt.sv:751-765`: the generator runs only when `i_denom != 0` and `reg_num_act != 0`; otherwise the accumulator is cleared and no tick is given; no ratio or zero check raises `cfe`.
- The level-2 drift update accepts NumAct_new by the SDL window only (HDS 10.13.8); no 8 x DenomCfg lower limit.
- `spec/csr/debug.json:7967` (generated from the CSR workbook): "NumCfg is at least 4 times DenomCfg for level 1 and at least 8 times for level 2" - not changed here (CSR workbook out of scope).

## Changes

### 1. Section 10.13.2 (NTU)

Old text:

```text
The restrictions are NumCfg >= 4 x DenomCfg in level 1 and >= 8 x DenomCfg in level 2 (for the 3-bit fraction); the largest suitable numbers give the best accuracy.
```

New text:

```text
The generator gives at most one micro tick per CAN clock, so the NTU is at least 8 CAN clock periods: NumCfg >= 8 x DenomCfg is required in level 1 and in level 2 (a smaller ratio is not generated as programmed). The IP does not check the ratio: a smaller ratio raises no `cfe`, `denom` = 0 stops the generator (no NTU) without `cfe`, and a level-2 drift result below 8 x DenomCfg is not rejected. The largest suitable numbers give the best accuracy.
```
