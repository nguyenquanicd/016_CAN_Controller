| Mechanism | Parameter | Elaboration | Hardware that exists only when the parameter is 1 (named instances, generate blocks, variables) |
|---|---|---|---|
| SM-01 | `PARA_CANFD_SAF_RAM_EN` | pass | no named hardware (event or enable gating only) |
| SM-02 | `PARA_CANFD_SAF_WDT_EN` | pass | no named hardware (event or enable gating only) |
| SM-03 | `PARA_CANFD_SAF_REG_EN` | pass | `gen_regpar`, `u_regpar` |
| SM-04 | `PARA_CANFD_SAF_LOCK_EN` | pass | no named hardware (event or enable gating only) |
| SM-05 | `PARA_CANFD_SAF_CLK_EN` | pass | `gen_clkmon`, `u_clkmon`, `u_sync_gray` |
| SM-06 | `PARA_CANFD_SAF_CNT_EN` | pass | `gen_safety_cnt` |
| SM-07 | `PARA_CANFD_SAF_FSM_EN` | pass | `gen_fsm_dup` |
| SM-08 | `PARA_CANFD_SAF_E2E_EN` | pass | `gen_e2e_hold`, `gen_e2e_req`, `gen_e2e_rx`, `gen_e2e_tx_dst`, `gen_e2e_tx_src`, `u_e2e_sig_hold`, `u_e2e_sig_req`, `u_e2e_sig_rx` ... (11 in all) |
| SM-12 | `PARA_CANFD_SAF_TXC_EN` | pass | `gen_txc_par` |
| SM-13 | `PARA_CANFD_SAF_TRG_EN` | pass | `gen_trg_par` |
| SM-14 | `PARA_CANFD_SAF_DMA_EN` | pass | `gen_dma_wdt` |
| SM-15 | `PARA_CANFD_SAF_DUP_EN` | pass | `gen_dcls`, `gen_rx_presync`, `u_dcls`, `u_dly_in`, `u_dly_out`, `u_shadow_bsp`, `u_shadow_btl`, `u_shadow_eml` ... (9 in all) |
| SM-16 | `PARA_CANFD_SAF_SAN_EN` | pass | `gen_apbchk`, `gen_dma_san`, `gen_trg_san`, `u_apbchk` |
| INJ | `PARA_CANFD_SAF_INJ_EN` | pass | no named hardware (event or enable gating only) |
