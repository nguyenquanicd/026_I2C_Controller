# 026_I2C_Controller Specification Index

## Purpose / Mục đích

This index points to the key specification files and explains the important artifacts and subdirectories. It is not a complete file inventory.

README này dẫn tới các tài liệu đặc tả chính và giải thích chức năng các tệp, thư mục quan trọng. Đây không phải danh sách toàn bộ tệp.

## Key specification documents / Tài liệu đặc tả chính

- [VLSIT_I2C_CONTROLLER_HDS/VLSIT_I2C_CONTROLLER_HDS.md](VLSIT_I2C_CONTROLLER_HDS/VLSIT_I2C_CONTROLLER_HDS.md) — Design specification of version 2.0, draft 0.1. The RTL in `rtl/` follows it. / Đặc tả thiết kế phiên bản 2.0, bản nháp 0.1. RTL trong `rtl/` theo đặc tả này.
- [VLSIT_I2C_CONTROLLER_BUG_REPORT.md](VLSIT_I2C_CONTROLLER_BUG_REPORT.md) — Summary of the bug reports. / Tổng hợp báo cáo lỗi.
- [VLSIT_I2C_CONTROLLER_HDS/modules/](VLSIT_I2C_CONTROLLER_HDS/modules/) — Six module specifications, M01 to M06. / Sáu đặc tả module, M01 đến M06.

## CSR and register artifacts / Tài liệu CSR và thanh ghi

- [VLSIT_I2C_CONTROLLER_HDS/VLSIT_I2C_CONTROLLER_CSR.xlsx](VLSIT_I2C_CONTROLLER_HDS/VLSIT_I2C_CONTROLLER_CSR.xlsx) — Register workbook of version 2.0. / Workbook thanh ghi của phiên bản 2.0.
- [reference/I2C_CSR.xlsx](reference/I2C_CSR.xlsx) — Editable CSR/register map workbook of the older design. / Workbook CSR/bản đồ thanh ghi của thiết kế cũ, có thể chỉnh sửa.

## Block diagrams and key figures / Sơ đồ khối và hình chính

- [figures/vlsit_rtl_hierarchy.drawio](figures/vlsit_rtl_hierarchy.drawio) — Editable draw.io diagram. / Sơ đồ draw.io có thể chỉnh sửa.
- `figures/` contains 1 rendered SVG/PNG asset(s) and 0 waveform JSON/HTML source(s), when present. / `figures/` có 1 hình SVG/PNG đã render và 0 nguồn waveform JSON/HTML, nếu có.

## Other important directories / Thư mục quan trọng khác

- `reference/` — Reference material used while preparing the specification. / Tài liệu tham khảo dùng khi chuẩn bị đặc tả.

## Figure location rule / Quy tắc vị trí hình

All specification diagrams, FSM diagrams, waveform sources, and their renderings belong under `spec/figures/`, or in the `figures/` folders of the version 2.0 specification. Keep the editable draw.io source together with its related renderings and source data. This README describes only the key artifacts; it does not claim that a design or verification flow has passed.

Mọi sơ đồ đặc tả, sơ đồ FSM, nguồn waveform và hình đã render phải nằm dưới `spec/figures/`, hoặc trong các thư mục `figures/` của đặc tả 2.0. Đặt file draw.io có thể chỉnh sửa cạnh hình render và dữ liệu nguồn liên quan. README này chỉ mô tả tài liệu chính, không xác nhận design hay verification đã PASS.
