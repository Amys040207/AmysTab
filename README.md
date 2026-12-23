<div align="center">
<img src="resources/icons/app/app.png" width="160" alt="AmysTab"/>

# AmysTab

Chuyển cửa sổ trên Mac bằng phím tắt, có hình xem trước từng cửa sổ.
</div>

- Chạy trên macOS 12 trở lên, cả Intel lẫn Apple Silicon.
- Mọi tính năng đều mở sẵn, không có tự cập nhật.

## Cài đặt

1. Tải `AmysTab-11.10.2.zip` ở mục [Releases](https://github.com/Amys040207/AmysTab-app/releases), giải nén rồi kéo AmysTab vào thư mục Ứng dụng.
2. Mở app. Nếu máy chặn, vào Cài đặt > Quyền riêng tư & Bảo mật, bấm **Vẫn mở**.
3. Cấp quyền **Trợ năng** và **Ghi màn hình**, rồi mở lại app.

## Build

```sh
xcodebuild -project alt-tab-macos.xcodeproj -scheme Release -derivedDataPath DerivedData ONLY_ACTIVE_ARCH=NO
```

Muốn ký bằng chứng chỉ riêng thì tạo `config/local.xcconfig` với `CODE_SIGN_IDENTITY`, `DEVELOPMENT_TEAM` và `TEAM_ID`.

## Nguồn gốc

AmysTab là bản sửa đổi của [AltTab](https://github.com/lwouis/alt-tab-macos) (bản 11.10.2) của Louis Pontoise và những người đóng góp, do Amys sửa từ tháng 12/2026. Giấy phép [GPL-3.0](LICENCE.md).
