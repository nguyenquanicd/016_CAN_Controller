# m_canfd_top: inputs of child modules that no module drives

Written by `tools/propose_connections.py` from the current `rtl/m_canfd_top.sv`. These inputs stay as the placeholder nets `w_open_NNNN` and are not tied to invented values (R-005). The 17 connections of Tier A (same name apart from the prefix and the domain suffix, one producer, known and equal domain) were applied from `tools/top_tierA_connections.txt`; 0 of Tier A are still open.

Open inputs: 1. The last column is a name-similarity hint (token overlap of at least 0.5), not a proposal.

| Instance | Open inputs |
|---|---|
| `u_csr` | 1 |

## u_csr (1)

| Input port | Similar producers (score) |
|---|---|
| `i_cfd_tt_sts_master_st` | none |
