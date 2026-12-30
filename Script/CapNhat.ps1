# Cập nhật Windows 11 23H2 (qua ISO 25H2)/24H2/25H2 lên 26H2 + vá .NET + driver NVIDIA.
# Chạy bằng "1 - Cap nhat Windows.bat". Không cần sửa gì trừ bảng $GOI khi đổi bộ cài.
param([switch]$TiepTuc, [switch]$DuPhong, [switch]$TuDuPhong, [switch]$ChiNapHam)
$ErrorActionPreference = 'Stop'

# ===== BỘ CÀI (đổi bản mới thì sửa Mau = tên file, Sha = mã SHA256) =====
$GOI = @{
  ISO = @{ Ten='Bộ cài Windows 11 25H2 (cho máy 23H2)'; Mau='Win11_25H2_English_x64*.iso'; Sha='D141F6030FED50F75E2B03E1EB2E53646C4B21E5386047CB860AF5223F102A32' }
  LCU = @{ Ten='KB5143899 (bản cập nhật chính)'; Mau='*kb5143899-x64*.msu'; Sha='9E2EA74F98FF9C26788D9CF313F7F1666EBAA59B3410B0BAF5F7BFA2031B12FF' }
  NEN = @{ Ten='KB5043080 (bản nền)';            Mau='*kb5043080-x64*.msu'; Sha='819632610A101AF11C72907FB13FF05B5FB4222C0E263EE9A03BCC1D1D5F26A4' }
  DP  = @{ Ten='KB5132061 (dự phòng)';           Mau='*kb5132061-x64*.msu'; Sha='8966A4EA203519C0E082DC1193580B723EC86E21BD72009AC9781E8014AE798B' }
  EKB = @{ Ten='KB5121794 (lên 26H2)';           Mau='*kb5121794-x64*.msu'; Sha='BF43EB13B7EBDE920C2201473BFD5C531B45E0F46ACD8E0843F27F9744FB4B43' }
  NET = @{ Ten='KB5137299 (vá .NET)';            Mau='*kb5137299-x64*.msu'; Sha='CE24BA9600F2CBE80ECFB77F62B7ACE19F65B5FA4AFC8C0B93C26909716FB111' }
  NV  = @{ Ten='Driver NVIDIA 621.47';           Mau='621.47-*.exe';        Sha='8B85D8D1B3012B98B153FA7709E807656C44FDCCF7EA470F68B02399CD8D7CD5' }
}
$UBR_LCU   = 10253                     # số bản vá sau khi cài KB5143899
$BUILD_MOI = 26300                     # 26H2
$SSU_CAN   = [version]'26100.9971.0.0' # servicing stack tối thiểu của KB5143899
$KB_NET    = 'KB5137299'
$KHO_HONG  = -2146498511               # 0x800F0831: kho Windows thiếu gói, bản dự phòng cũng không cứu được
$NV_MOI    = [version]'621.47'
$TRONG_GB  = 30
$TRONG_GB_ISO = 70                     # máy 23H2: thêm ISO, bản Windows mới và Windows.old
$ISO_NGU   = '0409'                    # ISO tiếng Anh (Mỹ); khác ngôn ngữ thì không giữ được ứng dụng
$ISO_BAN   = 'Core','CoreN','CoreSingleLanguage','Education','EducationN','Professional','ProfessionalN','ProfessionalEducation','ProfessionalEducationN','ProfessionalWorkstation','ProfessionalWorkstationN'

$Goc     = 'C:\CaiMayMoi'
$Nguon   = Split-Path -Parent $PSScriptRoot
$TenTask = 'CaiMayMoi_TiepTuc'
$FileDuPhong = "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\Startup\CaiMayMoi_TiepTuc.cmd"
$CoReg   = 'SOFTWARE\CaiMayMoi_ChoKhoiDong'
$script:FileLog = $null

# ===== GHI LOG, TRẠNG THÁI =====
function Ghi([string]$Chu, [string]$Mau = 'Gray') {
  Write-Host $Chu -ForegroundColor $Mau
  if ($script:FileLog) { Add-Content -LiteralPath $script:FileLog -Encoding UTF8 -Value ('{0:dd/MM/yyyy HH:mm:ss}  {1}' -f (Get-Date), $Chu) }
}
function Save-TrangThai($t) { $t | ConvertTo-Json | Set-Content -LiteralPath "$Goc\trangthai.json" -Encoding UTF8 }
function Read-TrangThai {
  $t = @{}; $f = "$Goc\trangthai.json"
  if (Test-Path -LiteralPath $f) { (Get-Content -LiteralPath $f -Raw -Encoding UTF8 | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $t[$_.Name] = $_.Value } }
  $t
}
function Get-CacO([string]$Dau) {   # ổ di động có thể đổi chữ cái: thử cùng đường dẫn trên mọi ổ đĩa
  @($Dau) + @([IO.DriveInfo]::GetDrives() | Where-Object IsReady | ForEach-Object { $_.Name.Substring(0,1) + $Dau.Substring(1) })
}
function Copy-LogVeO($t) {
  if (-not $t.Nguon -or -not $script:FileLog) { return }
  foreach ($d in (Get-CacO $t.Nguon)) {
    if (Test-Path -LiteralPath "$d\Script\CapNhat.ps1") {
      try {
        New-Item -ItemType Directory -Force -Path "$d\Log" | Out-Null
        Copy-Item -LiteralPath $script:FileLog -Destination "$d\Log\" -Force
        return
      } catch { Write-Host "Chưa chép được log về ổ di động: $($_.Exception.Message)" -ForegroundColor Yellow }
    }
  }
}

