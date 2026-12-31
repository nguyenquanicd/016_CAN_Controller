# Generated CSR block

Do not edit these files by hand (rule R-073). Change the workbook and run `vlsit_csr_generate.py generate` again (R-074).

| Item | Value |
|---|---|
| Generator | APB-CSR-Generator `CSR_Generation.py` (repository `../APB-CSR-Generator`) |
| Generator commit | 7230ab2 (version 3.5) with the local patch `spec/csr/CSR_Generation_7230ab2_w1cs.patch` (2026-12-22, B4: new access type `w1cs`, see below). This commit reproduces the block of 2026-11-11 from the same workbook; later commits (3.6, 3.7) change the APB error and strobe logic and were not used |
| Workbook | `spec/CAN_FD_Controller_CSR.xlsx` |
| Workbook SHA-256 | 494182161c360011e5a895b648e19ded9fa710c022c88a9b80260e0ecfaeec02 (2026-12-31, only descriptions of `free`, `pidx`, `per`, `tdcf` and `rec` changed, the generated block is the same); 6f1916ff8c157b5a2a887d69b98f27d550c358fe7aa33bc503dfc1a39bd4023c (2026-12-28, access `w1s` of BUG-632: see below); 4d7223115fd89b6fe1771fbb1719239aad8a3ec8c43cb828d47c61b35519f381 (2026-12-23, BUG-615 text: see below); 532387fe64bf589b5e9a4350e8a86afa9141afcae5211936291661806c6eaf65 (2026-12-22, bug fixes of batch B4: see below); 92aaba036f681de5014d778dbf80162d19047302275dbf30fd0ff73fd8da8c06 (2026-12-09, DEC-183: the version register `cfd_version` at offset 0x0 with `ver_major` [31:16] and `ver_minor` [15:0], first row of the register table; `cfd_feat0` moved to 0x008); 7b9544dc1ac4196bf547cdf6301673241ca4f67d941212b0c119dc4845dd09c6 (2026-12-06, DEC-181: text of `dar` and `retry_max` only; a regeneration gives the same RTL apart from the date line, so `rtl/csr` was not replaced; d7041486... at the generation of 2026-12-05) |
| Sheet | CSR |
| Module | m_vlsit_csr_canfd |
| Synchronizer module | m_vlsit_csr_sync (the generator calls it m_csr_sync; renamed for the m_vlsit_ prefix) |
| Generator version | 3.5 |
| PARA_ASYNCHRONOUS default | 0 (register clock = i_clk_apb) |
| Registers | 106 |
| Generated | 2026-12-28 (BUG-632, see below); 2026-12-22 (bug fixes B4, see below); 2026-12-09 (DEC-183: `cfd_ver.ip_ver` [15:0] at 0x008 replaced by `cfd_version` at 0x000 with `ver_major` [31:16] and `ver_minor` [15:0]; `cfd_feat0` 0x000 to 0x008); 2026-12-05 (DEC-180: fields `cfd_pn_cfg.pn_err_ign`, `cfd_tt_cfg.eecs`, `cfd_tt_cfg.l2_sel` removed) |
| Ports | 770 (2026-12-22: unchanged count, the `i_hw_wdata_`/`i_hw_we_` pairs of the five w1cs fields became `i_hw_set_`/`i_hw_clr_`; checked against the workbook; 769 before DEC-183, 772 before DEC-180) |

Post-processing, the same as in the delivery of 2026-11-11 (DEC-162):

- In `m_vlsit_csr_canfd.sv` the four stride constants `LPARA_CFD_PNF_{IDM,DLC,DM0,DM1}_OFFSET_STRIDE` are renamed `..._OFF_STRIDE`.
- The file is stored with CRLF line ends.
- `m_vlsit_csr_sync.sv` is kept from 2026-11-11: the new output differs only in the date line.

Check of 2026-12-09 (DEC-183): the generation used `--author "Nguyen Hung Quan (user)"`; after this post-processing the new output (`research/csr_version_20261209/regen/`) is identical to `rtl/csr/m_vlsit_csr_canfd.sv` (line ends apart). Compared with the block of 2026-12-05 it changes the date line, the offset constants (`LPARA_CFD_VERSION_OFFSET` 0x0000, `LPARA_CFD_FEAT0_OFFSET` 0x0008), the input `i_cfd_ver_ip_ver` (now `i_cfd_version_ver_major` and `i_cfd_version_ver_minor`) and the read value and read decode of the version register. `debug.json` was replaced by the new one.

Check of 2026-12-05: after this post-processing the new output differs from the block of 2026-11-11 only in the date line and in the lines of the three removed fields (`research/txprefetch_csr_20261205/regen_new/diff_vs_old.txt`).

Regeneration of 2026-12-22 (bug fixes of batch B4, impl review 2026-12-21; engineer approval Nguyen Quan 2026-12-22):

