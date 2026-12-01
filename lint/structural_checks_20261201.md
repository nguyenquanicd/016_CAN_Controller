# Structural checks of the final RTL, 2026-12-01 (DEC-171)

Tools: Yosys with the slang front end (OSS CAD Suite), Verilator 5.053 lint, `verification/env/tools/cdc_direct.py`. Inputs: `rtl/filelist.f`, `000_Common/rtl_cells`, `000_Common/rtl_lib`.

| Check | Result |
|---|---|
| Generic synthesis `synth -top m_canfd_top -flatten` with `-D VLSIT_SYNTHESIS`, default parameters | Completes; 115548 generic cells, about 16.2 thousand flip-flops, no latch. Generic gates only: no library, no timing, not an area figure. |
| Verilator `--lint-only -Wall` of `m_canfd_top` | 0 errors; 12 BLKSEQ, 42 PINCONNECTEMPTY, 6 UNUSEDPARAM, 31 UNUSEDSIGNAL (none from the DEC-171 signals) |
| `cdc_direct.py`: connections between a CAN-only and a BUS-only instance of the top that bypass a synchronizer module | 0 |
| VLSIT RTL rule check of the files changed by DEC-171 | `m_canfd_txpause`, `m_canfd_pwr`, `m_canfd_irq`, `m_canfd_eml`: PASS; `m_canfd_bsp` and `m_canfd_top` keep only their earlier findings |

Not done: no commercial CDC or formal tool was available; `cdc_direct.py` does not look at the logic written directly in the top (the new synchronizer, the registered clock stop acknowledge and the permission gates were read by hand: each uses signals of one domain only, or goes through `m_canfd_sync_bit`).