# ===== ĐỌC THÔNG TIN MÁY (chỉ đọc) =====
function Get-Ssu {
  $k = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\Packages'
  $v = Get-ChildItem $k -ErrorAction SilentlyContinue |
    Where-Object { $_.PSChildName -like 'Package_for_ServicingStack*' -and $_.GetValue('CurrentState') -eq 112 } |
    ForEach-Object { [version]($_.PSChildName -split '~')[-1] } | Sort-Object | Select-Object -Last 1
  if ($v) { $v } else { [version]'0.0' }
}
function Get-NvidiaVer([string]$v) {   # 32.0.16.2147 -> 621.47
  $s = $v -replace '\D', ''
  if ($s.Length -lt 5) { return [version]'0.0' }
  $s = $s.Substring($s.Length - 5); [version]('{0}.{1}' -f $s.Substring(0,3), $s.Substring(3))
}
function Get-BanQuyen {   # chỉ đọc trạng thái, không đụng tới key hay kích hoạt
  try {
    $p = Get-CimInstance SoftwareLicensingProduct -OperationTimeoutSec 60 -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL AND LicenseDependsOn IS NULL" | Select-Object -First 1
    if ($p.LicenseStatus -eq 1) { return @{ Dat = $true; Chu = "đã kích hoạt ($(($p.Description -split ', ')[-1]))" } }
    $bios = "$((Get-CimInstance SoftwareLicensingService -OperationTimeoutSec 60).OA3xOriginalProductKeyDescription)".Trim()
    $bios = if ($bios) { "BIOS có key: $bios" } else { 'BIOS không có key' }
    if (-not $p) { return @{ Dat = $false; Chu = "CHƯA kích hoạt, Windows chưa có key; $bios" } }
    @{ Dat = $false; Chu = "CHƯA kích hoạt (trạng thái $($p.LicenseStatus), mã 0x$('{0:X8}' -f $p.LicenseStatusReason)); $bios" }
  } catch { @{ Dat = $null; Chu = "không đọc được ($($_.Exception.Message))" } }
}
function Test-Rac([string]$s) { $s.Trim().Length -lt 4 -or $s -match 'O\.E\.M|Default|System (Serial|Product)|None|Not |N/A|INVALID|^1234567|^0+$' }   # hãng để trống hoặc điền cho có
function Get-TenLog($m) {   # laptop: serial_tên máy; máy không có serial: model_tên máy
  $dau = if ($m.Serial) { $m.Serial } elseif (-not (Test-Rac $m.TenModel)) { $m.TenModel.Trim() } else { 'KhongCoSerial' }
  '{0}_{1}.txt' -f ($dau -replace '[^\w\-]+', '_'), $m.Ten
}
function Get-CauHinh {
  try {
    $cpu = "$((Get-CimInstance Win32_Processor | Select-Object -First 1).Name)".Trim() -replace '\s+', ' '
    $ram = [math]::Round((Get-CimInstance Win32_PhysicalMemory | Measure-Object Capacity -Sum).Sum / 1GB)
    "$cpu | RAM $ram GB"
  } catch { 'không đọc được' }
}
function Get-May {
  $c  = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
  $os = Get-CimInstance Win32_OperatingSystem
  $serial = "$((Get-CimInstance Win32_BIOS).SerialNumber)".Trim()
  if (Test-Rac $serial) { $serial = '' }
  $cs = Get-CimInstance Win32_ComputerSystem
  $gpu = @(Get-CimInstance Win32_PnPEntity -Filter "PNPDeviceID LIKE 'PCI\\VEN_10DE%'" | Where-Object { ($_.CompatibleID -join ' ') -match 'CC_030[02]' })
  $drv = Get-CimInstance Win32_VideoController | Where-Object { $_.PNPDeviceID -match 'VEN_10DE' -and $_.Name -match 'NVIDIA' } | Select-Object -First 1
  Add-Type -AssemblyName System.Windows.Forms
  @{
    Ten = $env:COMPUTERNAME; Serial = ($serial -replace '[^\w\-]', '_'); Model = "$($cs.Manufacturer) $($cs.Model)"; TenModel = "$($cs.Model)"; CauHinh = (Get-CauHinh)
    Arch = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment').PROCESSOR_ARCHITECTURE
    Ngu = "$((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Nls\Language').InstallLanguage)"; Edition = "$($c.EditionID)"
    LaMayTram = ($os.ProductType -eq 1)
    Build = [int]$c.CurrentBuild; UBR = [int]$c.UBR; BanWin = "$($c.DisplayVersion)"; Ssu = (Get-Ssu)
    CoNet = [bool](Get-HotFix -Id $KB_NET -ErrorAction SilentlyContinue)
    CoNvidia = ($gpu.Count -gt 0)
    NvTen = $(if ($drv) { $drv.Name } else { 'card NVIDIA chưa có driver' })
    NvVer = $(if ($drv) { Get-NvidiaVer $drv.DriverVersion } else { [version]'0.0' })
    BanQuyen = (Get-BanQuyen)
    TrongGB = [math]::Round((Get-PSDrive C).Free / 1GB, 1)
    ChoKhoiDong = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')
  }
}
function Test-DangDungPin { [Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus -eq 'Offline' }

# ===== THAY ĐỔI MÁY (khi giả lập, toàn bộ nhóm hàm này bị thay thế) =====
function Initialize-Goc {
  New-Item -ItemType Directory -Force -Path $Goc | Out-Null
  # Chỉ Administrators/SYSTEM được sửa, vì script trong đây chạy với quyền quản trị.
  & icacls.exe $Goc /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' /Q | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "Không đặt được quyền cho $Goc" }
}
function Register-TiepTuc {
  $u = [Security.Principal.WindowsIdentity]::GetCurrent().Name
  $a = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$Goc\CapNhat.ps1`" -TiepTuc"
  $g = New-ScheduledTaskTrigger -AtLogOn -User $u
  $g.Delay = 'PT15S'
  $p = New-ScheduledTaskPrincipal -UserId $u -LogonType Interactive -RunLevel Highest
  $s = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero)
  Register-ScheduledTask -TaskName $TenTask -Action $a -Trigger $g -Principal $p -Settings $s -Force | Out-Null
  # Lớp dự phòng: nếu tác vụ trên không chạy (từng gặp sau khi nâng bằng ISO), file này tự mở lại script.
  Set-Content -LiteralPath $FileDuPhong -Encoding ASCII -Value "@start `"`" powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$Goc\CapNhat.ps1`" -DuPhong"
}
function Unregister-TiepTuc {
  if (Test-Path -LiteralPath $FileDuPhong) { Remove-Item -LiteralPath $FileDuPhong -Force }
  if (Get-ScheduledTask -TaskName $TenTask -ErrorAction SilentlyContinue) { Unregister-ScheduledTask -TaskName $TenTask -Confirm:$false }
}
function Test-DangChay {
  try { [Threading.Mutex]::OpenExisting('Global\CaiMayMoi').Dispose(); $true }
  catch [UnauthorizedAccessException] { $true }   # cửa sổ kia chạy quyền quản trị
  catch { $false }
}
function Start-QuyenQuanTri { Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$Goc\CapNhat.ps1`" -TiepTuc -TuDuPhong" }
function Invoke-DuPhong([int]$Cho = 60) {
  Start-Sleep $Cho   # nhường cho tác vụ chính
  if ((Test-Path -LiteralPath $FileDuPhong) -and (Test-Path -LiteralPath "$Goc\trangthai.json") -and -not (Test-DangChay)) { Start-QuyenQuanTri }
}
# Khóa registry "volatile" tự biến mất khi khởi động lại, nên biết chắc máy đã khởi động lại hay chưa.
function Set-CoKhoiDong  { [Microsoft.Win32.Registry]::LocalMachine.CreateSubKey($CoReg, 'ReadWriteSubTree', 'Volatile').Close() }
function Test-CoKhoiDong { Test-Path "HKLM:\$CoReg" }
function Restart-Windows { & shutdown.exe /r /t 0 }
function Invoke-Dism([string]$File) {
  & dism.exe /Online /Add-Package "/PackagePath:$File" /NoRestart | Out-Host
  $LASTEXITCODE
}
function Invoke-IsoSetup([string]$File) {
  # Nâng cấp tại chỗ, giữ dữ liệu và ứng dụng. /quiet không hiện cửa sổ nên tự in tiến độ.
  Mount-DiskImage -ImagePath $File -Access ReadOnly | Out-Null
  try {
    $o = $null
    for ($i = 0; $i -lt 15 -and -not $o; $i++) { Start-Sleep 1; $o = (Get-DiskImage -ImagePath $File | Get-Volume).DriveLetter }
    if (-not $o) { throw 'Không mở được file ISO.' }
    $p = Start-Process -FilePath "$($o):\setup.exe" -ArgumentList '/auto upgrade /quiet /eula accept /dynamicupdate disable /compat ignorewarning /showoobe none /noreboot' -PassThru
    $null = $p.Handle
    $bd = Get-Date
    while (-not $p.HasExited -or (Get-Process SetupHost, setupprep -ErrorAction SilentlyContinue)) {
      $pt = (Get-ItemProperty 'HKLM:\SYSTEM\Setup\MoSetup\Volatile' -ErrorAction SilentlyContinue).SetupProgress
      Write-Host -NoNewline ("`r  Đã chạy {0} phút{1}      " -f [int]((Get-Date) - $bd).TotalMinutes, $(if ($null -ne $pt) { ", tiến độ $pt%" }))
      Start-Sleep 5
    }
    Write-Host ''
    $p.ExitCode
  } finally { Dismount-DiskImage -ImagePath $File | Out-Null }
}
function Invoke-NvidiaSetup([string]$File) {
  $p = Start-Process -FilePath $File -ArgumentList '-s', '-noreboot' -PassThru
  $null = $p.Handle
  if (-not $p.WaitForExit(40 * 60000)) { return -1 }
  # Trình cài có thể tách sang setup.exe khác: chờ nó xong hẳn.
  $het = (Get-Date).AddMinutes(30)
  while ((Get-Date) -lt $het -and (Get-Process setup -ErrorAction SilentlyContinue | Where-Object { $_.Path -match 'NVIDIA' })) { Start-Sleep 5 }
  $p.ExitCode
}
function Set-KhongNgu {
  Add-Type -Namespace W -Name Ngu -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);'
  [void][W.Ngu]::SetThreadExecutionState([uint32]2147483649)
}
function Wait-DemNguoc([int]$Giay = 60) {   # $true = khởi động lại, $false = hoãn
  Write-Host ''
  Write-Host 'Lưu lại việc đang làm. Bấm ENTER để khởi động lại ngay, bấm H để hoãn.' -ForegroundColor Yellow
  for ($i = $Giay; $i -gt 0; $i--) {
    Write-Host -NoNewline "`rTự khởi động lại sau $i giây...   "
    for ($j = 0; $j -lt 10; $j++) {
      try { if ([Console]::KeyAvailable) { $k = [Console]::ReadKey($true).Key; if ($k -eq 'H') { Write-Host ''; return $false }; if ($k -eq 'Enter') { Write-Host ''; return $true } } } catch {}
      Start-Sleep -Milliseconds 100
    }
  }
  Write-Host ''; $true
}

