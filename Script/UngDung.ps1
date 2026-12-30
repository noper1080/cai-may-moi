# Chọn và cài Steam, Valorant, NVIDIA App. Chạy bằng "2 - Cai ung dung.bat".
param([switch]$ChiNapHam)
$ErrorActionPreference = 'Stop'
$ThuMucApp = Join-Path (Split-Path -Parent $PSScriptRoot) 'App'

$APP = @(
  @{ Ten='Steam';      Mau='SteamSetup*.exe';       Hang='Valve';      ThamSo='/S'; Do='^Steam$' }
  @{ Ten='Valorant';   Mau='Install VALORANT*.exe'; Hang='Riot Games'; ThamSo='';   Do='^VALORANT' }
  @{ Ten='NVIDIA App'; Mau='NVIDIA_app*.exe';       Hang='NVIDIA';     ThamSo='';   Do='^NVIDIA App' }
)

function Get-DaCai([string]$Do) {
  $k = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
  Get-ItemProperty $k -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -match $Do } | Select-Object -First 1
}
function Test-Mang {
  try { (Invoke-WebRequest 'http://www.msftconnecttest.com/connecttest.txt' -UseBasicParsing -TimeoutSec 8).Content -match 'Microsoft Connect Test' } catch { $false }
}
function Test-CoNvidia { [bool](Get-CimInstance Win32_PnPEntity -Filter "PNPDeviceID LIKE 'PCI\\VEN_10DE%'" | Where-Object { ($_.CompatibleID -join ' ') -match 'CC_030[02]' }) }
function Start-CaiDat([string]$File, [string]$ThamSo) {
  $p = @{ FilePath = $File; PassThru = $true; Wait = $true }
  if ($ThamSo) { $p.ArgumentList = $ThamSo }
  (Start-Process @p).ExitCode
}
function Install-App($a) {
  Write-Host "`n--- $($a.Ten) ---" -ForegroundColor Cyan
  if (Get-DaCai $a.Do) { return 'ĐÃ CÓ SẴN' }
  if ($a.Ten -eq 'NVIDIA App' -and -not (Test-CoNvidia)) { return 'BỎ QUA: máy không có card NVIDIA' }
  $f = Get-ChildItem -LiteralPath $ThuMucApp -File | Where-Object Name -like $a.Mau | Sort-Object LastWriteTime | Select-Object -Last 1
  if (-not $f) { return 'LỖI: thiếu bộ cài trong thư mục App' }
  $s = Get-AuthenticodeSignature -LiteralPath $f.FullName
  if ($s.Status -ne 'Valid' -or $s.SignerCertificate.Subject -notmatch $a.Hang) { return "LỖI: chữ ký bộ cài không hợp lệ ($($s.Status)), không chạy" }
  Write-Host $(if ($a.ThamSo) { 'Đang cài tự động, bấm Yes nếu Windows hỏi quyền...' } else { 'Cửa sổ cài đặt sẽ mở ra. Hãy làm theo rồi ĐÓNG nó lại để script chạy tiếp.' })
  try { $ma = Start-CaiDat $f.FullName $a.ThamSo } catch { return "LỖI: $($_.Exception.Message)" }
  if (Get-DaCai $a.Do) { 'ĐẠT' } else { "CHƯA XÁC NHẬN ĐƯỢC (mã $ma): hãy kiểm tra lại ứng dụng này" }
}
function Invoke-UngDung([string]$Chon) {
  $ds = switch ($Chon) { '1' { $APP[0] } '2' { $APP[1] } '3' { $APP[2] } '4' { $APP } default { return } }
  if (-not (Test-Mang)) { Write-Host 'Máy chưa có mạng. Hãy kết nối internet rồi thử lại.' -ForegroundColor Red; return }
  $kq = foreach ($a in $ds) { [pscustomobject]@{ Ten = $a.Ten; KQ = @(Install-App $a)[-1] } }
  Write-Host "`n========== KẾT QUẢ ==========" -ForegroundColor Cyan
  foreach ($k in $kq) { Write-Host ('  {0,-12} {1}' -f $k.Ten, $k.KQ) -ForegroundColor $(if ($k.KQ -like 'LỖI*') { 'Red' } elseif ($k.KQ -match '^ĐẠT|^ĐÃ CÓ') { 'Green' } else { 'Yellow' }) }
}

if ($ChiNapHam) { return }
$host.UI.RawUI.WindowTitle = 'Cai ung dung'
while ($true) {
  Write-Host "`nCÀI ỨNG DỤNG (cần mạng, đừng rút ổ di động khi đang cài)" -ForegroundColor Cyan
  Write-Host "  1. Steam`n  2. Valorant`n  3. NVIDIA App`n  4. Cả ba`n  0. Thoát"
  $c = (Read-Host 'Chọn số rồi bấm Enter').Trim()
  if ($c -eq '0') { break }
  if ($c -notin '1','2','3','4') { Write-Host 'Chỉ nhập số từ 0 đến 4.' -ForegroundColor Yellow; continue }
  Invoke-UngDung $c
}
