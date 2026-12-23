<div align="center">

<img src="docs/images/ask.svg" width="100%" alt="Bạn dùng hệ điều hành gì?"/>

<a href="#mac"><img src="docs/images/pick-mac.svg" width="49%" alt="Tôi dùng macOS"/></a>
<a href="#windows"><img src="docs/images/pick-windows.svg" width="49%" alt="Tôi dùng Windows"/></a>

<br/><br/>

<img src="docs/images/hero.svg" width="100%" alt="AmysTab: bảng chuyển cửa sổ có hai bé cún"/>

</div>

**AmysTab** thay bảng chuyển cửa sổ có sẵn trên Mac và Windows. Bạn thấy rõ từng cửa sổ đang mở, gõ vài chữ là tìm ra file, làm được phép tính hay tắt wifi ngay tại chỗ. Trên bảng có hai bé cún hoặc mèo ngồi cùng bạn, khuya thì mặc đồ ngủ, bạn làm lâu thì nhắc nghỉ. App miễn phí.

| | |
|:--|:--|
| 🪟 **[Chuyển cửa sổ](#keep)** | Xem trước từng cửa sổ, kéo để sắp xếp, kéo ra ngoài để đóng |
| 🧩 **[Xếp màn hình](#split)** | Chia đôi, chia 3, chia 4, mở lại cả nhóm bằng một cú bấm |
| 🔎 **[Tìm mọi thứ](#search)** | App, file, ảnh, cả chữ nằm bên trong tài liệu và ảnh |
| ⚡ **[Gõ là làm](#quick)** | Tính toán, đổi tiền, tắt wifi, khoá máy ngay trong ô tìm kiếm |
| 🐶 **[Hai bé biết quan tâm](#pets)** | Mặc đồ ngủ khi khuya, nhắc uống nước, xỉu khi pin yếu |
| 👗 **[Tủ đồ và Khoe đồ](#wardrobe)** | Hơn 170 món, 12 phông nền để chụp ảnh gửi bạn bè |

<a name="search"></a>

## 🔎 Một ô tìm được mọi thứ

<img src="docs/images/search.svg" width="100%" alt="Mở bảng, bấm ô tìm kiếm rồi gõ. Cửa sổ đang mở và app, file, ảnh trong máy hiện thành hai nhóm, bấm vào là mở"/>

Cửa sổ, app, thư mục, tài liệu, ảnh, video: gõ vài chữ là ra.

- **Ra đúng thứ cần:** gõ `abc` thì ra `abc.vim`, không lẫn những file có tên dài ngoằng tình cờ chứa mấy chữ đó.
- **Xem trước ngay trong bảng:** ảnh thì hiện ảnh, file chữ và code thì hiện mấy dòng đầu, kèm loại file, dung lượng, ngày sửa, chỗ lưu.

<a name="quick"></a>

### ⚡ Gõ là làm luôn

Ô tìm kiếm còn biết tính, đổi tiền và nghe lời:

| Gõ | Được |
|:--|:--|
| `25*4`, `200+10%`, `1tr5*2` | Kết quả hiện ngay, bấm Enter để chép |
| `100 usd`, `500k sang usd`, `20 bảng anh to yên` | Số tiền đã đổi theo tỷ giá trong ngày |
| `tắt wifi`, `bật wifi`, `tắt tiếng`, `bật tiếng` | Làm luôn |
| `chế độ tối`, `chế độ sáng` | Đổi giao diện cả máy |
| `khoá máy`, `cho máy ngủ`, `tắt màn hình` | Làm luôn |

Có dấu hay không dấu đều được. Tỷ giá lấy từ [exchangerate-api.com](https://www.exchangerate-api.com), mỗi ngày một lần. App tải cả bảng tỷ giá về rồi tự tính trên máy, thứ bạn gõ không gửi đi đâu.

### ✨ Tìm sâu: quên tên file vẫn tìm ra

Bình thường app tìm theo **tên**. Bật **Tìm sâu** thì app tìm cả **chữ nằm bên trong**: Word, Excel, PowerPoint, PDF, file chữ và chữ trong ảnh.

1. Gõ một từ bạn nhớ, ví dụ "sữa tắm".
2. Bấm thanh **Tìm sâu** ngay dưới chữ "Trong máy".
3. Đợi app đọc file, có ghi phần trăm. Chỉ lần đầu mới lâu, các lần sau ra ngay.

Mọi thứ đọc ngay trên máy bạn, không gửi đi đâu.

<details>
<summary>Phím dùng khi đang tìm</summary>

| | Mac | Windows |
|---|---|---|
| Mở | Enter | Enter |
| Hiện trong thư mục | ⌘ Enter | Ctrl Enter |
| Nhảy giữa hai nhóm | Tab | Tab |
| Đi lên, đi xuống | ↑ ↓ | ↑ ↓ |
| Bật, tắt Tìm sâu | ⌘ D | Ctrl D |

Trên Mac, lần đầu tìm file máy sẽ hỏi cho AmysTab xem Màn hình nền, Tài liệu, Tải về. Bấm **Cho phép** thì mới tìm được file trong đó. Trên Windows, chữ trong ảnh đọc được nhưng có thể thiếu dấu tiếng Việt, nên gõ không dấu vẫn ra.
</details>

<a name="keep"></a>

## 📌 Muốn bảng ở lại?

<img src="docs/images/keep.svg" width="100%" alt="Bấm khung nhỏ dưới các cửa sổ hoặc chỗ trống trong bảng để giữ bảng mở"/>

Bấm một cửa sổ để vào, bấm **Esc** hoặc bấm ra ngoài để đóng.

<a name="split"></a>

## 🪟 Chia đôi màn hình thì gom thành một nhóm

<img src="docs/images/split.svg" width="100%" alt="Rê chuột vào ô nhóm để chọn từng cửa sổ, hoặc bấm ô nhóm để mở lại cả hai"/>

Chia 3, chia 4 cũng được.

## 🧩 Hoặc để app xếp giúp

<img src="docs/images/group.svg" width="100%" alt="Bấm nút Nhóm cạnh ô tìm kiếm, chọn kiểu rồi bấm từng cửa sổ, đủ số là các cửa sổ tự xếp cạnh nhau thành một nhóm"/>

Bấm nút **Nhóm** cạnh ô tìm kiếm để bắt đầu, bấm **Esc** để thôi.

## ✋ Kéo cửa sổ tới chỗ bạn thích

Giữ chuột vào một cửa sổ trong bảng, kéo tới chỗ bạn muốn rồi thả. Lần sau mở bảng nó vẫn nằm đó.

Kéo hẳn **ra ngoài bảng** rồi thả thì cửa sổ đó đóng lại. Đổi ý thì kéo vào trong, hoặc bấm **Esc**.

<a name="pets"></a>

## 🐶 Hai bé biết buồn vui

<img src="docs/images/moods.svg" width="100%" alt="Tám biểu cảm của cún"/>

- **Khuya rồi:** từ 11 giờ đêm hai bé tự mặc đồ ngủ.
- **Dùng máy cả tiếng chưa nghỉ:** bé nhắc uống nước, nhìn xa hoặc vươn vai. Bận thì bấm để bé nhắc lại sau.
- **Pin còn 20%:** bé xỉu, cắm sạc là tỉnh lại.
- Bảng cao sát mép màn hình thì hai bé tự nhảy sang đứng **hai bên bảng**.
- Cửa sổ nào cả ngày không đụng tới, bé hỏi bạn có muốn **đóng bớt** không. Bạn bấm thì mới đóng.

Không thích điều nào thì tắt điều đó trong **Cài đặt > Bé cưng**.

<a name="wardrobe"></a>

## 👗 Tủ đồ cho hai bé

<img src="docs/images/wardrobe.svg" width="100%" alt="Cún và mèo mặc đồ dâu tây, dưa hấu, khủng long, phù thuỷ, quả bơ, ong, Noel, áo bà ba nón lá, mỗi bé có tên trên đầu"/>

Vào **Cài đặt > Bé cưng** để mặc đồ cho từng bé:

| | |
|:--|:--|
| 🐱 **Cún hoặc mèo** | Đổi qua lại lúc nào cũng được |
| 🍓 **Hơn 170 món** | Mũ, kính, áo, đồ chơi, màu lông, có sẵn 36 bộ mặc một chạm |
| 🏷️ **Đặt tên** | Mỗi bé một tên, hiện nhỏ trên đầu |
| 👒 **Icon cũng mặc đồ** | Icon trên thanh menu (Mac) hoặc cạnh đồng hồ (Windows) mặc giống bé bạn chọn |
| 🎁 **Món đặc biệt** | Cún mở thêm món mới theo số ngày ở bên bạn, mèo thì mở sẵn hết |
| 🎄 **Ngày lễ** | Tết, Trung thu, Noel hai bé tự thay đồ |

### 📸 Khoe đồ

<img src="docs/images/cards.webp" width="100%" alt="Tám tấm thẻ Khoe đồ: cầu vồng, hoa anh đào, biển, đêm trăng, tuyết, tiệc tùng, vũ trụ, ngày Tết"/>

Bấm **Khoe đồ** trong **Cài đặt > Bé cưng**, chọn một trong 12 phông nền là có tấm ảnh hai bé kèm tên. Chép hoặc lưu lại rồi gửi bạn bè.

## 🎨 Đổi màu theo ý bạn

<img src="docs/images/settings.png" width="100%" alt="Cửa sổ Cài đặt của AmysTab"/>

| | |
|:--|:--|
| 🌈 **5 bộ màu** | Mặc định, tím cún, pastel, nửa đêm, pastel tự đổi màu |
| 🖼️ **3 kiểu hiển thị** | Hình thu nhỏ, biểu tượng, tiêu đề |

<a name="mac"></a>

## 💜 Máy Mac

<a href="https://github.com/Amys040207/AmysTab/releases/latest/download/AmysTab-Mac.dmg"><img src="docs/images/get-mac.svg" width="100%" alt="Tải cho Mac, macOS 12 trở lên"/></a>

1. Mở file `.dmg` vừa tải, kéo **AmysTab** vào thư mục **Ứng dụng**.
2. Mở app. Nếu máy chặn, vào **Cài đặt > Quyền riêng tư & Bảo mật**, bấm **Vẫn mở**.
3. Bật quyền **Trợ năng** và **Ghi màn hình** cho AmysTab, rồi mở lại app.

<img src="docs/images/keys.svg" width="100%" alt="Giữ Command và bấm Tab, bấm Tab tiếp để chọn, thả tay để mở. F tìm kiếm, W đóng, M thu nhỏ, S toàn màn hình, H ẩn, Q thoát"/>

Thích phím khác thì vào **Cài đặt > Điều khiển**, chọn **⌥ Tab**, **⌘ Tab** hoặc **Cả hai**. App đã ẩn bằng **H** nằm ở cuối bảng, không tự hiện lại.

<a name="windows"></a>

## 💙 Máy Windows

<a href="https://github.com/Amys040207/AmysTab/releases/latest/download/AmysTab-Windows.exe"><img src="docs/images/get-windows.svg" width="100%" alt="Tải cho Windows 10 và 11"/></a>

1. Mở file `.exe` vừa tải, app tự cài và tự chạy cùng Windows.
2. Nếu Windows hiện bảng xanh, bấm **Thông tin thêm** (More info) rồi **Vẫn chạy** (Run anyway).
3. Xong! Nhấn **Win + Tab** để mở AmysTab. Muốn phím khác thì đổi trong Cài đặt.

<img src="docs/images/keys-windows.svg" width="100%" alt="Giữ Win và bấm Tab, bấm Tab tiếp để chọn, thả tay để mở. F tìm kiếm, G nhóm, W đóng, M thu nhỏ, S phóng to, Q thoát"/>

Phím nào cũng đổi được: bấm hình cún cạnh đồng hồ, vào **Phím tắt**.

Không dùng nữa thì vào **Tổng quát > Gỡ AmysTab**, Win + Tab của Windows trở lại như cũ. Khi đang ở trong app chạy bằng quyền Admin, Windows vẫn hiện bảng gốc.

## 🎁 Có bản mới thì sao?

App tự báo, bấm một cái là tự tải, tự cài rồi mở lại: trên Mac là **Cài đặt cập nhật**, trên Windows là **Cập nhật ngay**. Muốn xem ngay:

- **Mac:** vào **Cài đặt > Tổng quát**.
- **Windows:** bấm hình cún cạnh đồng hồ, vào **Cập nhật**, bấm **Kiểm tra cập nhật**. Không thấy mục đó thì bạn đang dùng bản cũ, tải lại file ở trên một lần là có.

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
