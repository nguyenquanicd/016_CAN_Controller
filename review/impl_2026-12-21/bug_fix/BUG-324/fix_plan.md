# BUG-324 fix plan - a trigger-cache load aborted by INIT leaves a stale RAM response

Found 2026-12-22 by the phase-B system regression of batch B3 (tb_sys_san). Root cause: see `B3_bug_report.md` BUG-324.

## Fix (smallest change)

`m_canfd_tt.sv`: one flag `reg_cache_rsp_drop` in its own block `p_ff_cache_rsp_drop`. It is set when INIT is active while a
trigger-word response is outstanding (`reg_cache_wait_rsp` without the response in this clock, or a request accepted in this clock),
and cleared when the response arrives. While it is set, `o_tt_ram_rsp_ready_can` is high (the response is accepted and dropped) and
`o_tt_ram_req_can` is low (the next load waits). No change to CDC-014.

## Decision

Engineer Confirmation Fix RTL, Nguyen Quan, 2026-12-22, per session goal 'auto fix bugs with less RTL changes' (relayed by the
coordinator). Alternative not taken: flush CDC-014 on INIT (larger change, two clock domains).

## Verification

Before: `BUG-324_before_1` tb_sys_san FAIL (B3 RTL without the fix; N2 cache shifted, cfe, INIT, phase D fails); probe on 1853791
shows the shifted list (`probe_before_cache_shift_1853791.log`). After: tb_sys_san and the TT system and unit tests, see runs.json.
