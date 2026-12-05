# Document generators

Scripts that regenerate three documents of `spec/` from authored text and fact inventories. Standard library only.

| Script | Inputs (this folder unless a path is given) | Output |
|---|---|---|
| `build_dv_spec.py` | `dv_template.md` (authored text with `@@INVn@@` placeholders), `tests_inventory.md` (test and environment facts with `path:line` citations, collected 2026-12-04) | `spec/VLSIT_CAN_FD_CONTROLLER_DV_SPEC.md` |
| `extract_bug_basis.py` | `bug_inventory.md`, the records it cites (OPEN HDS, OPEN review, BK HDS, BK review) | `bug_basis.csv` (ISO 11898-1 clauses that the cited records state for each bug) |
| `build_bug_reports.py` | `bug_narrative.py` (authored text per phase), `bug_inventory.md` (bug facts with citations), `bug_basis.csv`, `tests_inventory.md` (test descriptions, unit regression row names), `tests_results_20261205.md` (results of 2026-12-05 after DEC-176: system suite of 59 builds, `tb_sys_bfm`, `tb_sys_bfm5`; unit regression of 2026-12-04; `tests_results_20261204.md` with the 62-build results of 2026-12-04 is kept; the DV specification keeps the 2026-12-03 results of `tests_inventory.md`), the TEST table of `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`, `spec/figures/bug_report/bug_fix_data.csv` | `spec/VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` (findings, basis, verification after the fix) and `spec/VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md` (confirmation and fix) |
| `bug_rows.py` | (module) | Reads the phase tables of `bug_inventory.md`; used by the two bug scripts |

Figures are written separately: `verification/env/tools/make_dv_env_diagram.py` (DV environment, draw.io + SVG) and `verification/env/tools/make_bug_charts.py` (bug charts).

```powershell
python research/doc_generators/build_dv_spec.py
python research/doc_generators/extract_bug_basis.py
python research/doc_generators/build_bug_reports.py
```

`extract_bug_basis.py` needs the VLSIT_BK copy beside VLSIT_OPEN_IP_CORE for the BK citations; without it the BK rows get no clause and the script prints which source is missing. `bug_basis.csv` is kept in the folder so that `build_bug_reports.py` runs without the BK copy.

The inventories are snapshots: when the tests, results or RTL change, update the inventory (or the authored text) first, then rebuild. Do not edit the generated documents by hand, or the edit is lost at the next rebuild.
