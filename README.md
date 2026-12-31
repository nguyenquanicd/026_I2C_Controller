# 026 I2C Controller

## IP overview and status

I2C controller and target with an APB4 register interface: Standard-mode to Fast-mode Plus, High-speed, Ultra Fast-mode, SMBus functions, wake-up without a core clock, DMA requests and optional parity. `PARA_ASIL_TARGET` = 1 or 2 adds the safety mechanisms for ASIL B or ASIL D: queue and bus codes, lockstep, pad monitor, watchdogs, alarm outputs and injection for a start-up test. With 0 they are not built.

**Status:** `rtl/` holds version 2.0, written from `spec/VLSIT_I2C_CONTROLLER_HDS/`. It is a new design with a new register map; the older RTL is in the git history. The simulation in `verification/env/i2c_v2/` passes in nine configurations (2026-12-31); see `verification/docs/dv_spec.md` for the results and the gaps. No timing analysis, CDC or RDC tool run, formal proof or coverage measurement has been done. The safety analysis in `safety/` is made from this RTL (version 0.8, 2026-12-31) and is an estimate; it proves no ASIL. The duties of the integrator are in the safety manuals `safety/i2c_asil_b_safety_manual.md` and `safety/i2c_asil_d_safety_manual.md`. In the estimate the ASIL B set and the ASIL D set pass for each safety goal. **The result for ASIL D is not firm:** its weakest goal has 99.61 % against 99 % for single-point faults, the function without the safety hardware reaches only 98.59 %, and the inputs are assumptions. Short pulses in combinational logic are not counted; the set passes only while their rate is at most about 83 FIT per million gates. Open items are in `spec/VLSIT_I2C_CONTROLLER_BUG_REPORT.md`. The other files in `verification/` and `review/rtl_ip_report.md` belong to the older design.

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

Bộ điều khiển và target I2C với giao tiếp thanh ghi APB4: Standard-mode đến Fast-mode Plus, High-speed, Ultra Fast-mode, chức năng SMBus, đánh thức khi không có clock lõi, yêu cầu DMA và parity tùy chọn. `PARA_ASIL_TARGET` = 1 hoặc 2 thêm các cơ chế an toàn cho ASIL B hoặc ASIL D: mã kiểm tra hàng đợi và bus, lockstep, giám sát pad, watchdog, ngõ ra báo động và tiêm lỗi cho phép thử khi khởi động. Với giá trị 0, các cơ chế này không được tạo ra.

**Trạng thái:** `rtl/` là phiên bản 2.0, viết theo `spec/VLSIT_I2C_CONTROLLER_HDS/`. Đây là thiết kế mới với bản đồ thanh ghi mới; RTL cũ nằm trong lịch sử git. Mô phỏng trong `verification/env/i2c_v2/` đạt ở chín cấu hình (2026-12-31); kết quả và phần còn thiếu nằm trong `verification/docs/dv_spec.md`. Chưa chạy phân tích timing, công cụ CDC/RDC, formal và chưa đo coverage. Phân tích an toàn trong `safety/` được làm từ RTL này (bản 0.8, 2026-12-31) và chỉ là ước tính; nó không chứng minh mức ASIL nào. Việc của bên tích hợp nằm trong hai sổ tay an toàn `safety/i2c_asil_b_safety_manual.md` và `safety/i2c_asil_d_safety_manual.md`. Theo ước tính, bộ ASIL B và bộ ASIL D đều đạt cho từng mục tiêu an toàn. **Kết quả của ASIL D chưa chắc chắn:** mục tiêu yếu nhất được 99,61 % so với 99 % cho lỗi đơn, riêng phần chức năng không kể phần cứng an toàn chỉ được 98,59 %, và các đầu vào là giả định. Xung nhiễu ngắn trong mạch tổ hợp chưa được tính; bộ này chỉ đạt khi tỉ lệ của chúng không quá khoảng 83 FIT cho một triệu cổng. Các mục còn mở nằm trong `spec/VLSIT_I2C_CONTROLLER_BUG_REPORT.md`. Các tệp khác trong `verification/` và `review/rtl_ip_report.md` thuộc thiết kế cũ.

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

