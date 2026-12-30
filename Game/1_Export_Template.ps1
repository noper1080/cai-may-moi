<#
.SYNOPSIS
    Xuat Riot Client va Metadata mau tu may goc sang thu muc SSD di dong de trien khai 30 may thi dau.
    Ho tro nhap thu muc cha chua tat ca game Riot (mac dinh: Enter = C:\Riot Games) va tuy chon nhap thu cong.
.PARAMETER RiotRoot
    Thu muc cha chua game Riot tren may mau (mac dinh: C:\Riot Games).
.PARAMETER TargetDir
    Thu muc dich tren o di dong (mac dinh: thu muc chua script nay).
.PARAMETER NonInteractive
    Chay khong hoi nguoi dung (dung tham so truyen vao hoac mac dinh).
#>
param(
    [string]$RiotRoot = "",
    [string]$TargetDir = "",
    [switch]$NonInteractive
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

function Clean-PathInput {
    param([string]$InputPath)
    if ($null -eq $InputPath) { return "" }
    $p = $InputPath.Trim().Trim('"').Trim("'")
    if ($p -match '^[A-Za-z]:\\$') { return $p }
    return $p.TrimEnd('\').TrimEnd('/')
}

function Read-PathWithDefault {
    param(
        [string]$Prompt,
        [string]$DefaultValue
    )
    $raw = Read-Host "$Prompt [Enter = $DefaultValue]"
    $val = Clean-PathInput $raw
    if ([string]::IsNullOrWhiteSpace($val)) {
        return $DefaultValue
    }
    return $val
}

function Invoke-RobocopySafe {
    param(
        [string]$Source,
        [string]$Destination,
        [string[]]$ExtraArgs = @()
    )
    if (-not (Test-Path -LiteralPath $Source)) {
        throw "Không tìm thấy thư mục nguồn: $Source"
    }
    if (-not (Test-Path -LiteralPath $Destination)) {
        New-Item -ItemType Directory -Path $Destination -Force | Out-Null
    }
    $rcArgs = @($Source, $Destination) + $ExtraArgs + @("/NP", "/NFL", "/NDL", "/NJH", "/NJS")
    & robocopy @rcArgs | Out-Null
    $code = $LASTEXITCODE
    if ($code -ge 8) {
        throw "Robocopy thất bại (mã lỗi $code): '$Source' -> '$Destination'"
    }
    return $code
}

Write-Host "=========================================================" -ForegroundColor Cyan
Write-Host "  XUẤT TEMPLATE RIOT CLIENT & METADATA CHO 30 MÁY THI ĐẤU" -ForegroundColor Cyan
Write-Host "=========================================================" -ForegroundColor Cyan
Write-Host ""

$defaultRiotRoot = if ($RiotRoot) { Clean-PathInput $RiotRoot } else { "C:\Riot Games" }
$defaultTargetDir = if ($TargetDir) { Clean-PathInput $TargetDir } else { Clean-PathInput $PSScriptRoot }

if (-not $NonInteractive) {
    $RiotRoot = Read-PathWithDefault -Prompt "[Bước 1] Thư mục cha chứa game Riot trên máy mẫu" -DefaultValue $defaultRiotRoot
    $RiotClientDir = Join-Path $RiotRoot "Riot Client"
    $TargetDir = Read-PathWithDefault -Prompt "[Bước 2] Thư mục đích trên ổ di động để xuất template" -DefaultValue $defaultTargetDir

    Write-Host ""
    Write-Host "Đường dẫn mặc định theo chuẩn Riot:" -ForegroundColor White
    Write-Host "  - Riot Client : $RiotClientDir"
    Write-Host "  - Đích xuất   : $TargetDir"
    $mode = Read-Host "Nhấn [Enter] dùng mặc định hoặc gõ [M] để nhập thủ công đường dẫn Riot Client"
    if ($mode -and $mode.Trim().ToUpper() -eq "M") {
        $RiotClientDir = Read-PathWithDefault -Prompt "Nhập đường dẫn Riot Client trên máy mẫu" -DefaultValue $RiotClientDir
    }

    Write-Host ""
    Write-Host "------------------ XÁC NHẬN THÔNG TIN ------------------" -ForegroundColor Yellow
    Write-Host "Riot Root (máy mẫu) : $RiotRoot"
    Write-Host "Riot Client         : $RiotClientDir"
    Write-Host "Thư mục đích        : $TargetDir"
    Write-Host "--------------------------------------------------------" -ForegroundColor Yellow
    [void](Read-Host "Nhấn [Enter] để bắt đầu xuất (Ctrl+C để huỷ)...")
} else {
    $RiotRoot = $defaultRiotRoot
    $RiotClientDir = Join-Path $RiotRoot "Riot Client"
    $TargetDir = $defaultTargetDir
}

if (-not (Test-Path -LiteralPath $TargetDir)) {
    New-Item -ItemType Directory -Path $TargetDir -Force | Out-Null
}

# 1. Dung Riot Client neu dang chay
$riotProcs = Get-Process -ErrorAction SilentlyContinue | Where-Object {
    $_.ProcessName -match "^(Riot Client|RiotClientServices|RiotClientCrashHandler|LeagueClient|VALORANT)"
}
if ($riotProcs) {
    Write-Host "[1/5] Phát hiện Riot Client / game đang chạy. Đang yêu cầu đóng..." -ForegroundColor Yellow
    Stop-Process -Name "Riot Client", "RiotClientCrashHandler", "RiotClientServices" -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    $stillRunning = Get-Process -ErrorAction SilentlyContinue | Where-Object {
        $_.ProcessName -match "^(Riot Client|RiotClientServices|RiotClientCrashHandler)$"
    }
    if ($stillRunning) {
        Write-Warning "Vẫn còn tiến trình Riot đang chạy (có thể do quyền Admin). Nếu lỗi khoá file hãy đóng thủ công hoặc chạy PowerShell as Admin."
    } else {
        Write-Host "      Đã đóng xong các tiến trình Riot Client." -ForegroundColor Green
    }
} else {
    Write-Host "[1/5] Không có tiến trình Riot nào đang chạy." -ForegroundColor Green
}

# 2. Xuat thu muc Riot Client
Write-Host "[2/5] Đang chép Riot Client -> '$TargetDir\Riot Client'..." -ForegroundColor Cyan
if (-not (Test-Path -LiteralPath "$RiotClientDir\RiotClientServices.exe")) {
    throw "Không tìm thấy RiotClientServices.exe tại: $RiotClientDir"
}
$code = Invoke-RobocopySafe -Source $RiotClientDir -Destination (Join-Path $TargetDir "Riot Client") -ExtraArgs @("/MIR", "/MT:8", "/R:2", "/W:1")
Write-Host "      Hoàn tất (robocopy exit code: $code)." -ForegroundColor Green

# 3. Xuat RiotClientInstalls.json va Metadata
Write-Host "[3/5] Đang xuất Metadata_Template..." -ForegroundColor Cyan
$programDataRiot = "C:\ProgramData\Riot Games"
$metaTplDir = Join-Path $TargetDir "Metadata_Template"
$metaTplSub = Join-Path $metaTplDir "Metadata"
if (-not (Test-Path -LiteralPath $metaTplSub)) {
    New-Item -ItemType Directory -Path $metaTplSub -Force | Out-Null
}

$installsJson = Join-Path $programDataRiot "RiotClientInstalls.json"
if (Test-Path -LiteralPath $installsJson) {
    Copy-Item -LiteralPath $installsJson -Destination (Join-Path $metaTplDir "RiotClientInstalls.json") -Force
    Write-Host "      Đã chép RiotClientInstalls.json." -ForegroundColor Green
} else {
    Write-Warning "Không tìm thấy $installsJson"
}

$srcMeta = Join-Path $programDataRiot "Metadata"
$exportedProducts = @()

# Metadata\Riot Client (loai bo lockfile va Riot Client.settings.yaml rieng cua may mau)
$rcMetaSrc = Join-Path $srcMeta "Riot Client"
if (Test-Path -LiteralPath $rcMetaSrc) {
    $rcMetaDst = Join-Path $metaTplSub "Riot Client"
    $code = Invoke-RobocopySafe -Source $rcMetaSrc -Destination $rcMetaDst -ExtraArgs @("/MIR", "/MT:4", "/R:2", "/W:1", "/XF", "lockfile", "*.lockfile", "Riot Client.settings.yaml")
    Write-Host "      Đã xuất Metadata\Riot Client (bỏ qua lockfile & settings riêng, code: $code)." -ForegroundColor Green
} else {
    Write-Warning "Không tìm thấy Metadata\Riot Client"
}

# Metadata cac game
foreach ($prod in @("valorant.live", "league_of_legends.live", "league_of_legends.live.game_patch")) {
    $pSrc = Join-Path $srcMeta $prod
    if (Test-Path -LiteralPath $pSrc) {
        $pDst = Join-Path $metaTplSub $prod
        $code = Invoke-RobocopySafe -Source $pSrc -Destination $pDst -ExtraArgs @("/MIR", "/MT:4", "/R:2", "/W:1", "/XF", "lockfile", "*.lockfile")
        Write-Host "      Đã xuất Metadata\$prod (code: $code)." -ForegroundColor Green
        if ($prod -ne "league_of_legends.live.game_patch") {
            $exportedProducts += $prod
        }
    } else {
        if ($prod -ne "league_of_legends.live.game_patch") {
            Write-Host "      Bỏ qua Metadata\$prod (chưa có trên máy mẫu)." -ForegroundColor Yellow
        }
    }
}

# 4. Kiem tra thu muc bi long (nhan doi) trong TargetDir
Write-Host "[4/5] Kiểm tra lỗi lồng thư mục trong '$TargetDir'..." -ForegroundColor Cyan
$nestedIssues = @()
$nestedLoL = Join-Path $TargetDir "League of Legends\League of Legends"
$nestedVal = Join-Path $TargetDir "VALORANT\live\VALORANT"
if (Test-Path -LiteralPath $nestedLoL) { $nestedIssues += $nestedLoL }
if (Test-Path -LiteralPath $nestedVal) { $nestedIssues += $nestedVal }
if ($nestedIssues.Count -gt 0) {
    Write-Warning "PHÁT HIỆN THƯ MỤC BỊ NHÂN ĐÔI (LỒNG NHAU) TRONG SOURCE:"
    foreach ($item in $nestedIssues) {
        Write-Warning "  -> $item"
    }
    Write-Warning "Script 2_Deploy_To_PC.ps1 có cơ chế /XD tự bỏ qua thư mục lồng, nhưng bạn vẫn nên dọn sạch trên SSD."
} else {
    Write-Host "      Không phát hiện thư mục bị lồng." -ForegroundColor Green
}

# 5. Chep bo cai Install VALORANT.exe du phong (neu co trong Downloads)
Write-Host "[5/5] Kiểm tra bộ cài dự phòng trong Downloads..." -ForegroundColor Cyan
$fallbackInstaller = Join-Path $env:USERPROFILE "Downloads\Install VALORANT.exe"
if (Test-Path -LiteralPath $fallbackInstaller) {
    $installersDir = Join-Path $TargetDir "Installers"
    if (-not (Test-Path -LiteralPath $installersDir)) {
        New-Item -ItemType Directory -Path $installersDir -Force | Out-Null
    }
    Copy-Item -LiteralPath $fallbackInstaller -Destination (Join-Path $installersDir "Install VALORANT.exe") -Force
    Write-Host "      Đã chép Install VALORANT.exe -> '$installersDir\'." -ForegroundColor Green
} else {
    Write-Host "      Không có Install VALORANT.exe trong Downloads (bỏ qua, không bắt buộc)." -ForegroundColor Gray
}

Write-Host ""
Write-Host "================ TỔNG KẾT XUẤT TEMPLATE ================" -ForegroundColor Green
Write-Host "Thư mục đích        : $TargetDir"
Write-Host "Metadata đã xuất    : $(if ($exportedProducts.Count -gt 0) { $exportedProducts -join ', ' } else { 'Không có (chỉ có Riot Client)' })"
if ($exportedProducts -notcontains "league_of_legends.live") {
    Write-Host "LƯU Ý               : Chưa có Metadata\league_of_legends.live!" -ForegroundColor Yellow
    Write-Host "                      Hãy mở Riot Client và verify/cài LoL vào '$RiotRoot\League of Legends'" -ForegroundColor Yellow
    Write-Host "                      bằng nút Install chuẩn (KHÔNG bấm 'Already installed?'), rồi chạy lại script này." -ForegroundColor Yellow
}
Write-Host "=========================================================" -ForegroundColor Green