# ===== CHÉP BỘ CÀI SANG Ổ C =====
function Find-Nguon { Get-CacO $Nguon | Where-Object { Test-Path -LiteralPath "$_\Script\CapNhat.ps1" } | Select-Object -First 1 }
function Wait-Nguon([int]$Giay = 60) {   # lỏng dây: chờ Windows nhận lại ổ di động
  Start-Sleep 3
  for ($i = 0; $i -lt $Giay -and -not (Find-Nguon); $i++) { Write-Host -NoNewline "`r  Chưa thấy ổ di động, hãy cắm lại... $($Giay - $i) giây   "; Start-Sleep 1 }
}
function Find-Goi([string]$Ma, [string]$Tu) { Get-ChildItem -LiteralPath $Tu -File | Where-Object Name -like $GOI[$Ma].Mau | Select-Object -First 1 }
function Test-Goi([string]$File, [string]$Ma) { (Test-Path -LiteralPath $File) -and (Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -eq $GOI[$Ma].Sha }
function Get-GoiTrenC([string]$Ma, [string]$ThuMuc = $Ma) {
  if (Test-Path -LiteralPath "$Goc\$ThuMuc") { Get-ChildItem -LiteralPath "$Goc\$ThuMuc" -File | Where-Object Name -like $GOI[$Ma].Mau | Select-Object -First 1 }
}
function Copy-Goi([string]$Ma) {   # $false = thiếu file; lỗi chép thì tự thử lại 3 lần
  $dich = "$Goc\$Ma"; $ten = $GOI[$Ma].Ten; $loi = ''; $so = 0
  for ($lan = 0; $lan -le 3; $lan++) {
    if ($lan) {
      Ghi "  LỖI CHÉP: $loi" 'Yellow'
      Ghi "  Kiểm tra lại dây/cổng USB. Tự thử lại lần $lan/3..." 'Yellow'
      Wait-Nguon
    }
    $hong = $false
    try {
      $tu = Find-Nguon
      if (-not $tu) { $loi = 'không thấy ổ di động'; continue }
      $f = Find-Goi $Ma $tu
      if (-not $f) { return $false }
      $file = "$dich\$($f.Name)"
      if (Test-Goi $file $Ma) { return $true }
      if (-not $lan) { Ghi "  Đang chép $ten  -  $([math]::Round($f.Length / 1MB)) MB" }
      New-Item -ItemType Directory -Force -Path $dich | Out-Null
      # Bản trên C đã sai mã kiểm tra: xóa đi, vì robocopy bỏ qua file trùng cỡ và ngày.
      if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force }
      & robocopy.exe $f.DirectoryName $dich $f.Name /J /R:1 /W:2 /NJH /NJS /NDL /NC /NS | Tee-Object -Variable ra | Out-Host
      $kq = $LASTEXITCODE
      if ($kq -lt 8) {
        if (Test-Goi $file $Ma) { return $true }
        $hong = $true
      } else {
        $loi = "robocopy $kq"
        $ra = @($ra | ForEach-Object { "$_".Trim() } | Where-Object { $_ })
        for ($i = $ra.Count - 1; $i -ge 0; $i--) {
          if ($ra[$i] -match '(\d+) \(0x[0-9A-Fa-f]{8}\)') { $so = [int]$matches[1]; $loi += " | $($ra[$i]) | $($ra[$i + 1])"; break }
        }
      }
    } catch { $loi = $_.Exception.Message }
    if ($hong) { throw "File $($f.Name) bị hỏng hoặc không đúng bản. Hãy tải lại file này." }
    if ($so -eq 112) { throw "Ổ C hết chỗ khi chép $ten. Hãy dọn bớt ổ C." }
  }
  throw "Chép $ten thất bại sau 4 lần, hãy đổi cổng USB hoặc dây cáp. Lỗi cuối: $loi"
}
function Copy-BoCai($Can, $t, $BatBuoc) {
  Ghi ''; Ghi 'CHÉP BỘ CÀI SANG Ổ C (đừng rút ổ di động)' 'Cyan'
  Copy-Item -LiteralPath "$Nguon\Script\CapNhat.ps1" -Destination "$Goc\CapNhat.ps1" -Force
  foreach ($ma in $Can) {
    if (-not (Copy-Goi $ma)) {
      if ($ma -in $BatBuoc) { throw "Thiếu file $($GOI[$ma].Ten) trong $Nguon" }
      Ghi "  THIẾU FILE $($GOI[$ma].Ten): sẽ bỏ qua phần này" 'Yellow'
      $t["Thieu$ma"] = $true
    }
  }
  # Bản nền phải nằm cạnh bản chính để DISM tự lấy khi cần; mỗi bản chính một thư mục riêng.
  $nen = Get-GoiTrenC 'NEN'
  if ($nen) {
    foreach ($ma in 'LCU','DP') {
      if ((Test-Path -LiteralPath "$Goc\$ma") -and -not (Test-Path -LiteralPath "$Goc\$ma\$($nen.Name)")) {
        New-Item -ItemType HardLink -Path "$Goc\$ma\$($nen.Name)" -Value $nen.FullName | Out-Null
      }
    }
  }
  $t.DaChep = $true
  Ghi 'ĐÃ CHÉP XONG. Có thể rút ổ di động để cắm sang máy khác.' 'Green'
  Ghi '(Nếu rút, log của máy này nằm ở C:\CaiMayMoi\Log)'
}

