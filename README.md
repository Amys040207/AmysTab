<div align="center">

<img src="docs/images/ask.svg" width="100%" alt="Bạn dùng hệ điều hành gì?"/>

<a href="#mac"><img src="docs/images/pick-mac.svg" width="49%" alt="Tôi dùng macOS"/></a>
<a href="#windows"><img src="docs/images/pick-windows.svg" width="49%" alt="Tôi dùng Windows"/></a>

<br/><br/>

<img src="docs/images/hero.svg" width="100%" alt="AmysTab: bảng chuyển cửa sổ có hai bé cún"/>

</div>

## 🪟 Chia đôi màn hình thì gom thành một nhóm

<img src="docs/images/split.svg" width="100%" alt="Rê chuột vào ô nhóm để chọn từng cửa sổ, hoặc bấm ô nhóm để mở lại cả hai"/>

Chia 3, chia 4 cũng được.

## 🧩 Hoặc để app xếp giúp

<img src="docs/images/group.svg" width="100%" alt="Bấm nút Nhóm cạnh ô tìm kiếm, chọn kiểu rồi bấm từng cửa sổ, đủ số là các cửa sổ tự xếp cạnh nhau thành một nhóm"/>

Bấm nút **Nhóm** cạnh ô tìm kiếm để bắt đầu, bấm **Esc** để thôi.

## 🐶 Hai bé cún biết buồn vui

<img src="docs/images/moods.svg" width="100%" alt="Tám biểu cảm của cún"/>

## 🎨 Đổi màu theo ý bạn

<img src="docs/images/settings.png" width="100%" alt="Cửa sổ Cài đặt của AmysTab"/>

| | |
|:--|:--|
| 🌈 **5 bộ màu** | Mặc định, tím cún, pastel, nửa đêm, pastel tự đổi màu |
| 🖼️ **3 kiểu hiển thị** | Hình thu nhỏ, biểu tượng, tiêu đề |

<a name="mac"></a>

## 💜 Máy Mac

[![Tải cho Mac](https://img.shields.io/badge/Tải_cho_Mac-8B7CF8?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/Amys040207/AmysTab/releases/latest/download/AmysTab-Mac.dmg)
![macOS 12 trở lên](https://img.shields.io/badge/macOS-12_trở_lên-FFB3CF?style=for-the-badge)

1. Mở file `.dmg` vừa tải, kéo **AmysTab** vào thư mục **Ứng dụng**.
2. Mở app. Nếu máy chặn, vào **Cài đặt > Quyền riêng tư & Bảo mật**, bấm **Vẫn mở**.
3. Bật quyền **Trợ năng** và **Ghi màn hình** cho AmysTab, rồi mở lại app.

<img src="docs/images/keys.svg" width="100%" alt="Giữ Option và bấm Tab, bấm Tab tiếp để chọn, thả tay để mở. F tìm kiếm, W đóng, M thu nhỏ, S toàn màn hình, H ẩn, Q thoát"/>

<a name="windows"></a>

## 💙 Máy Windows

[![Tải cho Windows](https://img.shields.io/badge/Tải_cho_Windows-4AA3F0?style=for-the-badge&logo=&logoColor=white)](https://github.com/Amys040207/AmysTab/releases/latest/download/AmysTab-Windows.exe)
![Windows 10 và 11](https://img.shields.io/badge/Windows-10_và_11-9ADBC5?style=for-the-badge)

1. Mở file `.exe` vừa tải, app tự cài và tự chạy cùng Windows.
2. Nếu Windows hiện bảng xanh, bấm **Thông tin thêm** (More info) rồi **Vẫn chạy** (Run anyway).
3. Xong! **Alt + Tab** giờ mở AmysTab thay cho bảng có sẵn của Windows.

<img src="docs/images/keys-windows.svg" width="100%" alt="Giữ Alt và bấm Tab, bấm Tab tiếp để chọn, thả tay để mở. F tìm kiếm, G nhóm, W đóng, M thu nhỏ, S phóng to, Q thoát"/>

Phím nào cũng đổi được: bấm hình cún cạnh đồng hồ, vào **Phím tắt**.

Không dùng nữa thì vào **Tổng quát > Gỡ AmysTab**, Alt + Tab của Windows trở lại như cũ. Khi đang ở trong app chạy bằng quyền Admin, Windows vẫn hiện bảng gốc.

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
