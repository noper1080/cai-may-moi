# Bộ cài máy mới (Windows 11)

Cắm ổ di động, bấm một file, máy tự làm các việc sau:

1. Đưa Windows 11 lên **26H2** kèm bản vá mới (build 26300.10253)
2. Cài bản vá **.NET** (KB5137299)
3. Cài **driver NVIDIA 621.47** (máy không có card NVIDIA thì bỏ qua)
4. Kiểm tra Windows đã kích hoạt bản quyền chưa (chỉ xem, không sửa)

Dùng được cho laptop và desktop chạy Windows 11 23H2, 24H2, 25H2, 26H2, chip Intel/AMD. Phần cập nhật Windows **không cần mạng**.

## Chuẩn bị ổ di động (chỉ làm một lần)

> **Cách nhanh nhất:** chép nguyên thư mục bộ cài từ ổ di động đang dùng trong công ty. Làm vậy thì bỏ qua phần này.

GitHub chỉ chứa script, không chứa bộ cài vì quá nặng (tổng khoảng 18 GB).

1. Bấm **Code > Download ZIP**, giải nén vào ổ di động. Nên dùng SSD, định dạng **NTFS hoặc exFAT** (FAT32 không chứa được file trên 4 GB).
2. Tải các file dưới đây, đặt **cùng chỗ với hai file `.bat`**:

