# Document generators

Scripts that regenerate two documents of `spec/` from authored text and fact inventories. Standard library only.

| Script | Inputs (this folder) | Output |
|---|---|---|
| `build_dv_spec.py` | `dv_template.md` (authored text with `@@INVn@@` placeholders), `tests_inventory.md` (test and environment facts with `path:line` citations, collected 2026-12-04) | `spec/VLSIT_CAN_FD_CONTROLLER_DV_SPEC.md` |
| `build_bug_report.py` | `bug_narrative.py` (authored text per phase), `bug_inventory.md` (bug facts with citations), `spec/figures/bug_report/bug_fix_data.csv` | `spec/VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` |

Figures are written separately: `verification/env/tools/make_dv_env_diagram.py` (DV environment, draw.io + SVG) and `verification/env/tools/make_bug_charts.py` (bug charts).

```powershell
python research/doc_generators/build_dv_spec.py
python research/doc_generators/build_bug_report.py
```

The inventories are snapshots: when the tests, results or RTL change, update the inventory (or the authored text) first, then rebuild. Do not edit the generated documents by hand, or the edit is lost at the next rebuild.