- Workbook changes, one combined edit (also mirrored in `spec/regs_canfd.json`):
  - `cfd_rxb_nd0.newd`, `cfd_rxb_nd1.newd`, `cfd_txb_done.done`, `cfd_txb_cdone.cdn` and `cfd_txb_fail.fail` use the new access `w1cs` (BUG-209, BUG-219). This is write 1 to clear plus a per-bit hardware set and a hardware clear of the whole field: next = (value & ~written ones & ~clear) | set, so a hardware set wins in the same clock.
  - `cfd_tt_mtx.rdlc` resets to 0x4, and the register to 0x00000400 (BUG-321).
  - Description changes:
    - `cfd_tt_turn.numcfg`: the limit is NumCfg >= 8 x DenomCfg in both levels (BUG-514).
    - `cfd_lec.lec` and `cfd_lec.dlec`: direction of the bit0/bit1 errors (BUG-612).
    - `cfd_sts.cfg_fix`: held while the tuple is invalid; filter list sizes above the limit (BUG-117, BUG-410).
    - `cfd_ctrl.init_stp_en` and `cfd_ctrl.init_bo_en`: written only while INIT = 1 and CCE = 1 (BUG-417). These two fields are now also in `spec/regs_canfd.json`.
- The generator 7230ab2 has no type with a per-bit hardware set. The patch `CSR_Generation_7230ab2_w1cs.patch` adds the type `w1cs` to `CSR_Generation.py`: ports `i_hw_set_<reg>_<field>` (field width) and `i_hw_clr_<reg>_<field>` (1 bit); not supported for parameterized registers. The generation used a patched copy of the wrapper `vlsit_csr_generate.py` that accepts `w1cs`, with `--project "CAN FD Controller" --author "Nguyen Hung Quan (user)"`, and the same post-processing as above.
- Check: with the unpatched generator, the old workbook gives `m_vlsit_csr_canfd.sv` unchanged, apart from the date line. Compared with the block of 2026-12-09, the new output changes only:
  - the date line;
  - the ten ports and the next-value lines of the five w1cs fields;
  - the reset value of `reg_cfd_tt_mtx_rdlc`.
- `debug.json` was replaced by the new one. `m_vlsit_csr_sync.sv` is unchanged.
- 2026-12-23 (BUG-615/616, found by COV-B), text only:
  - `cfd_tt_tmark.tm_src` values now read "0x0 local time; 0x1 cycle time; 0x2 global time (level 2); 0x3 reserved (local time)" (0 and 1 were swapped; RTL and DEC-159 use this encoding).
  - `cfd_tt_clk.sws` kept as "0x0 off; 0x1 local; 0x2 cycle; 0x3 global" (BUG-616 is an RTL fix in `m_canfd_tt.sv`, batch B6).
  - Regenerated with the same generator: `m_vlsit_csr_canfd.sv` and `m_vlsit_csr_sync.sv` are unchanged apart from the date line, so the delivered RTL was kept; `debug.json` was replaced.
- 2026-12-23 (BUG-617, found by COV-C), text only: `spec/regs_canfd.json` brought in line with the workbook: `cfd_ctrl.init` type `rwi` (was `rw`) and `cfd_pn_cfg.pnf_upd` [2] added (`cfd_ctrl.init_bo_en` [19] and `init_stp_en` [20] were added with the B4 edit). `gen_csr_table.py --compare spec/regs_canfd.json spec/csr/debug.json` reports 0 differences.
- 2026-12-23 (lint cleanup, impl review 2026-12-21): the generator patch now also removes the causes of the lint warnings of the block; the workbook is unchanged.
  - `w_rd_ack_fall` and `reg_rdata_bus` are declared only in the asynchronous branch.
  - The unused PPROT bits are read by the named net `w_unused_pprot`.
  - Parameterized registers use a per-copy read array `w_<reg>_rd` with the generate blocks `gen_built` and `gen_absent` in place of an index that can be out of range.
  - A comment is written before each statement group, and `LPARA_BYTE_W` and `LPARA_DATA_W` replace the literals 8 and 32.
  - Check: sequential equivalence with the block of 2026-12-22 is proven (yosys) for the default, `PARA_ASYNCHRONOUS = 1` and the partial-network counts 1 and 8.
- 2026-12-28 (BUG-632, external bug list of 2026-12-28):
  - `cfd_txb_req.req`, `cfd_txb_cancel.creq` and `cfd_txb_trtx.conf` use the new access `w1s`: a written 1 sets the bit, a written 0 changes nothing, the hardware update of the other bits in the same clock is kept. Before (`rwi`) a write replaced the whole word.
  - The generator patch adds the type `w1s` with the same ports as `rwi` (`i_hw_wdata_`, `i_hw_we_`); it is not supported for parameterized registers.
  - Descriptions of `cfd_ctrl.init`, `cfd_ctrl.sleep_req`, `cfd_sts.init_ack` and `cfd_sts.cfg_fix` follow BUG-634 to BUG-637.
  - Compared with the block of 2026-12-23 the output changes only the date line and the next-value lines of the three fields. `m_vlsit_csr_sync.sv` is unchanged; `debug.json` was replaced.

| File | SHA-256 |
|---|---|
| m_vlsit_csr_canfd.sv | 41b802ae06dfea7180788e6be723cf9e3b09fa9d1dad025f49daab2b3d0ebb4c (2026-12-28, `w1s`), 5afd3ce38c4c9d99d78879e49f6ac15647853242e289be76787a5ab2e09ddba3 (2026-12-23, lint cleanup; 6246a480... on 2026-12-22; b8fdcbe0... on 2026-12-09; 3cf2d278... before DEC-183) |
| m_vlsit_csr_sync.sv | 665d204d8c1f35f2a72453309dc75230106d670a86b6a879114758c18d040a02 |
