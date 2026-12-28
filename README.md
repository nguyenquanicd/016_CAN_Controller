# CAN FD Controller

## IP overview and status

Controller for Controller Area Network (CAN) communications, including verification and model collateral.

**Status (2026-12-28):** 34 SystemVerilog files in `rtl/`, 57 unit and 74 system test files in `verification/tests/`. The top level is simulated with several nodes. The full regression of the current RTL is still running; see the status in the English section below.

## Standard directory structure

~~~text
<IP>/
├── README.md             Overall IP description and current status
├── LICENSE               Usage terms and retained upstream notices
├── spec/
│   ├── README.md          Index of key specifications, registers, and figures
│   └── spec/figures/           Block diagrams, waveforms, and specification figures
├── rtl/                   Active synthesizable RTL; the sole filelist is filelist.f
├── lint/                  Lint setup and retained lint evidence
├── cdc/                   Clock-domain-crossing analysis and reports
├── rdc/                   Reset-domain-crossing analysis and reports
├── sdc/                   Timing constraints and timing collateral
├── syn/                   Synthesis setup and evidence
├── research/              Source research and external references
├── verification/          Exactly five direct categories
│   ├── docs/              Flat folder for plans, reports, and documentation
│   ├── tests/             Reusable testcase sources and generators
│   ├── models/            Independent reference models
│   ├── env/               Testbench, BFMs, scripts, and configuration
│   └── sim/               Isolated runs and preserved run archives
├── review/
│   ├── reference/         Supporting review evidence
│   └── *.md               One Markdown report per review step
└── archive/               Historical source snapshots and inactive collateral
~~~

000_Common is a shared-library exception and does not use this per-IP layout. Existing self-contained simulation workspaces remain atomic under verification/sim/ where moving their internal files would invalidate recorded run inputs or relative-path assumptions. formal/ is used when a standalone formal environment can be separated safely; otherwise formal collateral remains inside that self-contained verification package.

## Tổng quan IP và trạng thái

Controller for Controller Area Network (CAN) communications, including verification and model collateral.

**Trạng thái (2026-12-28):** 34 file SystemVerilog trong `rtl/`, 57 file test đơn vị và 74 file test hệ thống trong `verification/tests/`. Top đã được mô phỏng với nhiều node. Hồi quy đầy đủ của RTL hiện tại vẫn đang chạy; xem trạng thái ở phần Tiếng Việt bên dưới.

## Cấu trúc thư mục chuẩn

~~~text
<IP>/
├── README.md             Mô tả IP và trạng thái có bằng chứng
├── LICENSE               Điều khoản sử dụng và thông báo nguồn
├── spec/
│   ├── README.md          Chỉ mục đặc tả, thanh ghi và hình vẽ chính
│   └── spec/figures/           Sơ đồ khối, waveform và hình của đặc tả
├── rtl/                   RTL tổng hợp được; filelist duy nhất là filelist.f
├── lint/                  Cấu hình lint và bằng chứng lint
├── cdc/                   Phân tích và báo cáo crossing clock domain
├── rdc/                   Phân tích và báo cáo crossing reset domain
├── sdc/                   Ràng buộc và tài liệu timing
├── syn/                   Cấu hình và bằng chứng synthesis
├── research/              Nghiên cứu nguồn và tài liệu tham khảo
├── verification/          Đúng năm loại thư mục trực tiếp
│   ├── docs/              Thư mục phẳng chứa plan, report và tài liệu
│   ├── tests/             Testcase và script sinh testcase
│   ├── models/            Reference model độc lập
│   ├── env/               Testbench, BFM, script và cấu hình
│   └── sim/               Run mô phỏng và archive được giữ lại
├── review/
│   ├── reference/         Bằng chứng hỗ trợ review
│   └── *.md               Mỗi bước review có một report Markdown
└── archive/               Snapshot RTL cũ và tài liệu không còn hoạt động
~~~


## English

This folder contains the CAN FD Controller hardware design specification and its supporting reference material.

