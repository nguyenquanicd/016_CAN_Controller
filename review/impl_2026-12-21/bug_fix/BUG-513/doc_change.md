# BUG-513 - document change (HDS updated to match the RTL)

| Item | Value |
|---|---|
| Bug | BUG-513 (review F-55, `review/impl_2026-12-21/vlsit_impl_2026-12-21.md`) |
| Engineer decision | Update document (Nguyen Quan, 2026-12-22) |
| Document | `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` |
| HDS sections | 3 (REQ-PD-001) |
| Other documents | DV spec and `spec/README.md` checked: they do not state the corrected fact; not changed |
| RTL baseline | ed45112 (no RTL change) |
| Date / author | 2026-12-22 / Claude for Nguyen Quan |

## RTL evidence

- `constraints/m_canfd_top.sdc:3-5`: "The crossings are not in a clock group: in common STA tools an asynchronous clock group is a false path with priority over set_max_delay".
- `constraints/m_canfd_top.sdc:33-39`: EXC-001 to EXC-003 as `set_max_delay -datapath_only 10.000` both directions and `set_false_path -hold` between the clocks; no `set_clock_groups` in the file.
- HDS 17.1.1 ("no clock group") and 17.1.3 ("Clock groups are avoided on purpose") already match; REQ-PD-001 did not.

## Changes

### 1. Section 3 (REQ-PD-001)

Old text:

```text
| REQ-PD-001 | The IP shall ship an SDC with the two clocks as separate asynchronous clock groups and the exceptions of section 17.1.3;
```

New text:

```text
| REQ-PD-001 | The IP shall ship an SDC that defines the two clocks, uses no clock group and bounds every crossing by the exceptions EXC-001 to EXC-005 of section 17.1.3 (DEC-182); if a tool of the SoC needs clock groups, the integrator replaces EXC-001 to EXC-003 by an equivalent bound;
```
