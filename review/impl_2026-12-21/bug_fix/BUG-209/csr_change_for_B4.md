# BUG-209 / BUG-219 - CSR change needed from batch B4 (D-209 option A)

Owner: batch B4 (CSR workbook, generator, `rtl/csr/*`, `spec/csr/*`, CSR instance lines of `rtl/m_canfd_top.sv`).
Status in B2: handler side implemented; the fields still use the old "load the full word" interface until B4 regenerates.

## Problem (both bugs)

`cfd_rxb_nd0.newd`, `cfd_rxb_nd1.newd` (BUG-209) and `cfd_txb_done.done`, `cfd_txb_cdone.cdn`, `cfd_txb_fail.fail`
(BUG-219) are w1c fields with a hardware write port `(hw_we, hw_wdata)` where hardware wins. The handler sends
`hw_wdata = current | set`, computed from the CSR value of the previous clock. A software w1c of another bit in
the same clock is lost (the bit is written back as 1).

## New access type (generator)

Name proposal: `W1C_HWSET` (workbook column "Access": `w1c` + "HW access": `set`). Per field of width N:

```
input  logic [N-1:0] i_hw_set_<reg>_<field>;   // per-bit set, one clock
input  logic         i_hw_clr_<reg>_<field>;   // clear of all bits (soft reset), one clock
// next value:
nxt = (reg & ~w1c_mask & ~{N{i_hw_clr}}) | i_hw_set;   // set wins over a w1c of the same bit and over clr
```

`w1c_mask` = APB write data of a write to this register with `pstrb`, as for the existing w1c fields. No
`i_hw_we`/`i_hw_wdata` port for these fields. The reset value and the read path do not change.

## Workbook rows to change

| Register | Field | Old HW access | New |
|---|---|---|---|
| cfd_rxb_nd0 | newd [31:0] | we/wdata | set/clr (W1C_HWSET) |
| cfd_rxb_nd1 | newd [31:0] | we/wdata | set/clr (W1C_HWSET) |
| cfd_txb_done | done [31:0] | we/wdata | set/clr (W1C_HWSET) |
| cfd_txb_cdone | cdn [31:0] | we/wdata | set/clr (W1C_HWSET) |
| cfd_txb_fail | fail [31:0] | we/wdata | set/clr (W1C_HWSET) |

## Top wiring after regeneration (already-existing B2 outputs)

```
.i_hw_set_cfd_rxb_nd0_newd   (w_cfd_rxb_nd0_set),        // m_canfd_rxh.o_cfd_rxb_nd0_set
.i_hw_clr_cfd_rxb_nd0_newd   (w_rxb_nd_srst_clr_bus),    // m_canfd_rxh.o_rxb_nd_srst_clr_bus (now open)
.i_hw_set_cfd_rxb_nd1_newd   (w_cfd_rxb_nd1_set),
.i_hw_clr_cfd_rxb_nd1_newd   (w_rxb_nd_srst_clr_bus),
.i_hw_set_cfd_txb_done_done  (w_done_hw_set),            // m_canfd_txh.o_done_hw_set (now open)
.i_hw_clr_cfd_txb_done_done  (w_txb_sts_hw_clr),         // m_canfd_txh.o_txb_sts_hw_clr (now open)
.i_hw_set_cfd_txb_cdone_cdn  (w_cdone_hw_set),           // m_canfd_txh.o_cdone_hw_set
.i_hw_clr_cfd_txb_cdone_cdn  (w_txb_sts_hw_clr),
.i_hw_set_cfd_txb_fail_fail  (w_fail_hw_set),            // m_canfd_txh.o_fail_hw_set
.i_hw_clr_cfd_txb_fail_fail  (w_txb_sts_hw_clr),
```

Then the handler outputs `o_rxb_nd0/1_hw_we/_wdata` and `o_done/cdone/fail_hw_we/_wdata` become unused; B2
removes them in a follow-up (or B4 leaves them open). The DMA/safety users of `w_cfd_rxb_nd*_set` do not change.

## Checks after regeneration

* `b2_rxh_209` (verification/tests/unit/tb_b2_rxh.sv, TEST 209) must PASS: 40/40 trials keep the software clear.
* A TXH test of the same race for done/cdone/fail (BUG-219) to be added by B2 when the CSR port exists.
* tb_rxh_nd_pair encodes the old full-word interface (hw_wdata = current | set): update or retire it.
