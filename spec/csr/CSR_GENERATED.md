# Generated CSR block

Do not edit these files by hand (rule R-073). Change the workbook and run `vlsit_csr_generate.py generate` again (R-074).

| Item | Value |
|---|---|
| Generator | APB-CSR-Generator `CSR_Generation.py` (repository `C:\HQuan\102_MyGithub\APB-CSR-Generator`) |
| Generator commit | 7230ab2 (version 3.5). This commit reproduces the block of 2026-11-11 from the same workbook; later commits (3.6, 3.7) change the APB error and strobe logic and were not used |
| Workbook | `spec/CAN_FD_Controller_CSR.xlsx` |
| Workbook SHA-256 | 92aaba036f681de5014d778dbf80162d19047302275dbf30fd0ff73fd8da8c06 (2026-12-09, DEC-183: the version register `cfd_version` at offset 0x0 with `ver_major` [31:16] and `ver_minor` [15:0], first row of the register table; `cfd_feat0` moved to 0x008); 7b9544dc1ac4196bf547cdf6301673241ca4f67d941212b0c119dc4845dd09c6 (2026-12-06, DEC-181: text of `dar` and `retry_max` only; a regeneration gives the same RTL apart from the date line, so `rtl/csr` was not replaced; d7041486... at the generation of 2026-12-05) |
| Sheet | CSR |
| Module | m_vlsit_csr_canfd |
| Synchronizer module | m_vlsit_csr_sync (the generator calls it m_csr_sync; renamed for the m_vlsit_ prefix) |
| Generator version | 3.5 |
| PARA_ASYNCHRONOUS default | 0 (register clock = i_clk_apb) |
| Registers | 106 |
| Generated | 2026-12-09 (DEC-183: `cfd_ver.ip_ver` [15:0] at 0x008 replaced by `cfd_version` at 0x000 with `ver_major` [31:16] and `ver_minor` [15:0]; `cfd_feat0` 0x000 to 0x008); 2026-12-05 (DEC-180: fields `cfd_pn_cfg.pn_err_ign`, `cfd_tt_cfg.eecs`, `cfd_tt_cfg.l2_sel` removed) |
| Ports | 770 (checked against the workbook; 769 before DEC-183, 772 before DEC-180) |

Post-processing, the same as in the delivery of 2026-11-11 (DEC-162):

- In `m_vlsit_csr_canfd.sv` the four stride constants `LPARA_CFD_PNF_{IDM,DLC,DM0,DM1}_OFFSET_STRIDE` are renamed `..._OFF_STRIDE`.
- The file is stored with CRLF line ends.
- `m_vlsit_csr_sync.sv` is kept from 2026-11-11: the new output differs only in the date line.

Check of 2026-12-09 (DEC-183): the generation used `--author "Nguyen Hung Quan (user)"`; after this post-processing the new output (`research/csr_version_20261209/regen/`) is identical to `rtl/csr/m_vlsit_csr_canfd.sv` (line ends apart). Compared with the block of 2026-12-05 it changes the date line, the offset constants (`LPARA_CFD_VERSION_OFFSET` 0x0000, `LPARA_CFD_FEAT0_OFFSET` 0x0008), the input `i_cfd_ver_ip_ver` (now `i_cfd_version_ver_major` and `i_cfd_version_ver_minor`) and the read value and read decode of the version register. `debug.json` was replaced by the new one.

Check of 2026-12-05: after this post-processing the new output differs from the block of 2026-11-11 only in the date line and in the lines of the three removed fields (`research/txprefetch_csr_20261205/regen_new/diff_vs_old.txt`).

| File | SHA-256 |
|---|---|
| m_vlsit_csr_canfd.sv | b8fdcbe0571d33c8cf6b6fea6583efddb781aa7945e42d85f471ff4a7ee9b416 (2026-12-09; 3cf2d278... before DEC-183) |
| m_vlsit_csr_sync.sv | 665d204d8c1f35f2a72453309dc75230106d670a86b6a879114758c18d040a02 |
