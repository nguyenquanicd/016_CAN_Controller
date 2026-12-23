# BUG-512 - document change (HDS updated to match the RTL)

| Item | Value |
|---|---|
| Bug | BUG-512 (review F-50, `review/impl_2026-12-21/vlsit_impl_2026-12-21.md`) |
| Engineer decision | Update document (Nguyen Quan, 2026-12-22) |
| Document | `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` |
| HDS sections | 8 (parameter table, new row PARA_CANFD_TXH_PIPE_STAGES); 8 (illegal combinations, REQ-PARAM-002) |
| Other documents | DV spec and `spec/README.md` checked: they do not state the corrected fact; not changed |
| RTL baseline | 1853791 (no RTL change) |
| Date / author | 2026-12-22 / Claude for Nguyen Quan |

## RTL evidence

- `rtl/m_canfd_top.sv:115-118` and `rtl/m_canfd_txh.sv:45-48`: public parameter `PARA_CANFD_TXH_PIPE_STAGES`, values 0, 1, 2, default 0, unit BUS clock cycle.
- `rtl/m_canfd_txh.sv:678-750`: `gen_pipe_none` (0, combinational selection), `gen_pipe` (1 or 2: registered winner, for 2 also registered FIFO head; a result is admitted only while `reg_win_sig == w_signature`), `gen_pipe_invalid` (> 2: `w_normal_candidate = '0`, no normal candidate).
- No `$error` in `rtl/` (review F-47 / BUG-411 adds the elaboration checks).
- Logic depth: generic synthesis full 259 vs full_pipe2 147 levels (HDS DEC-178, VLSIT_CAN_FD_CONTROLLER_SYN.md section 7).

## Changes

### 1. Section 8 (parameter table, new row PARA_CANFD_TXH_PIPE_STAGES)

Old text:

```text
| PARA_CANFD_TXBUF_MAX | Maximum number of Tx buffers | 32 | 1 to 32 | None | Size of the request, cancel and status arrays |
```

New text:

```text
| PARA_CANFD_TXBUF_MAX | Maximum number of Tx buffers | 32 | 1 to 32 | None | Size of the request, cancel and status arrays |
| PARA_CANFD_TXH_PIPE_STAGES | Register boundaries of the normal (non-TT) Tx candidate selection of `m_canfd_txh`, in BUS clock cycles | 0 | 0, 1, 2 | Above 2 is illegal; the RTL has no elaboration check yet (REQ-PARAM-002) and a value above 2 builds a Tx handler that never selects a normal candidate (generate branch `gen_pipe_invalid`) | 0: the winner is selected combinationally in the idle state; 1: the winner is registered; 2: the FIFO head and the winner are registered. A registered result is used only while the request and configuration signature it was computed from is unchanged, otherwise the selection restarts; each stage adds one BUS clock to the selection and shortens its logic depth |
```

### 2. Section 8 (illegal combinations, REQ-PARAM-002)

Old text:

```text
PARA_CANFD_TXBUF_MAX outside 1 to 32;
```

New text:

```text
PARA_CANFD_TXBUF_MAX outside 1 to 32; PARA_CANFD_TXH_PIPE_STAGES above 2;
```

## Follow-up of batch B4 (2026-12-22)

The parameter row of `PARA_CANFD_TXH_PIPE_STAGES` (HDS section 8) said "the RTL has no elaboration check yet". The `$error` check exists in the generate branch `gen_pipe_invalid` of `m_canfd_txh` (B2 BUG-215; message "REQ-PARAM-002: PARA_CANFD_TXH_PIPE_STAGES must be 0, 1 or 2"), so B4 changed the row to: "Above 2 is illegal: the elaboration stops with `$error` in the generate branch `gen_pipe_invalid` of `m_canfd_txh` (REQ-PARAM-002; BUG-512, updated 2026-12-22 by batch B4)".

Evidence: `check_b4_structural.py elab_illegal` PASS on the B4 worktree (2026-12-22). The illegal value TXH_PIPE_STAGES = 3 stops slang with an error that names the parameter.
