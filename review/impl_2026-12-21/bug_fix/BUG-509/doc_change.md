# BUG-509 - document change (HDS updated to match the RTL)

| Item | Value |
|---|---|
| Bug | BUG-509 (review F-34, `review/impl_2026-12-21/vlsit_impl_2026-12-21.md`) |
| Engineer decision | Update document (Nguyen Quan, 2026-12-22) |
| Document | `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` |
| HDS sections | 3 (REQ-MSG-014); 10.11.3; 15.2 (TEST-043) |
| Other documents | DV spec and `spec/README.md` checked: they do not state the corrected fact; not changed |
| RTL baseline | ed45112 (no RTL change) |
| Date / author | 2026-12-22 / Claude for Nguyen Quan |

## RTL evidence

- `rtl/m_canfd_rxh.sv:678-752`: per filter word the handler spends one clock in `FILTER_ISSUE*` (registers `reg_ram_req`), waits in `FILTER_WAIT*` for `i_rx_ram_ack`, then one clock in `FILTER_EVAL` per element.
- `rtl/m_canfd_mram.sv:219, 351-384, 386-470`: `o_mram_req` is high only in `WAIT_ACK`; the grant takes one clock in `IDLE`, the RAM access W+1 clocks, the client acknowledge `reg_rx_ack` is registered (one clock), then `BUBBLE`. Per word: 1 + 1 + (W+1) + 1 = 4 + W clocks.
- `rtl/m_canfd_rxh.sv:754, 844`: one clock in `SEL` and one in `STORE_CHECK` per frame; the store states (`STORE_DATA/TS/W1/W0_ISSUE/WAIT`, lines 860-1015) use the same per-word cost.
- `rtl/m_canfd_rxh.sv:594-595, 1010-1020`: `reg_elapsed` counts every state except IDLE and POP and gives `flt_peak`.
- W = 3, 128 standard elements and a 20-word store: 148 x 7 + 128 + 2 = 1166 clocks (the HDS gave 740). The derivation assumes the Rx handler is the only RAM client; the exact count is to be confirmed by TEST-043.

## Changes

### 1. Section 3 (REQ-MSG-014)

Old text:

```text
| REQ-MSG-014 | The time for the filter walk and the store of one frame shall not exceed `words x (2 + W)` BUS clocks (W wait states of the message RAM), and the peak shall be readable in `flt_peak` of `cfd_rx_sts`. |
```

New text:

```text
| REQ-MSG-014 | With the Rx handler as the only client of the message RAM, the time for the filter walk and the store of one frame shall not exceed `words x (4 + W) + elements + 2` BUS clocks (W wait states of the message RAM, `elements` the filter elements evaluated, 10.11.3), and the peak shall be readable in `flt_peak` of `cfd_rx_sts`. |
```

### 2. Section 10.11.3

Old text:

```text
One message-RAM word costs `2 + W` BUS clocks, where `W` is the RAM wait-state count (request, acknowledge, and the required request-low cycle; REQ-IF-002). A worst-case filter walk can read 128 words; storing the largest element uses 20 words. At W = 3 this is 740 BUS clocks per frame under the stated single-client assumptions. These counts estimate service demand only; they do not define a minimum BUS frequency or a minimum BUS/CAN clock ratio.

| Item | Words | Clocks at W = 3 |
|---|---:|---:|
| Filter walk, worst case | 128 | 640 |
| Store of the largest element | 20 | 100 |
| Total per frame | 148 | 740 |
```

New text:

```text
One message-RAM word of the Rx handler costs `4 + W` BUS clocks, where `W` is the RAM wait-state count: the handler registers the request (ISSUE state, 1 clock), `m_canfd_mram` grants it (1 clock), the RAM access takes `W + 1` clocks and the acknowledge to the handler is registered (1 clock). The filter walk adds one clock per evaluated filter element (EVAL state) and every frame adds two clocks for the target selection and the store check (SEL and STORE_CHECK states): `words x (4 + W) + elements + 2`. A worst-case filter walk can read 128 words (128 standard elements); storing the largest element uses 20 words. At W = 3 this is 1166 BUS clocks per frame under the stated single-client assumptions. These counts estimate service demand only; they do not define a minimum BUS frequency or a minimum BUS/CAN clock ratio.

| Item | Words | Clocks at W = 3 |
|---|---:|---:|
| Filter walk, worst case (128 elements) | 128 | 1024 |
| Store of the largest element, with selection and store check | 20 | 142 |
| Total per frame | 148 | 1166 |
```

### 3. Section 15.2 (TEST-043)

Old text:

```text
clocks of the filter walk and the store are counted and compared with `words x (2 + W)`; `flt_peak` is read back |
```

New text:

```text
clocks of the filter walk and the store are counted and compared with `words x (4 + W) + elements + 2` (10.11.3); `flt_peak` is read back |
```
