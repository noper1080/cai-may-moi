# Bộ script triển khai VALORANT & Liên Minh Huyền Thoại cho 30 máy thi đấu

Bộ script giúp chép nhanh **Riot Client + VALORANT + League of Legends + Metadata** từ ổ SSD di động sang 30 máy thi đấu **không bị tải lại 28–30 GB**, dùng **đường dẫn chuẩn của Riot (`C:\Riot Games`)** và tránh lỗi lồng thư mục của nút **`Already installed?`** trên Riot Client `144.0.4.5436`.

> **Cảnh báo:** Trên bản Riot Client `144.0.4.5436`, **KHÔNG bấm `Already installed?`** vì Riot Client sẽ tự nối thêm `/VALORANT/live` hoặc `/League of Legends` vào cuối đường dẫn, tạo thư mục lồng và tải mới toàn bộ game.

---

## Danh sách file

| File | Mục đích |
|---|---|
| `1_Export_Template.bat` / `.ps1` | Chạy trên **máy mẫu** để xuất `Riot Client` và `Metadata_Template` sang SSD nguồn (ví dụ `D:\Games\new\`). Hỗ trợ `Enter` để dùng mặc định `C:\Riot Games` hoặc `M` để nhập thủ công. |
| `2_Deploy_To_PC.bat` / `.ps1` | Chạy trên **từng máy thi đấu**. Tự xin quyền Admin, hỏi thư mục cha chứa tất cả game Riot (`Enter` = `C:\Riot Games`), cho phép `Enter` dùng tất cả đường dẫn chuẩn hoặc `M` để sửa từng path, chép đa luồng bằng `robocopy` (có `/XD` chặn thư mục lồng), cấp quyền `icacls`, cập nhật Metadata/YAML, Registry, Shortcut, kiểm tra Vanguard và hỏi mở Riot Client. |

---

## Đường dẫn mặc định theo chuẩn Riot

Chỉ cần nhấn **`Enter`** ở Bước 1, script tự dùng cấu trúc chuẩn:

```text
C:\Riot Games\
├── Riot Client\
├── League of Legends\
└── VALORANT\
    └── live\
```

---

## Bước 1: Xuất Template từ máy mẫu (làm 1 lần duy nhất)

1. Đảm bảo trên máy mẫu, cả **VALORANT** và **League of Legends** đều đã nhận sẵn (`UpToDate` / nút **Play**) trong Riot Client.
2. Nhấn đúp **`1_Export_Template.bat`** (hoặc chạy `powershell.exe -ExecutionPolicy Bypass -File "D:\Games\new\1_Export_Template.ps1"`).
3. Ở các bước hỏi:
   - Thư mục cha trên máy mẫu: nhấn **`Enter`** (dùng `C:\Riot Games`) hoặc nhập đường dẫn khác.
   - Thư mục đích trên SSD: nhấn **`Enter`** (mặc định là thư mục chứa script, ví dụ `D:\Games\new`).
   - Nhấn **`Enter`** để dùng mặc định `Riot Client`, hoặc gõ **`M`** để nhập thủ công.
4. Nhấn **`Enter`** để xác nhận xuất.

---

## Bước 2: Triển khai lên từng máy trong 30 máy thi đấu

1. Cắm ổ SSD di động vào máy thi đấu (không quan trọng ký tự ổ `D:`, `E:`, hay `F:`).
2. Mở thư mục `new` trên SSD → **nhấn đúp `2_Deploy_To_PC.bat`** → bấm **Yes** ở hộp thoại UAC.
3. Thao tác nhanh:
   - **Bước 1:** Nhập thư mục cha chứa tất cả game Riot → nhấn **`Enter`** để dùng **`C:\Riot Games`** (hoặc gõ ví dụ `D:\Riot Games`).
   - **Bước 2:** Nhấn **`Enter`** để dùng tất cả đường dẫn chuẩn của Riot, hoặc gõ **`M`** để nhập thủ công từng path (có thể gõ `skip` để bỏ qua LoL hoặc VALORANT).
   - **Bước 3:** Xem tóm tắt dung lượng & Metadata → nhấn **`Enter`** để bắt đầu chép (~2–3 phút).
4. Cuối cùng chọn **`Enter`** để mở Riot Client:
   - Cả 2 game (khi đã xuất đủ `Metadata_Template`) sẽ nhận sẵn **không cần tải lại**.
   - Nếu máy chưa có **Riot Vanguard**, Riot Client sẽ tự tải (~220 MB) → **khởi động lại máy 1 lần** là sẵn sàng thi đấu.

---

## Chạy tự động bằng tham số (tuỳ chọn)

```powershell
# Đổi thư mục gốc và không hỏi lại
.\2_Deploy_To_PC.ps1 -RiotRoot "D:\Riot Games" -NonInteractive

# Chỉ chép VALORANT hoặc chỉ chép LoL
.\2_Deploy_To_PC.ps1 -SkipLoL
.\2_Deploy_To_PC.ps1 -SkipValorant

# Không mở Riot Client sau khi chép
.\2_Deploy_To_PC.ps1 -NoLaunch
```