- [`spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`](spec/VLSIT_CAN_FD_CONTROLLER_HDS.md) is the authoritative specification.
- [`spec/VLSIT_CAN_FD_CONTROLLER_SYN.md`](spec/VLSIT_CAN_FD_CONTROLLER_SYN.md) records the generic synthesis of each configuration: resources per module, gate-size estimate, logic-depth timing risk (Tx handler path) and recommendations. No library or STA was used.
- [`spec/VLSIT_CAN_FD_CONTROLLER_LINT.md`](spec/VLSIT_CAN_FD_CONTROLLER_LINT.md) records the lint history, the RTL fixes found by lint, the current warnings of 13 configurations and a fix / waive / open disposition for each.
- [`spec/CAN_FD_Controller_CSR.xlsx`](spec/CAN_FD_Controller_CSR.xlsx) is the CSR source of truth. [`spec/regs_canfd.json`](spec/regs_canfd.json) is its machine-readable mirror.
- [`verification/models/`](verification/models/README.md) contains executable reference models. They are not RTL or an RTL testbench.
- [`research/`](research) records protocol and reference-IP research.
- [`research/iso_11898_1_2024_technical_extract.md`](research/iso_11898_1_2024_technical_extract.md) summarizes the user-supplied ISO 11898-1:2024 technical requirements used to update the HDS.
- [`spec/figures/`](spec/figures) contains diagrams and waveform sources/images.
- [`verification/`](verification) contains the unit regression (`env/run_regression.py`), the system runner (`env/run_system.py`, list `env/system_tests.txt`), the tests in `tests/unit/` and `tests/system/`, the assertions in `sva/` and the independent models in `models/`. [`spec/VLSIT_CAN_FD_CONTROLLER_DV_SPEC.md`](spec/VLSIT_CAN_FD_CONTROLLER_DV_SPEC.md) describes the environment and lists the tests.

**Status (2026-12-28):**

- **RTL:** the fixes of BUG-611 and BUG-621 to BUG-631 are in. They cover frames received after a lost arbitration, `cfd_sts.cfg_fix` and `pxe`, the res bit after an early edge, the interrupt causes `tx_emp`, `rxb_new`, `bus_off`, `err_psv` and `err_wrn`, and the data timing check with `fdoe = 0`. The bug report is [`B6_bug_report.md`](review/impl_2026-12-21/bug_fix/B6_bug_report.md).
- **Regression:** Full regression on this RTL (Verilator 5.054, SVA on), state of 2026-12-28: still running. 200 of 212 unit tests and 48 of 70 system runs have passed; no test has failed. Five system runs (`tb_sys_saf_c`, `tb_sys_tsx`, `tb_sys_tsx16`, `tb_sys_safev`, `tb_sys_clkm`) stopped on a tool or build timeout before the simulation started and are run again; the other runs have no result yet.
- **Test of BUG-626 to BUG-631:** `tb_sys_canbug` fails 11 of 39 checks on the RTL before the fixes and passes 39 of 39 after them.
- **Coverage:** measured on 2026-12-24, before these fixes; see section 9.1 of the DV specification. Functional coverage is not implemented.
- **Lint:** `m_canfd_top` has 0 errors; the warnings did not change with these fixes.
- **Not claimed:** synthesis with a cell library, static timing analysis and ISO 16845-1 conformance.

Run one unit test, or one system test with the assertions, from the root of the IP:

~~~sh
python3 verification/env/run_regression.py irq_event_map
python3 verification/env/run_system.py tb_sys_canbug verification/sva/canfd_sva_bind.sv --assert
~~~

**Known limitations (2026-12-22):** the non-ISO CAN FD (Bosch 1.0) profile uses the ISO CRC start values, because REF-002 is not available (BUG-120). With `PARA_CANFD_RTR_EN = 0` the RTR bit of a Tx element is ignored and the element is sent as a data frame (BUG-119). SM-06 compares only the TEC/REC error counters with their mirror; the bit timing has no mirror (BUG-123).

## Tiếng Việt

Thư mục này chứa đặc tả thiết kế phần cứng CAN FD và các tài liệu tham chiếu hỗ trợ.

