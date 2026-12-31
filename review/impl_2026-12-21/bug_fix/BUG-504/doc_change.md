# BUG-504 - document change (HDS updated to match the RTL)

| Item | Value |
|---|---|
| Bug | BUG-504 (review F-13, `review/impl_2026-12-21/vlsit_impl_2026-12-21.md`) |
| Engineer decision | Update document (Nguyen Quan, 2026-12-22) |
| Document | `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` |
| HDS sections | 3 (REQ-FUNC-012); 9 (data representation table, Tx element word 0); 10.8.5; 10.12.1 (Tx element word table, word 0) |
| Other documents | DV spec and `spec/README.md` checked: they do not state the corrected fact; not changed |
| RTL baseline | ed45112 (no RTL change) |
| Date / author | 2026-12-22 / Claude for Nguyen Quan |

## RTL evidence

- `rtl/m_canfd_bsp.sv:697-698`: `ENUM_ST_ESI: w_tx_logic_bit = i_err_passive | reg_tx_esi;` (comment: ISO 11898-1:2024 6.6.11.3, review F-7).
- `rtl/m_canfd_bsp.sv:1542`: the own frame stores `i_err_passive | reg_tx_esi`, the ESI value sent.
- So an error-active node with element ESI = 1 sends ESI recessive; the HDS said ESI is sent only by an error-passive node. The old texts also cited REQ-FUNC-009 (CRC initialization) instead of REQ-FUNC-012 (ESI).

## Changes

### 1. Section 3 (REQ-FUNC-012)

Old text:

```text
| REQ-FUNC-012 | In ISO FD mode the transmitted ESI bit shall indicate the node error state at the start of transmission: recessive when error passive and dominant otherwise. Non-ISO FD behavior remains source-limited. |
```

New text:

```text
| REQ-FUNC-012 | In ISO FD mode the transmitted ESI bit shall be recessive when the node is error passive or when the ESI bit of the Tx element (word 0 bit 31) is set, and dominant otherwise; an element ESI of 1 lets a gateway forward the ESI of a relayed frame (REF-007 §6.6.11.3). Non-ISO FD behavior remains source-limited. |
```

### 2. Section 9 (data representation table, Tx element word 0)

Old text:

```text
| Tx element word 0 | 32 | [31] ESI (the value is sent only by an error-passive node, REQ-FUNC-009), [30] XTD,
```

New text:

```text
| Tx element word 0 | 32 | [31] ESI (1 sends ESI recessive; an error-passive node sends ESI recessive whatever this bit, REQ-FUNC-012), [30] XTD,
```

### 3. Section 10.8.5

Old text:

```text
The ESI bit that the node sends is the inverse of its error-active state (REQ-FUNC-009).
```

New text:

```text
The ESI bit that the node sends is recessive when the node is error passive or when the ESI bit of the Tx element is set, and dominant otherwise (REQ-FUNC-012).
```

### 4. Section 10.12.1 (Tx element word table, word 0)

Old text:

```text
Identifier (base identifier left-aligned in bits 28 to 18); ESI is sent only by an error-passive node |
```

New text:

```text
Identifier (base identifier left-aligned in bits 28 to 18); ESI = 1 is sent recessive; an error-passive node sends ESI recessive whatever this bit (REQ-FUNC-012) |
```