# ===== CÀI =====
function Format-Ma([int]$m) { if ($m -lt 0) { '0x{0:X8}' -f $m } else { "$m" } }
function Install-Goi([string]$Ma) {
  $f = Get-GoiTrenC $Ma
  if (-not $f) { throw "Không thấy $($GOI[$Ma].Ten) trên ổ C. Cắm ổ di động và chạy lại file 1." }
  Ghi ''; Ghi "ĐANG CÀI $($GOI[$Ma].Ten) - có thể mất nhiều phút, đừng tắt máy" 'Cyan'
  $ma2 = @(Invoke-Dism $f.FullName)[-1]
  Ghi "  Kết quả DISM: $(Format-Ma $ma2)"
  $ma2
}
function Restart-VaTiepTuc($t, [string]$LyDo) {
  Ghi ''; Ghi "CẦN KHỞI ĐỘNG LẠI: $LyDo" 'Yellow'
  Ghi 'Sau khi khởi động lại, bạn chỉ cần đăng nhập, phần còn lại tự chạy tiếp.'
  Save-TrangThai $t
  Register-TiepTuc
  Set-CoKhoiDong
  Copy-LogVeO $t
  if (Wait-DemNguoc) { Restart-Windows; 'KHOIDONG' }
  else { Ghi 'Đã hoãn. Lần khởi động lại tới máy sẽ tự chạy tiếp.' 'Yellow'; 'HOAN' }
}
function Get-LyDoIso([int]$m) {
  switch ('0x{0:X8}' -f $m) {
    '0xC1900200' { 'máy không đạt yêu cầu phần cứng của Windows 11' }
    '0xC1900202' { 'máy không đạt yêu cầu phần cứng của Windows 11' }
    '0xC1900204' { 'không giữ được ứng dụng (khác ngôn ngữ hoặc phiên bản Windows)' }
    '0xC1900208' { 'có ứng dụng hoặc driver không tương thích' }
    '0xC190020E' { 'ổ C không đủ chỗ' }
    default { 'xem log của bộ cài' }
  }
}
function Invoke-NangIso($t) {   # chỉ dùng cho máy 23H2
  $f = Get-GoiTrenC 'ISO'
  if (-not $f) { throw 'Không thấy ISO 25H2 trên ổ C. Cắm ổ di động và chạy lại file 1.' }
  Save-TrangThai $t
  Register-TiepTuc   # phải tạo TRƯỚC khi chạy bộ cài thì mới được mang sang Windows mới
  Ghi ''; Ghi 'ĐANG NÂNG 23H2 LÊN 25H2 (giữ dữ liệu và ứng dụng) - rất lâu, đừng tắt máy' 'Cyan'
  $r = @(Invoke-IsoSetup $f.FullName)[-1]
  Ghi "  Kết quả bộ cài Windows: $(Format-Ma $r)"
  if ($r -in 0, 3010) {
    $t.DaISO = $true
    return Restart-VaTiepTuc $t 'đã chuẩn bị xong bản 25H2. Lần này máy tự khởi động lại vài lần và rất lâu, ĐỪNG TẮT MÁY'
  }
  Stop-VoiLoi $t "Bộ cài 25H2 không chạy được ($(Format-Ma $r)): $(Get-LyDoIso $r)." 'Gửi log này để xem tiếp. Chi tiết lỗi: C:\$WINDOWS.~BT\Sources\Panther\setuperr.log'
}
function Stop-BanVaLoi($t, [string]$LyDo) {
  Stop-VoiLoi $t $LyDo 'Chạy Windows Update qua mạng, hoặc Settings > System > Recovery > Reinstall now, rồi chạy lại file 1. Chi tiết lỗi: C:\Windows\Logs\DISM\dism.log'
}
function Stop-KhoHong($t, [string]$Ten) {
  Stop-VoiLoi $t "Không cài được $Ten (0x800F0831): kho Windows trên máy bị thiếu gói, không phải do bộ cài." 'NỐI MẠNG và cắm sạc, vào Settings > System > Recovery > Reinstall now (giữ file và ứng dụng), xong chạy lại file 1. Chi tiết lỗi: C:\Windows\Logs\CBS\CBS.log'
}
function Stop-VoiLoi($t, [string]$LyDo, [string]$GoiY) {
  Ghi ''; Ghi "DỪNG: $LyDo" 'Red'
  if ($GoiY) { Ghi "Cách xử lý: $GoiY" 'Yellow' }
  Unregister-TiepTuc
  Copy-LogVeO $t
  'DUNG'
}
function Show-KetQua($m, $t) {
  $kq = New-Object Collections.ArrayList
  function Them($a, $b, $c) { [void]$kq.Add([pscustomobject]@{ Muc=$a; KQ=$b; ChiTiet=$c }) }
  $winDat = $m.Build -ge $BUILD_MOI -and $m.UBR -ge $UBR_LCU
  Them 'Windows 26H2' $(if ($winDat) {'ĐẠT'} else {'LỖI'}) "$($m.BanWin) ($($m.Build).$($m.UBR))"
  if ($m.CoNet) { Them 'Vá .NET' 'ĐẠT' $KB_NET }
  elseif ($t.ThieuNET) { Them 'Vá .NET' 'LỖI' 'Thiếu file, CHƯA vá .NET' }
  elseif ($t.MaNET -eq -2146498530) { Them 'Vá .NET' 'BỎ QUA' 'Windows báo không áp dụng cho máy này (có thể đã có bản mới hơn)' }
  else { Them 'Vá .NET' 'LỖI' "CHƯA vá, mã lỗi $(if ($null -ne $t.MaNET) { Format-Ma $t.MaNET } else { 'không có' })" }
  if (-not $m.CoNvidia) { Them 'Driver NVIDIA' 'BỎ QUA' 'Máy không có card NVIDIA' }
  elseif ($m.NvVer -ge $NV_MOI) { Them 'Driver NVIDIA' 'ĐẠT' "$($m.NvTen) - $($m.NvVer)" }
  elseif ($t.ThieuNV) { Them 'Driver NVIDIA' 'LỖI' 'Thiếu file driver' }
  else { Them 'Driver NVIDIA' 'LỖI' "$($m.NvTen) - đang là $($m.NvVer), mã $($t.MaNV). Card quá cũ có thể không được hỗ trợ" }
  # Bản quyền chỉ cảnh báo, không tính là lỗi: máy chưa nối mạng thì chưa kích hoạt là bình thường.
  if ($m.BanQuyen.Dat) { Them 'Bản quyền Win' 'ĐẠT' $m.BanQuyen.Chu }
  else { Them 'Bản quyền Win' 'CHÚ Ý' "$($m.BanQuyen.Chu). $(if ($t.BanQuyenDau -and $m.BanQuyen.Dat -eq $false) { 'LÚC ĐẦU ĐÃ KÍCH HOẠT, báo lại để kiểm tra' } else { 'Nối mạng vài phút rồi xem lại Settings > System > Activation' })" }

  Ghi ''; Ghi '==================== KẾT QUẢ ====================' 'Cyan'
  foreach ($k in $kq) { Ghi ('  {0,-15} {1,-7} {2}' -f $k.Muc, $k.KQ, $k.ChiTiet) $(@{ 'ĐẠT'='Green'; 'LỖI'='Red'; 'BỎ QUA'='Yellow'; 'CHÚ Ý'='Yellow' }[$k.KQ]) }
  $loi = @($kq | Where-Object KQ -eq 'LỖI').Count
  Unregister-TiepTuc
  if ($loi) { Ghi "CÒN $loi MỤC LỖI. Có thể cắm ổ di động và chạy lại file 1 để thử lại." 'Red' }
  else {
    # Chỉ xóa đúng những gì script này đã tạo; giữ lại Log.
    foreach ($x in 'ISO','LCU','NEN','DP','EKB','NET','NV','CapNhat.ps1','trangthai.json') {
      if (Test-Path -LiteralPath "$Goc\$x") { Remove-Item -LiteralPath "$Goc\$x" -Recurse -Force -ErrorAction SilentlyContinue }
    }
    Ghi 'MÁY ĐÃ XONG.' 'Green'
  }
  Copy-LogVeO $t
  if ($loi) { 'XONG_CO_LOI' } else { 'XONG' }
}

