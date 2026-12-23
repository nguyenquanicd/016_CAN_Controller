# BUG-505 - document change (HDS updated to match the RTL)

| Item | Value |
|---|---|
| Bug | BUG-505 (review F-14, `review/impl_2026-12-21/vlsit_impl_2026-12-21.md`) |
| Engineer decision | Update document (Nguyen Quan, 2026-12-22) |
| Document | `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` |
| HDS sections | 10.7.3 (example 2); 14.2.4 (stuffing/destuffing port table) |
| Other documents | DV spec and `spec/README.md` checked: they do not state the corrected fact; not changed |
| RTL baseline | 1853791 (no RTL change) |
| Date / author | 2026-12-22 / Claude for Nguyen Quan |

## RTL evidence

- `rtl/m_canfd_stuf.sv:109-112`: at a fixed slot, a sample equal to the previous wire bit (or with no previous bit) sets `o_rx_fixed_err`, not `o_rx_stuff_err`; `o_rx_stuff_err` is only for the dynamic stuff rule (lines 113-116).
- `rtl/m_canfd_bsp.sv:935-941`: `w_rx_fixed_err` is part of `w_form_err` (form error).
- HDS ERR-002 / ERR-003 and the form-error row of 10.8.1 already state the form error; example 2 of 10.7.3 and the port table of 14.2.4 (which omitted `o_rx_fixed_err`, an output of `m_canfd_stuf.sv:52`) did not.

## Changes

### 1. Section 10.7.3 (example 2)

Old text:

```text
2. At an ISO FD fixed-stuff slot after a recessive wire bit, the transmitter emits dominant. A receiver that samples recessive at the same slot pulses `o_rx_stuff_err`; the fixed bit is not delivered as a field bit.
```

New text:

```text
2. At an ISO FD fixed-stuff slot after a recessive wire bit, the transmitter emits dominant. A receiver that samples recessive at the same slot (equal to its predecessor) pulses `o_rx_fixed_err`, which `m_canfd_bsp` reports as a form error, not a stuff error (ERR-002, ERR-003); the fixed bit is not delivered as a field bit.
```

### 2. Section 14.2.4 (stuffing/destuffing port table)

Old text:

```text
| `o_rx_stuff_err` | Output | 1 | Pulse on an invalid dynamic or fixed stuff bit |
```

New text:

```text
| `o_rx_stuff_err` | Output | 1 | Pulse on an invalid dynamic stuff bit (the sixth equal bit) |
| `o_rx_fixed_err` | Output | 1 | Pulse on an ISO FD fixed stuff bit equal to its predecessor; `m_canfd_bsp` reports it as a form error |
```
