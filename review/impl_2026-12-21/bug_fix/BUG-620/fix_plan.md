# BUG-620 fix plan

- Root cause: `rtl/m_canfd_tt.sv` kept NumAct, the drift candidate and SDL in 17 bits and rejected every quotient above 131071 (`w_div_quotient_nxt[32:17] == 0`), although NumCfg + SDL can reach 131071 + 4096.
- Change: NumAct, candidate, distance and SDL 18 bits; product, dividend and quotient path 34 bits; `LPARA_DRIFT_DIV_CYCLES` 34. No port, register or parameter change.
- Side effects: `qcs` returns one CAN clock later after a reference message. With `PARA_CANFD_TT_L2_EN` = 0 the level-1 time unit is unchanged (NumAct = NumCfg).
- Whole requirement (REQ-TT-012): the SDL limit, `gte`, `dis`, `qcs`, `qgtp` and the half-step filter are checked by b6x_tt_drift, b6x_tt_drift_max and tb_sys_ttl2.
- Similar code: the NTU accumulator (`w_acc_sum`, 19 bits) holds NumAct + 8 x DenomCfg; NumCfg stays 17 bits (register range). No other instance.
- Testcases: b6x_tt_drift_max (before FAIL, after PASS), b6x_tt_drift, tb_sys_ttl2, tb_sys_tt.
- Approval: applied under the session goal "auto fix bugs with less RTL changes" (2026-12-24); not approved individually.
