<div align="center">
<img src="resources/icons/app/app.png" width="160" alt="AmysTab"/>

# AmysTab

Chuyển cửa sổ trên Mac bằng phím tắt, có hình xem trước từng cửa sổ.
</div>

- Chạy trên macOS 12 trở lên, cả Intel lẫn Apple Silicon.
- Mọi tính năng đều mở sẵn, không có tự cập nhật.

## Build

```sh
xcodebuild -project alt-tab-macos.xcodeproj -scheme Release -derivedDataPath DerivedData ONLY_ACTIVE_ARCH=NO
```

Muốn ký bằng chứng chỉ riêng thì tạo `config/local.xcconfig` với `CODE_SIGN_IDENTITY`, `DEVELOPMENT_TEAM` và `TEAM_ID`.

## Nguồn gốc

AmysTab là bản sửa đổi của [AltTab](https://github.com/lwouis/alt-tab-macos) (bản 11.10.2) của Louis Pontoise và những người đóng góp, do Amys sửa từ tháng 12/2026. Giấy phép [GPL-3.0](LICENCE.md).