- [`spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`](spec/VLSIT_CAN_FD_CONTROLLER_HDS.md) là đặc tả chuẩn duy nhất.
- [`spec/VLSIT_CAN_FD_CONTROLLER_SYN.md`](spec/VLSIT_CAN_FD_CONTROLLER_SYN.md) ghi lại kết quả tổng hợp generic của từng cấu hình: tài nguyên theo module, ước lượng kích thước cổng, rủi ro timing theo độ sâu logic (đường Tx handler) và đề xuất. Chưa dùng thư viện cell hay STA.
- [`spec/VLSIT_CAN_FD_CONTROLLER_LINT.md`](spec/VLSIT_CAN_FD_CONTROLLER_LINT.md) ghi lại lịch sử lint, các lỗi RTL đã sửa nhờ lint, cảnh báo hiện tại của 13 cấu hình và hướng xử lý (sửa / waive / chờ quyết định) cho từng nhóm.
- [`spec/CAN_FD_Controller_CSR.xlsx`](spec/CAN_FD_Controller_CSR.xlsx) là nguồn chuẩn của bản đồ CSR. [`spec/regs_canfd.json`](spec/regs_canfd.json) là bản máy đọc được tương ứng.
- [`verification/models/`](verification/models/README.md) chứa các model tham chiếu có thể chạy. Đây không phải RTL hoặc testbench RTL.
- [`research/`](research) lưu kết quả nghiên cứu protocol và IP tham chiếu.
- [`research/iso_11898_1_2024_technical_extract.md`](research/iso_11898_1_2024_technical_extract.md) tóm tắt yêu cầu kỹ thuật ISO 11898-1:2024 do người dùng cung cấp, được dùng để cập nhật HDS.
- [`spec/figures/`](spec/figures) chứa sơ đồ và file nguồn/ảnh waveform.
- [`verification/`](verification) chứa hồi quy đơn vị (`env/run_regression.py`), chương trình chạy test hệ thống (`env/run_system.py`, danh sách `env/system_tests.txt`), các test trong `tests/unit/` và `tests/system/`, assertion trong `sva/` và model độc lập trong `models/`. [`spec/VLSIT_CAN_FD_CONTROLLER_DV_SPEC.md`](spec/VLSIT_CAN_FD_CONTROLLER_DV_SPEC.md) mô tả môi trường và danh sách test.

**Trạng thái (2026-12-28):**

- **RTL:** đã có bản sửa của BUG-611 và BUG-621 đến BUG-631. Chúng gồm khung nhận được sau khi thua phân xử, `cfd_sts.cfg_fix` và `pxe`, bit res sau một cạnh đến sớm, các nguyên nhân ngắt `tx_emp`, `rxb_new`, `bus_off`, `err_psv` và `err_wrn`, và việc kiểm tra data timing khi `fdoe = 0`. Báo cáo bug: [`B6_bug_report.md`](review/impl_2026-12-21/bug_fix/B6_bug_report.md).
- **Hồi quy:** hồi quy đầy đủ trên RTL này (Verilator 5.054, bật SVA) vẫn đang chạy tại ngày 2026-12-28. 200 trên 212 test đơn vị và 48 trên 70 lượt chạy hệ thống đã đạt; chưa có test nào sai. Năm lượt chạy hệ thống (`tb_sys_saf_c`, `tb_sys_tsx`, `tb_sys_tsx16`, `tb_sys_safev`, `tb_sys_clkm`) dừng vì quá thời gian chờ của công cụ hoặc của bước build, trước khi mô phỏng bắt đầu, và sẽ được chạy lại; các lượt còn lại chưa có kết quả.
- **Test của BUG-626 đến BUG-631:** `tb_sys_canbug` sai 11 trên 39 kiểm tra với RTL trước khi sửa và đạt 39 trên 39 sau khi sửa.
- **Coverage:** đo ngày 2026-12-24, trước các bản sửa này; xem mục 9.1 của DV spec. Chưa có functional coverage.
- **Lint:** `m_canfd_top` có 0 lỗi; các cảnh báo không đổi sau các bản sửa này.
- **Chưa có bằng chứng:** tổng hợp với thư viện cell, phân tích timing tĩnh và tuân thủ ISO 16845-1.

Lệnh chạy test giống phần English.

**Giới hạn đã biết (2026-12-22):** profile non-ISO CAN FD (Bosch 1.0) dùng giá trị khởi đầu CRC của ISO vì chưa có tài liệu REF-002 (BUG-120). Khi `PARA_CANFD_RTR_EN = 0`, bit RTR của phần tử Tx bị bỏ qua và phần tử được gửi như data frame (BUG-119). SM-06 chỉ so sánh bộ đếm lỗi TEC/REC với bản sao, không có bản sao của bit timing (BUG-123).
