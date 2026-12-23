# Fix plan - BUG-421

Review gap: no assertion of HDS 15.3 was implemented, and 17 SVA IDs were tracked by no bug. Engineer Confirmation: Fix RTL / add assertions, Nguyen Quan, 2026-12-22.

| Item | Value |
|---|---|
| Change | Simulation checkers in `verification/sva/canfd_sva_bind.sv`, bound with `bind`, outside `rtl/filelist.f`. They cover SVA-001, 002, 004, 005, 008, 009, 012, 013, 016, 017, 020, 022, 023, 024, 025, 029 and 030, plus SVA-006 of BUG-420. |
| Use | `run_system.py <tb> <abs>/verification/sva/canfd_sva_bind.sv --assert`. Option: `+define+CANFD_SVA_DMA_ENV=1`. |
| Non-vacuity | Each checker prints `SVA-COV` hit counters at the end of the simulation. |
| Known | `tb_sys_san` phase D forces the DMA request on purpose, so SVA-008 fails there by design. The file header lists the rows that are only partly covered. |
| Documents | HDS 15.3 status paragraph; DV spec section 2 and section 7; bug report B4. |

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option (D15): add the 17 properties.
Implementation note: They are in `verification/sva/canfd_sva_bind.sv`.
