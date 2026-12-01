| Part | Synchronizer instances inside | Result |
|---|---|---|
| `u_btl` | none | pass |
| `u_tdc` | none | pass |
| `u_bsp` | none | pass |
| `u_eml` | none | pass |
| `gen_dcls.u_dcls` | none | pass |
| receive level synchronizer, in `m_canfd_top` outside the duplicated logic | `top.u_canfd_sync_bit_rx` present | pass |
| clock-like ports of the modules under `u_dcls` | `i_clk_can` | pass |
