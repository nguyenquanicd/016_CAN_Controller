# BUG-503 - document change (HDS updated to match the RTL)

| Item | Value |
|---|---|
| Bug | BUG-503 (review F-09, `review/impl_2026-12-21/vlsit_impl_2026-12-21.md`) |
| Engineer decision | Update document (Nguyen Quan, 2026-12-22) |
| Document | `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` |
| HDS sections | 13 (PERF-003); 10.12.2 (step 2) |
| Other documents | DV spec and `spec/README.md` checked: they do not state the corrected fact; not changed |
| RTL baseline | 1853791 (no RTL change) |
| Date / author | 2026-12-22 / Claude for Nguyen Quan |

## RTL evidence

- `rtl/m_canfd_txh.sv:381-393, 641-648`: `f_first_uncached_request` finds the lowest requested buffer whose header is not cached.
- `rtl/m_canfd_txh.sv:1096-1101`: in `ENUM_STATE_IDLE` the priority vector is `{srst, tt expiry, tt pending expiry, w_cancel_scan_valid, w_req_scan_valid, (w_selected_valid & w_tx_gate)}`: an uncached request (header cache fill, two header words) is served before any candidate is selected, so N simultaneous requests cost N cache fills before the first fetch.
- HDS 10.12.2 already gives `2 x (2 + W)` clocks per cache fill; PERF-003 did not include it.

## Changes

### 1. Section 13 (PERF-003)

Old text:

```text
| PERF-003 | Tx start latency: request set to SOF on an idle bus | Scan 33 BUS clocks at most plus the element words plus 3 CAN clocks plus the wait for the next bit boundary | No RAM wait state | Simulation | Goal |
```

New text:

```text
| PERF-003 | Tx start latency: request set to SOF on an idle bus | Key-cache fill of the requested buffers that are not yet cached, `N x 2 x (2 + W)` BUS clocks for N such buffers requested at the same time (10.12.2), plus the scan of 33 BUS clocks at most, plus the element words, plus 3 CAN clocks, plus the wait for the next bit boundary | No RAM wait state (W = 0) unless stated | Simulation; no measured result recorded yet | Goal |
```

### 2. Section 10.12.2 (step 2)

Old text:

```text
Otherwise, the handler reads header words 0 and 1 into the cache entry (2 words, `2 x (2 + W)` clocks); then the entry is **valid**. A buffer whose request is set but whose entry is not yet valid is not a candidate.
```

New text:

```text
Otherwise, the handler reads header words 0 and 1 into the cache entry (2 words, `2 x (2 + W)` clocks); then the entry is **valid**. A buffer whose request is set but whose entry is not yet valid is not a candidate. In the idle state the handler serves an uncached request before it selects a candidate, so N buffers requested at the same time (for example after INIT) add `N x 2 x (2 + W)` clocks before the first selection (PERF-003).
```
