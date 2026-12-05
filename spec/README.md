# 016_CAN_Controller Specification Index

## Purpose / Mục đích

This index points to the key specification files and explains the important artifacts and subdirectories. It is not a complete file inventory.

README này dẫn tới các tài liệu đặc tả chính và giải thích chức năng các tệp, thư mục quan trọng. Đây không phải danh sách toàn bộ tệp.

## Key specification documents / Tài liệu đặc tả chính

- [VLSIT_CAN_FD_CONTROLLER_HDS.md](VLSIT_CAN_FD_CONTROLLER_HDS.md) — Primary Hardware Design Specification (HDS) describing architecture, interfaces, registers, and behavior. / Đặc tả thiết kế phần cứng (HDS) chính, mô tả kiến trúc, giao tiếp, thanh ghi và hành vi.
- [VLSIT_CAN_FD_CONTROLLER_SYN.md](VLSIT_CAN_FD_CONTROLLER_SYN.md) — Generic synthesis report: configurations, resource distribution per module, NAND2-equivalent gate estimate, logic-depth timing estimate and recommendations (no library, no STA). / Báo cáo tổng hợp generic: các cấu hình, phân bổ tài nguyên theo module, ước lượng cổng tương đương NAND2, ước lượng timing theo độ sâu logic và đề xuất (chưa có thư viện, chưa STA).
- [VLSIT_CAN_FD_CONTROLLER_LINT.md](VLSIT_CAN_FD_CONTROLLER_LINT.md) — Lint report: history of the lint, elaboration and equivalence-read runs and the RTL fixes they caused, current Verilator/slang results for 13 configurations, and a fix / waive / open disposition with a reason for every warning group (raw outputs in `lint/lint_20261205/`).

## CSR and register artifacts / Tài liệu CSR và thanh ghi

- [CAN_FD_Controller_CSR.xlsx](CAN_FD_Controller_CSR.xlsx) — Editable CSR/register map workbook. / Workbook CSR/bản đồ thanh ghi có thể chỉnh sửa.
- [regs_canfd.json](regs_canfd.json) — Machine-readable CSR/register map or generator input. / Bản đồ CSR/thanh ghi dạng máy đọc được hoặc đầu vào cho bộ tạo.
- [csr/CSR_GENERATED.md](csr/CSR_GENERATED.md) — CSR/register description or source artifact. / Mô tả hoặc tệp nguồn CSR/thanh ghi.

## Block diagrams and key figures / Sơ đồ khối và hình chính

- [figures/canfd_block_diagram.drawio](figures/canfd_block_diagram.drawio) — Editable block or architecture diagram. / Sơ đồ khối hoặc kiến trúc có thể chỉnh sửa.
- [figures/sys_tb_block_diagram.drawio](figures/sys_tb_block_diagram.drawio) — Editable block or architecture diagram. / Sơ đồ khối hoặc kiến trúc có thể chỉnh sửa.
- `figures/` contains 115 rendered SVG/PNG asset(s) and 85 waveform JSON/HTML source(s), when present. / `figures/` có 115 hình SVG/PNG đã render và 85 nguồn waveform JSON/HTML, nếu có.

## Other important directories / Thư mục quan trọng khác

- `csr/` — CSR artifacts, generated register descriptions, and related source files. / Tài liệu CSR, mô tả thanh ghi được tạo và các tệp nguồn liên quan.
- `safety/` — Safety-related analysis and supporting design material. / Phân tích an toàn và tài liệu thiết kế hỗ trợ.

## Figure location rule / Quy tắc vị trí hình

All specification diagrams, FSM diagrams, waveform sources, and their renderings belong under `spec/figures/`. Keep the editable draw.io source together with its related renderings and source data. This README describes only the key artifacts; it does not claim that a design or verification flow has passed.

Mọi sơ đồ đặc tả, sơ đồ FSM, nguồn waveform và hình đã render phải nằm dưới `spec/figures/`. Đặt file draw.io có thể chỉnh sửa cạnh hình render và dữ liệu nguồn liên quan. README này chỉ mô tả tài liệu chính, không xác nhận design hay verification đã PASS.
