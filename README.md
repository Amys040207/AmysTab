<div align="center">

<img src="docs/images/hero.svg" width="100%" alt="AmysTab: bảng chuyển cửa sổ có hai bé cún"/>

<br/>

[![Tải về](https://img.shields.io/badge/Tải_về-8B7CF8?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/Amys040207/AmysTab/releases/latest)
![macOS 12 trở lên](https://img.shields.io/badge/macOS-12_trở_lên-FFB3CF?style=for-the-badge)
![Miễn phí](https://img.shields.io/badge/Miễn_phí-9ADBC5?style=for-the-badge)

</div>

## ⌨️ Cách dùng

<img src="docs/images/keys.svg" width="100%" alt="Giữ Option và bấm Tab, bấm Tab tiếp để chọn, thả tay để mở. F tìm kiếm, W đóng, M thu nhỏ, S toàn màn hình, H ẩn, Q thoát"/>

Thích dùng chuột thì bấm thẳng vào cửa sổ, hoặc bấm ô tìm kiếm rồi gõ tên.

## 🪟 Chia đôi màn hình thì gom thành một nhóm

<img src="docs/images/split.svg" width="100%" alt="Rê chuột vào ô nhóm để chọn từng cửa sổ, hoặc bấm ô nhóm để mở lại cả hai"/>

Chia 3, chia 4 cũng được.

## 🐶 Hai bé cún biết buồn vui

<img src="docs/images/moods.svg" width="100%" alt="Tám biểu cảm của cún"/>

## 🎨 Đổi màu theo ý bạn

<img src="docs/images/settings.png" width="100%" alt="Cửa sổ Cài đặt của AmysTab"/>

| | |
|:--|:--|
| 🌈 **5 bộ màu** | Mặc định, tím cún, pastel, nửa đêm, pastel tự đổi màu |
| 🖼️ **3 kiểu hiển thị** | Hình thu nhỏ, biểu tượng, tiêu đề |

## 📦 Cài đặt

1. Tải file `.dmg` ở [**trang tải về**](https://github.com/Amys040207/AmysTab/releases/latest), mở ra rồi kéo **AmysTab** vào thư mục **Ứng dụng**.
2. Mở app. Nếu máy chặn, vào **Cài đặt > Quyền riêng tư & Bảo mật**, bấm **Vẫn mở**.
3. Bật quyền **Trợ năng** và **Ghi màn hình** cho AmysTab, rồi mở lại app.

<details>
<summary><b>🛠️ Tự build từ mã nguồn</b></summary>

<br/>

```sh
xcodebuild -project alt-tab-macos.xcodeproj -scheme Release -derivedDataPath DerivedData ONLY_ACTIVE_ARCH=NO
```

Muốn ký bằng chứng chỉ riêng thì tạo `config/local.xcconfig` với `CODE_SIGN_IDENTITY`, `DEVELOPMENT_TEAM` và `TEAM_ID`.

</details>

<div align="center">
<br/>
<sub>Làm bởi <b>Amys</b> 💜 · Sửa đổi từ <a href="https://github.com/lwouis/alt-tab-macos">AltTab 11.10.2</a> của Louis Pontoise và những người đóng góp, từ tháng 12/2026 · <a href="LICENCE.md">GPL-3.0</a></sub>
</div>
