# CAN FD Controller

## IP overview and status

Controller for Controller Area Network (CAN) communications, including verification and model collateral.

**Status (2027-01-01):** 36 SystemVerilog files in `rtl/`, 58 unit and 78 system test files in `verification/tests/`. The top level is simulated with several nodes. The full regression of the current RTL passes; see the status in the English section below.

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

**Trạng thái (2027-01-01):** 36 file SystemVerilog trong `rtl/`, 58 file test đơn vị và 78 file test hệ thống trong `verification/tests/`. Top đã được mô phỏng với nhiều node. Hồi quy đầy đủ của RTL hiện tại đạt; xem trạng thái ở phần Tiếng Việt bên dưới.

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

**Status (2027-01-01):**

- **External bug report of 2026-12-30:** BUG-641 to BUG-659 (error codes and flags, wake-up and bus integration, Tx/Rx FIFO indexes, soft reset busy, `cfd_ttb_per`) and BUG-660 (reference mark of TTCAN level 2) are fixed and closed. The direct tests fail before and pass after the fixes. The coverage figures below belong to the RTL before these fixes. See `review/impl_2026-12-21/bug_fix/B6_bug_report.md`.
- **RTL:** the fixes of BUG-632 to BUG-640 are in, and all 39 bugs of the report are closed. The new fixes cover the Tx request registers (a written zero has no effect), the soft reset of `hpm`, the wake-up by software and `wake_ack`, INIT written by software during a frame, a rejected timing tuple, an illegal data timing with `brse = 0`, the start of a requested overload flag, and Tx elements with RTR = 1 when `PARA_CANFD_RTR_EN = 0`. The bug report is [`B6_bug_report.md`](review/impl_2026-12-21/bug_fix/B6_bug_report.md).
- **Regression:** the full regression on this RTL passes: 232 of 232 unit tests, the elaboration of 35 parameter configurations, the clock and reset crossing check, and 76 of 76 system runs (2027-01-01, Verilator 5.054; the system tests with the assertions).
- **Test of BUG-632 to BUG-640:** `tb_sys_ctlbug` (BUG-632 to BUG-639) fails on the RTL before each fix and passes all 1941 checks with the assertions on this RTL. `b6y_cfg_min` (BUG-640) fails 8 of 156 checks before the fix and passes 156 of 156 after it.
- **Coverage:** statement + branch 100.0 % (2431 of 2431 points) with 42 unreachable points excluded, 98.3 % without exclusions, on this RTL (2026-12-30). Toggle coverage is 50.0 %, from the unit tests only, and has no target. Functional coverage is not implemented. Report: [`coverage_2026-12-30.md`](review/coverage_2026-12-30.md).
- **Lint:** `m_canfd_top` has 0 errors; the warnings did not change with these fixes (20 parameter configurations).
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

**Trạng thái (2027-01-01):**

- **Báo cáo lỗi bên ngoài ngày 2026-12-30:** BUG-641 đến BUG-659 (mã lỗi và cờ lỗi, đánh thức và tích hợp lại bus, chỉ số FIFO Tx/Rx, busy của soft reset, `cfd_ttb_per`) và BUG-660 (mốc tham chiếu của TTCAN level 2) đã sửa và đã đóng. Các test trực tiếp báo lỗi trước khi sửa và đạt sau khi sửa. Số liệu coverage bên dưới thuộc về RTL trước các bản sửa này. Xem `review/impl_2026-12-21/bug_fix/B6_bug_report.md`.
- **RTL:** đã có bản sửa của BUG-632 đến BUG-640, và cả 39 bug của báo cáo đã đóng. Các bản sửa mới gồm các thanh ghi yêu cầu Tx (ghi 0 không có tác dụng), soft reset của `hpm`, đánh thức bằng phần mềm và `wake_ack`, INIT do phần mềm ghi khi đang có khung, bộ timing bị từ chối, data timing sai khi `brse = 0`, thời điểm bắt đầu overload flag, và phần tử Tx có RTR = 1 khi `PARA_CANFD_RTR_EN = 0`. Báo cáo bug: [`B6_bug_report.md`](review/impl_2026-12-21/bug_fix/B6_bug_report.md).
- **Hồi quy:** hồi quy đầy đủ trên RTL này đạt: 232 trên 232 test đơn vị, elaboration của 35 cấu hình tham số, kiểm tra crossing của clock và reset, và 76 trên 76 lượt chạy hệ thống (2027-01-01, Verilator 5.054; test hệ thống có bật assertion).
- **Test của BUG-632 đến BUG-640:** `tb_sys_ctlbug` (BUG-632 đến BUG-639) báo lỗi với RTL trước mỗi bản sửa và đạt cả 1941 kiểm tra, có bật assertion, trên RTL này. `b6y_cfg_min` (BUG-640) sai 8 trên 156 kiểm tra trước khi sửa và đạt 156 trên 156 sau khi sửa.
- **Coverage:** statement + branch 100,0 % (2431 trên 2431 điểm) khi loại trừ 42 điểm không thể tới, 98,3 % khi không loại trừ, trên RTL này (2026-12-30). Toggle đạt 50,0 %, chỉ lấy từ test đơn vị và không có mục tiêu. Chưa có functional coverage. Báo cáo: [`coverage_2026-12-30.md`](review/coverage_2026-12-30.md).
- **Lint:** `m_canfd_top` có 0 lỗi; các cảnh báo không đổi sau các bản sửa này (20 cấu hình parameter).
- **Chưa có bằng chứng:** tổng hợp với thư viện cell, phân tích timing tĩnh và tuân thủ ISO 16845-1.

Lệnh chạy test giống phần English.

**Giới hạn đã biết (2026-12-22):** profile non-ISO CAN FD (Bosch 1.0) dùng giá trị khởi đầu CRC của ISO vì chưa có tài liệu REF-002 (BUG-120). Khi `PARA_CANFD_RTR_EN = 0`, bit RTR của phần tử Tx bị bỏ qua và phần tử được gửi như data frame (BUG-119). SM-06 chỉ so sánh bộ đếm lỗi TEC/REC với bản sao, không có bản sao của bit timing (BUG-123).