# ===== QUY TRÌNH =====
function Invoke-CapNhat([bool]$LaTiepTuc) {
  Initialize-Goc
  New-Item -ItemType Directory -Force -Path "$Goc\Log" | Out-Null
  $m = Get-May
  $script:FileLog = "$Goc\Log\$(Get-TenLog $m)"
  $t = Read-TrangThai
  $chuaKhoiDong = Test-CoKhoiDong
  if (-not $LaTiepTuc -and -not $chuaKhoiDong) { $t = @{} }   # bấm tay = thử lại từ đầu
  if (-not $LaTiepTuc) { $t.Nguon = $Nguon; Save-TrangThai $t }

  Ghi ''; Ghi '=================================================' 'Cyan'
  Ghi "Cách chạy: $(if ($TuDuPhong) { 'tự mở lại (lớp dự phòng)' } elseif ($LaTiepTuc) { 'tự mở lại' } else { 'bấm file 1' })"
  Ghi "Máy: $($m.Model) | $($m.Ten) | Serial $(if ($m.Serial) { $m.Serial } else { 'không có' })"
  Ghi "Cấu hình: $($m.CauHinh)"
  Ghi "Windows: $($m.BanWin) build $($m.Build).$($m.UBR) $($m.Arch) | Servicing stack $($m.Ssu)"
  Ghi "Card: $(if ($m.CoNvidia) { "$($m.NvTen), driver $($m.NvVer)" } else { 'không có NVIDIA' }) | Ổ C trống $($m.TrongGB) GB"
  Ghi "Bản quyền Windows: $($m.BanQuyen.Chu)"
  if ($null -eq $t.BanQuyenDau) { $t.BanQuyenDau = $m.BanQuyen.Dat }

  if ($chuaKhoiDong) { return Restart-VaTiepTuc $t 'bước trước đã cài xong nhưng máy chưa khởi động lại' }
  if ($m.Arch -ne 'AMD64') { return Stop-VoiLoi $t "Máy dùng chip $($m.Arch), bộ cài này chỉ dành cho Intel/AMD (x64). Chưa cài gì." '' }
  if (-not $m.LaMayTram) { return Stop-VoiLoi $t 'Đây là Windows Server, không hỗ trợ. Chưa cài gì.' '' }
  $la23 = $m.Build -eq 22631
  if ($la23) {
    if ($t.DaISO) { return Stop-VoiLoi $t 'Đã chạy bộ cài 25H2 nhưng máy vẫn ở 23H2 (Windows đã tự quay về bản cũ).' 'Cập nhật BIOS và driver từ hãng máy, rút bớt thiết bị USB, rồi chạy lại file 1. Chi tiết lỗi: C:\$WINDOWS.~BT\Sources\Rollback\setuperr.log' }
    if ($m.Ngu -ne $ISO_NGU) { return Stop-VoiLoi $t "Windows trên máy cài bằng ngôn ngữ mã $($m.Ngu), khác ISO tiếng Anh (Mỹ), nên không giữ được ứng dụng. Chưa cài gì." 'Dùng Windows Update, hoặc ISO đúng ngôn ngữ của máy.' }
    if ($m.Edition -notin $ISO_BAN) { return Stop-VoiLoi $t "ISO không có phiên bản Windows của máy này ($($m.Edition)). Chưa cài gì." 'Dùng Windows Update cho máy này.' }
  }
  elseif ($m.Build -lt 26100) { return Stop-VoiLoi $t "Windows $($m.BanWin) (build $($m.Build)) quá cũ, script chỉ hỗ trợ từ 23H2. Chưa cài gì." 'Nâng máy lên Windows 11 25H2 bằng ISO rồi chạy lại file 1.' }
  elseif ($m.Build -notin 26100, 26200, 26300) { return Stop-VoiLoi $t "Build $($m.Build) lạ hoặc mới hơn 26H2. Chưa cài gì." 'Dùng Windows Update cho máy này.' }

  # Việc còn thiếu được tính từ tình trạng thật của máy, không dựa vào lời hứa của bước trước.
  $canLCU = $la23 -or $m.UBR -lt $UBR_LCU
  $canEKB = $m.Build -lt $BUILD_MOI
  $canNET = -not $m.CoNet
  $canNV  = $m.CoNvidia -and $m.NvVer -lt $NV_MOI
  $can = @()
  if ($la23) { $can += 'ISO' }
  if ($canLCU) { $can += 'LCU','NEN'; if ($la23 -or $m.Ssu -lt $SSU_CAN) { $can += 'DP' } }
  if ($canEKB) { $can += 'EKB' }
  if ($canNET) { $can += 'NET' }
  if ($canNV)  { $can += 'NV' }
  if (-not $can -or $t.DaCuoi) { return Show-KetQua $m $t }

  while (Test-DangDungPin) { Write-Host -NoNewline "`rMáy đang chạy pin. Hãy CẮM SẠC, script tự chạy tiếp khi có điện...  " -ForegroundColor Yellow; Start-Sleep 3 }
  Set-KhongNgu

  if (-not $t.DaChep) {
    $canGB = if ($la23) { $TRONG_GB_ISO } else { $TRONG_GB }
    if ($m.TrongGB -lt $canGB) { return Stop-VoiLoi $t "Ổ C chỉ còn $($m.TrongGB) GB, cần ít nhất $canGB GB. Chưa cài gì." 'Dọn bớt ổ C rồi chạy lại.' }
    Copy-BoCai $can $t $(if ($la23) { 'ISO','LCU','EKB' } else { 'LCU','EKB' })
    Save-TrangThai $t
  }
  if ($m.ChoKhoiDong -and -not $t.DaKhoiDongTruoc) {
    $t.DaKhoiDongTruoc = $true
    return Restart-VaTiepTuc $t 'Windows đang chờ khởi động lại từ một bản cập nhật trước đó'
  }

  if ($la23) { return Invoke-NangIso $t }
  if (Test-Path -LiteralPath "$Goc\ISO") { Remove-Item -LiteralPath "$Goc\ISO" -Recurse -Force -ErrorAction SilentlyContinue }   # đã qua 23H2, trả lại 7 GB

  if ($canLCU) {
    if ($t.DaLCU) { return Stop-BanVaLoi $t "Đã cài $($GOI.LCU.Ten) nhưng sau khởi động lại máy vẫn ở build $($m.Build).$($m.UBR) (Windows đã hoàn tác)." }
    $r = Install-Goi 'LCU'
    if ($r -in 0, 3010) { $t.DaLCU = $true; return Restart-VaTiepTuc $t "đã cài $($GOI.LCU.Ten)" }
    if ($r -in 112, -2147024784) { return Stop-VoiLoi $t "Ổ C hết chỗ khi cài KB5143899 ($(Format-Ma $r))." 'Dọn bớt ổ C rồi chạy lại file 1.' }
    if ($r -eq $KHO_HONG) { return Stop-KhoHong $t 'KB5143899' }   # không thử bản dự phòng
    if (-not $t.DaDP -and (Get-GoiTrenC 'DP')) {
      Ghi '  Bản chính bị từ chối, thử bản dự phòng...' 'Yellow'
      $r2 = Install-Goi 'DP'
      if ($r2 -in 0, 3010) { $t.DaDP = $true; return Restart-VaTiepTuc $t "đã cài $($GOI.DP.Ten), sẽ cài lại bản chính" }
      if ($r2 -eq $KHO_HONG) { return Stop-KhoHong $t 'KB5132061' }
      return Stop-BanVaLoi $t "Không cài được KB5143899 ($(Format-Ma $r)) và bản dự phòng ($(Format-Ma $r2))."
    }
    return Stop-BanVaLoi $t "Không cài được KB5143899 ($(Format-Ma $r))."
  }

  if ($canEKB) {
    if ($t.DaEKB) { return Stop-VoiLoi $t "Đã cài $($GOI.EKB.Ten) nhưng máy vẫn ở build $($m.Build) sau khi khởi động lại." 'Chạy Windows Update qua mạng rồi chạy lại file 1.' }
    $r = Install-Goi 'EKB'
    if ($r -in 0, 3010) { $t.DaEKB = $true; return Restart-VaTiepTuc $t 'đã kích hoạt 26H2' }
    return Stop-VoiLoi $t "Không kích hoạt được 26H2 ($(Format-Ma $r))." 'Chạy Windows Update qua mạng rồi chạy lại file 1. Chi tiết lỗi: C:\Windows\Logs\DISM\dism.log'
  }

  # .NET hoặc driver lỗi thì vẫn làm tiếp phần kia, lỗi hiện ở bảng kết quả.
  $daCai = $false
  if ($canNET -and -not $t.ThieuNET) { $t.MaNET = Install-Goi 'NET'; if ($t.MaNET -in 0, 3010) { $daCai = $true } }
  if ($canNV -and -not $t.ThieuNV) {
    $f = Get-GoiTrenC 'NV'
    if (-not $f) { $t.ThieuNV = $true }
    else {
      Ghi ''; Ghi 'ĐANG CÀI DRIVER NVIDIA - màn hình có thể nháy đen vài lần' 'Cyan'
      $t.MaNV = @(Invoke-NvidiaSetup $f.FullName)[-1]
      Ghi "  Kết quả trình cài NVIDIA: $(Format-Ma $t.MaNV)"
      $daCai = $true
    }
  }
  $t.DaCuoi = $true
  if ($daCai) { return Restart-VaTiepTuc $t 'hoàn tất .NET và driver' }
  Save-TrangThai $t
  Show-KetQua (Get-May) $t
}

if ($ChiNapHam) { return }
if ($DuPhong) { Invoke-DuPhong; return }

$khoa = New-Object Threading.Mutex($false, 'Global\CaiMayMoi')
$giu = $false
try { $giu = $khoa.WaitOne(0) } catch [Threading.AbandonedMutexException] { $giu = $true }
if (-not $giu) { Write-Host 'Script đang chạy ở một cửa sổ khác.' -ForegroundColor Yellow; Start-Sleep 5; return }
$host.UI.RawUI.WindowTitle = 'Cap nhat Windows 26H2'
$kq = ''
try { $kq = @(Invoke-CapNhat ([bool]$TiepTuc))[-1] }
catch { $kq = Stop-VoiLoi (Read-TrangThai) "Lỗi: $($_.Exception.Message)" 'Sửa lỗi trên rồi chạy lại file 1.' }
finally { $khoa.ReleaseMutex() }
if ($kq -ne 'KHOIDONG') { [void](Read-Host "`nBấm Enter để đóng") }