| File | Dùng để | Dung lượng | Lấy ở đâu |
|---|---|---|---|
| `windows11.0-kb5143899-x64...msu` | Bản vá Windows chính | 4,5 GB | [Microsoft Update Catalog](https://www.catalog.update.microsoft.com/Search.aspx?q=KB5143899) |
| `windows11.0-kb5043080-x64...msu` | Bản nền, đi kèm bản chính và bản dự phòng | 0,5 GB | [Catalog](https://www.catalog.update.microsoft.com/Search.aspx?q=KB5132061), nằm chung với KB5132061 |
| `windows11.0-kb5132061-x64...msu` | Bản dự phòng khi bản chính bị từ chối | 4,5 GB | [Catalog](https://www.catalog.update.microsoft.com/Search.aspx?q=KB5132061) |
| `[UP26H2]Windows11.0-KB5121794-x64.msu` | Chuyển lên 26H2 | 0,2 MB | Chép từ ổ của công ty |
| `windows11.0-kb5137299-x64...msu` | Vá .NET | 0,1 GB | [Catalog](https://www.catalog.update.microsoft.com/Search.aspx?q=KB5137299) |
| `621.47-desktop-win10-win11-64bit-international-dch-whql.exe` | Driver NVIDIA | 1 GB | [NVIDIA](https://www.nvidia.com/en-us/drivers/) |
| `Win11_25H2_English_x64.iso` | Chỉ cần cho máy 23H2 | 7,2 GB | Chép từ ổ của công ty |

3. Tạo thư mục `App`, đặt bộ cài `SteamSetup.exe`, `Install VALORANT.exe`, `NVIDIA_app_....exe` vào đó nếu cần dùng file 2.

Ổ di động khi xong sẽ như sau:

```
Update Window\
├── 1 - Cap nhat Windows.bat
├── 2 - Cai ung dung.bat
├── Script\          (không sửa, không đổi tên)
├── App\             (Steam, Valorant, NVIDIA App)
├── Log\             (tự tạo, mỗi máy một file)
└── các file .msu, .exe, .iso ở bảng trên
```

Tên file phải giữ như lúc tải về. Script tự kiểm tra mã SHA256, file hỏng hoặc sai bản sẽ bị từ chối.

## Cách dùng

1. Cắm sạc (laptop) và cắm ổ di động. Desktop nên cắm **cổng USB phía sau**.
2. Mở thư mục, bấm đúp **`1 - Cap nhat Windows.bat`**, chọn **Yes** khi Windows hỏi quyền. Nếu Windows hiện bảng cảnh báo xanh, bấm *More info > Run anyway*.
3. Chờ dòng xanh **"ĐÃ CHÉP XONG"**. Từ lúc này rút ổ ra cắm sang máy khác được.
4. Máy tự khởi động lại vài lần. Mỗi lần chỉ cần **đăng nhập**, script tự chạy tiếp.
5. Hiện bảng kết quả và **"MÁY ĐÃ XONG"** là hoàn tất.
6. (Tùy chọn) Nối mạng rồi bấm **`2 - Cai ung dung.bat`** để cài Steam, Valorant, NVIDIA App.

**Lưu ý**

- Lưu công việc đang mở trước khi chạy, vì máy sẽ khởi động lại. Lúc đếm ngược: `Enter` = khởi động lại ngay, `H` = hoãn.
- **Không tắt máy** khi đang cài.
- Đừng bấm chuột vào cửa sổ đen, màn hình sẽ đứng dù máy vẫn đang chạy. Lỡ bấm thì nhấn `Esc`. **Không dùng `Ctrl+C`**, có thể ngắt luôn việc đang cài.
- Ổ C cần trống ít nhất **30 GB** (máy 23H2: **70 GB**).
- Máy 23H2 phải nâng lên 25H2 trước nên lâu hơn nhiều, có thể hơn 2 giờ. Dữ liệu và ứng dụng được giữ lại, nhưng máy có dữ liệu quan trọng vẫn nên sao lưu trước.

## Cài Valorant và Liên Minh Huyền Thoại (ổ di động riêng)

Thư mục [`Game`](Game/README.md) chứa script chép sẵn hai game từ ổ di động sang máy, không phải tải lại khoảng 70 GB trên từng máy. Game để ở **ổ riêng**, không chung với ổ cập nhật Windows.

1. **Chờ máy hiện "MÁY ĐÃ XONG"** ở file 1 rồi mới chép game. Máy tự khởi động lại giữa chừng sẽ cắt ngang việc chép.
2. Cắm ổ Game, chạy `2_Deploy_To_PC.bat`, bấm `Enter` ở các câu hỏi để dùng `C:\Riot Games`. Nếu muốn đổi chỗ thì nhập một thư mục riêng như `D:\Riot Games`, **không nhập thẳng `D:\`**.
3. Lúc chép màn hình đứng yên là bình thường, đừng rút ổ.
4. Nối mạng, mở Riot Client để cài Vanguard, rồi khởi động lại máy. Valorant cần bật TPM 2.0 và Secure Boot trong BIOS.

GitHub chỉ có script, **không có file game**. Cách nhanh nhất là chép nguyên thư mục từ ổ Game của công ty. Muốn tự chuẩn bị ổ mới thì xem [hướng dẫn trong thư mục Game](Game/README.md). `1_Export_Template` chỉ xuất Riot Client và metadata, còn hai thư mục `VALORANT` và `League of Legends` phải tự chép từ máy mẫu vào cạnh script.

## Đọc bảng kết quả

| Kết quả | Ý nghĩa |
|---|---|
| **ĐẠT** | Xong |
| **BỎ QUA** | Máy không cần mục này, ví dụ không có card NVIDIA |
| **CHÚ Ý** | Windows chưa kích hoạt. Không ảnh hưởng việc cập nhật, xem mục bản quyền bên dưới |
| **LỖI** | Mục này chưa xong, xem bảng dưới |

## Gặp lỗi thì làm gì

| Máy báo | Cách xử lý |
|---|---|
| `0x800F0831`, `0x800F0993`, `0x800F081F`, `14003`, hoặc `774` | Kho Windows trên máy có vấn đề, không phải do bộ cài. Nối mạng, cắm sạc, vào **Settings > System > Recovery > Reinstall now** (giữ file và ứng dụng), xong chạy lại file 1 |
| `87` rồi tự thử bản dự phòng | Bình thường, cứ để máy chạy tiếp |
| `LỖI CHÉP`, `robocopy 8` | Dây hoặc cổng USB lỏng. Cắm lại, đổi cổng, chạy lại file 1 |
| Driver NVIDIA **LỖI, mã 1** | Bấm lại file 1 một lần, thường driver đã vào rồi. Vẫn lỗi thì có thể card quá cũ |
| File bị hỏng hoặc không đúng bản | Tải hoặc chép lại đúng file đó |
| Khởi động lại mà script không tự chạy tiếp | Chờ khoảng 1 phút sau khi đăng nhập. Vẫn không thấy thì cắm ổ, bấm lại file 1 |
| Windows quá cũ | Windows 10 hoặc Windows 11 bản cũ hơn 23H2 không dùng được bộ này |

**Windows chưa kích hoạt:** nối mạng vài phút rồi xem **Settings > System > Activation**. Script không đụng tới key. Nếu vẫn chưa được, xem dòng "Bản quyền" trong log:

- *BIOS có key*: máy có bản quyền theo hãng. Chạy Troubleshoot trong trang Activation khi có mạng.
- *BIOS không có key*: hỏi nơi bán hoặc hãng máy để lấy key.

Chưa xử lý được thì gửi file log của máy cho người phụ trách. Log nằm trong thư mục `Log` trên ổ di động, và ở `C:\CaiMayMoi\Log` trên máy.

> Log có số serial và tên máy. Đừng đăng log công khai.

## Dành cho người bảo trì

- Quy trình nằm trong `Script\CapNhat.ps1`. File 2 dùng `Script\UngDung.ps1`.
- Đổi sang bản vá mới: sửa bảng `$GOI` ở đầu `CapNhat.ps1` (tên file, SHA256) và các mốc ngay dưới (`$UBR_LCU`, `$BUILD_MOI`, `$SSU_CAN`, `$KB_NET`, `$NV_MOI`). Lấy SHA256 bằng:

  ```powershell
  Get-FileHash "ten-file.msu"
  ```

- File `.ps1` phải lưu dạng **UTF-8 có BOM**, thiếu BOM thì tiếng Việt lỗi và script không chạy.
- Thử trên một máy trước khi dùng hàng loạt.
- `.gitignore` chỉ cho phép script và hướng dẫn lên GitHub, để log và bộ cài không bị đưa lên nhầm.
