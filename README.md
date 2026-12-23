# CAN FD Controller

## IP overview and status

Controller for Controller Area Network (CAN) communications, including verification and model collateral.

**Status:** Inventory: 35 RTL source file(s), 3 specification/reference artifact(s), and 126 verification file(s) are present. Functional, lint, CDC/RDC, formal, and synthesis status was not rerun or re-certified by this directory reorganization.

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

**Trạng thái:** Inventory: 35 RTL source file(s), 3 specification/reference artifact(s), and 126 verification file(s) are present. Functional, lint, CDC/RDC, formal, and synthesis status was not rerun or re-certified by this directory reorganization.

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
- [`safety/`](safety) contains the FMEDA worksheet; its inputs are assumptions, not achieved safety metrics.
- [`spec/figures/`](figures) contains diagrams and waveform sources/images.
- [`verification/`](verification) contains the simulation regression (`run_regression.py`, `Makefile`), the testbenches in `tb/` and the independent frame encoder in `verification/models/`.

**Status (2026-11-11):** RTL leaf modules and the structural top `m_canfd_top.sv` exist; the top elaborates with slang (0 errors) and has not been simulated. Lint logs are in [`lint/`](lint). The simulation regression in [`verification/`](verification) (`python run_regression.py`, 23 tests) covers the bit timing, stuffing, TDC and ACK tolerance units and a frame co-simulation of `m_canfd_bsp` against the independent frame encoder `verification/model/can_frame_model.py` (96 Classic and FD frames, transmit and receive). Its first run found and fixed five frame-engine defects (DEC-106); review findings F1 to F7 and F9 to F13 are in [`research/CAN_Controller_review_2026-11-14.md`](research/CAN_Controller_review_2026-11-14.md). The top `m_canfd_top.sv` was reworked on 2026-11-11 (rule check PASS, connections unchanged, 17 same-name connections added, DEC-107; then reset, CSR clocks and build constants DEC-108 interrupts DEC-109 and INIT/PNF DEC-110 and the CDC bundles DEC-111 DEC-112 and DEC-113 connected); 1 child input still have no driver and are listed in [`research/top_integration_open_items_2026-11-11.md`](research/top_integration_open_items_2026-11-11.md); `tools/rework_top.py` regenerates the top from the override files `tools/top_*.txt`. Not yet simulated: the whole top with two nodes, arbitration, error injection, the data phase with real bit timing, message RAM, DMA, TTCAN, power and safety. Synthesis/PPA and ISO 16845-1 conformance evidence are not claimed. (Update 2026-12-22, BUG-416: `PARA_CANFD_SAF_DUP_EN = 1` instantiates the delayed duplicate CAN core `u_dcls` of `REQ-SAFE-010`; the old "known gap" note of this line no longer applies.)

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
- [`safety/`](safety) chứa workbook FMEDA; các đầu vào là giả định, không phải chỉ số an toàn đã đạt.
- [`spec/figures/`](figures) chứa sơ đồ và file nguồn/ảnh waveform.
- [`verification/`](verification) chứa bộ regression mô phỏng (`run_regression.py`, `Makefile`), các testbench trong `tb/` và bộ mã hóa khung độc lập trong `verification/models/`.

**Trạng thái (2026-11-11):** Các module lá RTL và top cấu trúc `m_canfd_top.sv` đã có; top biên dịch được bằng slang (0 lỗi) nhưng chưa mô phỏng. Log lint nằm trong [`lint/`](lint). Bộ regression mô phỏng ở [`verification/`](verification) (`python run_regression.py`, 23 test) gồm các test đơn vị cho bit timing, stuffing, TDC, dung sai ACK và co-simulation khung của `m_canfd_bsp` với bộ mã hóa khung độc lập `verification/model/can_frame_model.py` (96 khung Classic và FD, cả phát lẫn thu). Lần chạy đầu đã tìm và sửa 5 lỗi của frame engine (DEC-106); các phát hiện F1 đến F7 và F9 đến F13 nằm trong [`research/CAN_Controller_review_2026-11-14.md`](research/CAN_Controller_review_2026-11-14.md). Top `m_canfd_top.sv` đã được làm lại ngày 2026-11-11 (rule check PASS, kết nối cũ giữ nguyên, thêm 17 kết nối cùng tên, DEC-107; sau đó nối reset, clock CSR, hằng số build DEC-108 ngắt DEC-109 và INIT/PNF DEC-110 và các bundle CDC DEC-111 DEC-112 và DEC-113); còn 1 input của module con chưa có nguồn lái, liệt kê trong [`research/top_integration_open_items_2026-11-11.md`](research/top_integration_open_items_2026-11-11.md); `tools/rework_top.py` sinh lại top từ các file `tools/top_*.txt`. Chưa mô phỏng: toàn bộ top với hai node, phân xử, chèn lỗi, pha dữ liệu với bit timing thật, message RAM, DMA, TTCAN, nguồn và an toàn. Chưa có bằng chứng tổng hợp/PPA hay tuân thủ ISO 16845-1. (Cập nhật 2026-12-22, BUG-416: `PARA_CANFD_SAF_DUP_EN = 1` tạo lõi CAN dự phòng có độ trễ `u_dcls` theo `REQ-SAFE-010`; ghi chú "còn thiếu" cũ của dòng này không còn đúng.)

**Giới hạn đã biết (2026-12-22):** profile non-ISO CAN FD (Bosch 1.0) dùng giá trị khởi đầu CRC của ISO vì chưa có tài liệu REF-002 (BUG-120). Khi `PARA_CANFD_RTR_EN = 0`, bit RTR của phần tử Tx bị bỏ qua và phần tử được gửi như data frame (BUG-119). SM-06 chỉ so sánh bộ đếm lỗi TEC/REC với bản sao, không có bản sao của bit timing (BUG-123).
