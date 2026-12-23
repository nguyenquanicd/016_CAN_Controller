# BUG-510 - document change (HDS updated to match the RTL)

| Item | Value |
|---|---|
| Bug | BUG-510 (review F-37, `review/impl_2026-12-21/vlsit_impl_2026-12-21.md`) |
| Engineer decision | Update document (Nguyen Quan, 2026-12-22) |
| Document | `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` |
| HDS sections | 3 (REQ-MSG-009); 8 (parameter table, PARA_CANFD_TRTX_EN) |
| Other documents | DV spec and `spec/README.md` checked: they do not state the corrected fact; not changed |
| RTL baseline | 1853791 (no RTL change) |
| Date / author | 2026-12-22 / Claude for Nguyen Quan |

## RTL evidence

- `rtl/m_canfd_txh.sv:594-611` (`f_data_request_vector`): `dreq[n] = req[n] & cache_valid[n] & hdr_trtx[n] & ~confirmed[n] & ~trtx_conf[n] & (PARA_CANFD_TRTX_EN == 1)` for every buffer, not only for the next candidate.
- `rtl/m_canfd_top.sv:2015, 3019`: the vector goes only to the status field `cfd_txb_dreq.data_req`; neither `m_canfd_top` nor `m_canfd_irq` uses it as an interrupt event.

## Changes

### 1. Section 3 (REQ-MSG-009)

Old text:

```text
| REQ-MSG-009 | When PARA_CANFD_TRTX_EN is 1, a Tx buffer flagged trigger-transmit shall raise a data-request event when it is the next valid candidate and its data is not confirmed.
```

New text:

```text
| REQ-MSG-009 | When PARA_CANFD_TRTX_EN is 1, a Tx buffer flagged trigger-transmit shall raise its data-request bit in `cfd_txb_dreq` (a status level per buffer, no interrupt event) while it is requested, its header is cached and its data is not confirmed (10.12.7).
```

### 2. Section 8 (parameter table, PARA_CANFD_TRTX_EN)

Old text:

```text
| PARA_CANFD_TRTX_EN | Select trigger transmit | 1 | 0, 1 | None | Adds the data-request event and confirm command |
```

New text:

```text
| PARA_CANFD_TRTX_EN | Select trigger transmit | 1 | 0, 1 | None | Adds the per-buffer data-request status bits (`cfd_txb_dreq`) and the confirm command |
```
