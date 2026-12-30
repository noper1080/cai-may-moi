<#
.SYNOPSIS
    Trien khai Riot Client, VALORANT va League of Legends len may thi dau theo chuan Riot (mac dinh: C:\Riot Games).
    Buoc 1 cho chon thu muc cha chua tat ca game Riot (Enter = C:\Riot Games) va tuy chon nhap thu cong tung path.
.PARAMETER SourceDir
    Thu muc nguon chua game & Metadata_Template (mac dinh: thu muc chua script nay).
.PARAMETER RiotRoot
    Thu muc cha chua tat ca game Riot tren may thi dau (mac dinh: C:\Riot Games).
.PARAMETER SkipLoL
    Bo qua chep League of Legends.
.PARAMETER SkipValorant
    Bo qua chep VALORANT.
.PARAMETER NoLaunch
    Khong mo Riot Client sau khi chep xong.
.PARAMETER NonInteractive
    Chay khong hoi nguoi dung (dung tham so truyen vao hoac mac dinh).
#>
param(
    [string]$SourceDir = "",
    [string]$RiotRoot = "",
    [switch]$SkipLoL,
    [switch]$SkipValorant,
    [switch]$NoLaunch,
    [switch]$NonInteractive
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Test-IsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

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

function ConvertTo-RiotPath {
    param([string]$Path)
    return ($Path -replace '\\', '/').TrimEnd('/')
}

function Get-ValorantInstallRoot {
    param(
        [string]$ValorantLiveDir,
        [string]$FallbackRoot
    )
    $norm = ($ValorantLiveDir -replace '/', '\').TrimEnd('\')
    if ($norm -match '^(.*)\\VALORANT\\live$') {
        return $Matches[1]
    }
    return $FallbackRoot
}

function Invoke-RobocopySafe {
    param(
        [string]$Source,
        [string]$Destination,
        [string[]]$ExtraArgs = @()
    )
    if (-not (Test-Path -LiteralPath $Destination)) {
        New-Item -ItemType Directory -Path $Destination -Force | Out-Null
    }
    $rcArgs = @($Source, $Destination) + $ExtraArgs + @("/NP", "/NFL", "/NDL")
    & robocopy @rcArgs | Out-Null
    $code = $LASTEXITCODE
    if ($code -ge 8) {
        throw "Robocopy thất bại (mã lỗi $code): '$Source' -> '$Destination'"
    }
    return $code
}

function Update-ProductSettingsYaml {
    param(
        [string]$YamlPath,
        [string]$ProductInstallRoot,
        [string]$ProductInstallFullPath
    )
    if (-not (Test-Path -LiteralPath $YamlPath)) {
        return $false
    }
    $content = [System.IO.File]::ReadAllText($YamlPath, [System.Text.Encoding]::UTF8)
    $rootFwd = ConvertTo-RiotPath $ProductInstallRoot
    $fullFwd = ConvertTo-RiotPath $ProductInstallFullPath

    if ($content -match '(?m)^product_install_root:\s*".*"') {
        $content = [regex]::Replace($content, '(?m)^product_install_root:\s*".*"', "product_install_root: `"$rootFwd`"")
    } else {
        $content = $content.TrimEnd() + "`nproduct_install_root: `"$rootFwd`"`n"
    }

    if ($content -match '(?m)^product_install_full_path:\s*".*"') {
        $content = [regex]::Replace($content, '(?m)^product_install_full_path:\s*".*"', "product_install_full_path: `"$fullFwd`"")
    } else {
        $content = $content.TrimEnd() + "`nproduct_install_full_path: `"$fullFwd`"`n"
    }

    [System.IO.File]::WriteAllText($YamlPath, $content, $utf8NoBom)
    return $true
}

function Set-RiotUninstallKey {
    param(
        [string]$SubKeyName,
        [string]$DisplayName,
        [string]$InstallLocation,
        [string]$RiotClientExe,
        [string]$ProductArg,
        [string]$PatchlineArg,
        [string]$IconPath
    )
    $regPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\$SubKeyName"
    if (-not (Test-Path -LiteralPath $regPath)) {
        New-Item -Path $regPath -Force | Out-Null
    }
    $locFwd = ConvertTo-RiotPath $InstallLocation
    $uninstallStr = "`"$RiotClientExe`" --uninstall-product=$ProductArg --uninstall-patchline=$PatchlineArg"
    Set-ItemProperty -Path $regPath -Name "DisplayName" -Value $DisplayName -Type String
    Set-ItemProperty -Path $regPath -Name "InstallLocation" -Value $locFwd -Type String
    Set-ItemProperty -Path $regPath -Name "Publisher" -Value "Riot Games, Inc" -Type String
    Set-ItemProperty -Path $regPath -Name "UninstallString" -Value $uninstallStr -Type String
    if ($IconPath -and (Test-Path -LiteralPath $IconPath)) {
        Set-ItemProperty -Path $regPath -Name "DisplayIcon" -Value $IconPath -Type String
    }
}

function New-DesktopShortcut {
    param(
        [string]$ShortcutPath,
        [string]$TargetPath,
        [string]$Arguments = "",
        [string]$WorkingDirectory = "",
        [string]$IconLocation = ""
    )
    $shell = New-Object -ComObject WScript.Shell
    $sc = $shell.CreateShortcut($ShortcutPath)
    $sc.TargetPath = $TargetPath
    if ($Arguments) { $sc.Arguments = $Arguments }
    if ($WorkingDirectory) { $sc.WorkingDirectory = $WorkingDirectory }
    if ($IconLocation) { $sc.IconLocation = $IconLocation }
    $sc.Save()
}

Write-Host "=========================================================" -ForegroundColor Cyan
Write-Host "  TRIỂN KHAI RIOT GAMES CHO MÁY THI ĐẤU (CHUẨN RIOT)" -ForegroundColor Cyan
Write-Host "=========================================================" -ForegroundColor Cyan
Write-Host ""

# 0. Kiem tra quyen Admin ngay tu dau
if (-not (Test-IsAdmin)) {
    Write-Host "[LỖI] Script cần chạy với quyền Administrator." -ForegroundColor Red
    Write-Host "Hãy nhấn đúp file 2_Deploy_To_PC.bat để tự động yêu cầu quyền Admin." -ForegroundColor Yellow
    exit 1
}

# Thiet lap duong dan mac dinh theo chuan Riot
$defaultSourceDir = if ($SourceDir) { Clean-PathInput $SourceDir } else { Clean-PathInput $PSScriptRoot }
$defaultRiotRoot = if ($RiotRoot) { Clean-PathInput $RiotRoot } else { "C:\Riot Games" }

if (-not $NonInteractive) {
    # Buoc 1: Chon thu muc cha chua tat ca game Riot
    $RiotRoot = Read-PathWithDefault -Prompt "[Bước 1] Nhập đường dẫn thư mục cha chứa tất cả game Riot" -DefaultValue $defaultRiotRoot
    $SourceDir = $defaultSourceDir
    $RiotClientDir = Join-Path $RiotRoot "Riot Client"
    $LoLDir = if ($SkipLoL) { "" } else { Join-Path $RiotRoot "League of Legends" }
    $ValorantLiveDir = if ($SkipValorant) { "" } else { Join-Path $RiotRoot "VALORANT\live" }

    Write-Host ""
    Write-Host "Các đường dẫn mặc định theo chuẩn Riot:" -ForegroundColor White
    Write-Host "  - Thư mục nguồn (SSD) : $SourceDir"
    Write-Host "  - Riot Client         : $RiotClientDir"
    Write-Host "  - League of Legends   : $(if ($LoLDir) { $LoLDir } else { '(Bỏ qua)' })"
    Write-Host "  - VALORANT            : $(if ($ValorantLiveDir) { $ValorantLiveDir } else { '(Bỏ qua)' })"
    Write-Host ""

    # Buoc 2: Dung mac dinh (Enter) hoac nhap thu cong (M)
    $mode = Read-Host "[Bước 2] Nhấn [Enter] để dùng tất cả đường dẫn mặc định trên, hoặc gõ [M] để nhập thủ công từng path"
    if ($mode -and $mode.Trim().ToUpper() -eq "M") {
        Write-Host ""
        $SourceDir = Read-PathWithDefault -Prompt "  Thư mục nguồn (chứa Riot Client/LoL/VALORANT)" -DefaultValue $SourceDir
        $RiotClientDir = Read-PathWithDefault -Prompt "  Đích Riot Client" -DefaultValue $RiotClientDir

        $lolDefault = if ($LoLDir) { $LoLDir } else { Join-Path $RiotRoot "League of Legends" }
        $lolInput = Read-PathWithDefault -Prompt "  Đích League of Legends (gõ 'skip' để bỏ qua)" -DefaultValue $lolDefault
        if ($lolInput.ToLower() -eq "skip") {
            $LoLDir = ""
            $SkipLoL = $true
        } else {
            $LoLDir = $lolInput
            $SkipLoL = $false
        }

        $valDefault = if ($ValorantLiveDir) { $ValorantLiveDir } else { Join-Path $RiotRoot "VALORANT\live" }
        $valInput = Read-PathWithDefault -Prompt "  Đích VALORANT\live (gõ 'skip' để bỏ qua)" -DefaultValue $valDefault
        if ($valInput.ToLower() -eq "skip") {
            $ValorantLiveDir = ""
            $SkipValorant = $true
        } else {
            $ValorantLiveDir = $valInput
            $SkipValorant = $false
        }
    }
} else {
    $SourceDir = $defaultSourceDir
    $RiotRoot = $defaultRiotRoot
    $RiotClientDir = Join-Path $RiotRoot "Riot Client"
    $LoLDir = if ($SkipLoL) { "" } else { Join-Path $RiotRoot "League of Legends" }
    $ValorantLiveDir = if ($SkipValorant) { "" } else { Join-Path $RiotRoot "VALORANT\live" }
}

# Kiem tra nguon du lieu & dung luong o dich truoc khi xac nhan
$srcRiotClient = Join-Path $SourceDir "Riot Client"
$srcLoL = Join-Path $SourceDir "League of Legends"
$srcValLive = Join-Path $SourceDir "VALORANT\live"
$srcMetaTpl = Join-Path $SourceDir "Metadata_Template"

$hasRiotClient = Test-Path -LiteralPath (Join-Path $srcRiotClient "RiotClientServices.exe")
$hasLoL = (-not $SkipLoL) -and $LoLDir -and (Test-Path -LiteralPath (Join-Path $srcLoL "LeagueClient.exe"))
$hasVal = (-not $SkipValorant) -and $ValorantLiveDir -and (Test-Path -LiteralPath (Join-Path $srcValLive "VALORANT.exe"))
$hasMetaTpl = Test-Path -LiteralPath (Join-Path $srcMetaTpl "Metadata")
$hasValMetaSrc = Test-Path -LiteralPath (Join-Path $srcMetaTpl "Metadata\valorant.live\valorant.live.product_settings.yaml")
$hasLoLMetaSrc = Test-Path -LiteralPath (Join-Path $srcMetaTpl "Metadata\league_of_legends.live\league_of_legends.live.product_settings.yaml")

$checkPath = if ($LoLDir) { $LoLDir } elseif ($ValorantLiveDir) { $ValorantLiveDir } else { $RiotRoot }
$targetDriveLetter = ([System.IO.Path]::GetPathRoot($checkPath)).TrimEnd('\').TrimEnd(':')
$drive = Get-PSDrive -Name $targetDriveLetter -ErrorAction SilentlyContinue
if (-not $drive) {
    throw "Không tìm thấy ổ đĩa đích: ${targetDriveLetter}:"
}
$freeGB = [math]::Round($drive.Free / 1GB, 2)
$lolAlready = ($LoLDir -and (Test-Path -LiteralPath (Join-Path $LoLDir "LeagueClient.exe")))
$valAlready = ($ValorantLiveDir -and (Test-Path -LiteralPath (Join-Path $ValorantLiveDir "VALORANT.exe")))

$neededGB = 0
if ($hasLoL -and -not $lolAlready) { $neededGB += 40 }
if ($hasVal -and -not $valAlready) { $neededGB += 35 }
if ($neededGB -eq 0 -and -not ($lolAlready -and $valAlready)) { $neededGB = 1 }

if (-not $NonInteractive) {
    # Buoc 3: Hien thi tom tat va xac nhan
    Write-Host ""
    Write-Host "------------------ [Bước 3] TÓM TẮT --------------------" -ForegroundColor Yellow
    Write-Host "Ổ đĩa đích (${targetDriveLetter}:)   : Trống $freeGB GB (ước tính cần thêm ~${neededGB} GB)"
    Write-Host "Riot Client         : $(if ($hasRiotClient) { "$srcRiotClient -> $RiotClientDir" } else { 'Không có trong nguồn (dùng bản có sẵn nếu có)' })"
    Write-Host "League of Legends   : $(if ($hasLoL) { "$srcLoL -> $LoLDir" } else { 'Bỏ qua / không tìm thấy nguồn' })"
    Write-Host "VALORANT            : $(if ($hasVal) { "$srcValLive -> $ValorantLiveDir" } else { 'Bỏ qua / không tìm thấy nguồn' })"
    Write-Host "Metadata Template   : VALORANT=$(if ($hasValMetaSrc) { 'Có' } else { 'Chưa có' }) | LoL=$(if ($hasLoLMetaSrc) { 'Có' } else { 'Chưa có' })"
    Write-Host "--------------------------------------------------------" -ForegroundColor Yellow
    [void](Read-Host "Nhấn [Enter] để bắt đầu chép (Ctrl+C để huỷ)...")
}

$stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

if ($freeGB -lt $neededGB) {
    Write-Host "[LỖI] Ổ ${targetDriveLetter}: chỉ còn $freeGB GB trống (cần tối thiểu khoảng ${neededGB} GB)." -ForegroundColor Red
    exit 1
}

if (-not $hasLoL -and -not $hasVal -and -not $hasRiotClient) {
    throw "Không tìm thấy dữ liệu hợp lệ nào trong '$SourceDir'!"
}

# 1. Dong tien trinh Riot neu dang chay
Write-Host ""
Write-Host "[1/6] Đang đóng các tiến trình Riot / game (nếu có)..." -ForegroundColor Cyan
Stop-Process -Name "Riot Client", "RiotClientCrashHandler", "RiotClientServices", "LeagueClient", "LeagueClientUx", "VALORANT", "VALORANT-Win64-Shipping" -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2

# 2. Chep Riot Client & Game (co /XD chong thu muc long)
$copiedLoL = $false
$copiedVal = $false
$copiedRC = $false

Write-Host "[2/6] Đang chép dữ liệu bằng Robocopy (đa luồng)..." -ForegroundColor Cyan
if ($hasRiotClient) {
    Write-Host "      -> Chép Riot Client..."
    $code = Invoke-RobocopySafe -Source $srcRiotClient -Destination $RiotClientDir -ExtraArgs @("/E", "/MT:16", "/R:2", "/W:1")
    Write-Host "         Xong Riot Client (code: $code)." -ForegroundColor Green
    $copiedRC = $true
}
if ($hasLoL) {
    Write-Host "      -> Chép League of Legends (có /XD chặn thư mục lồng)..."
    $code = Invoke-RobocopySafe -Source $srcLoL -Destination $LoLDir -ExtraArgs @("/E", "/MT:16", "/R:2", "/W:1", "/XD", (Join-Path $srcLoL "League of Legends"))
    Write-Host "         Xong League of Legends (code: $code)." -ForegroundColor Green
    $copiedLoL = $true
}
if ($hasVal) {
    Write-Host "      -> Chép VALORANT\live (có /XD chặn thư mục lồng)..."
    $code = Invoke-RobocopySafe -Source $srcValLive -Destination $ValorantLiveDir -ExtraArgs @("/E", "/MT:16", "/R:2", "/W:1", "/XD", (Join-Path $srcValLive "VALORANT"))
    Write-Host "         Xong VALORANT\live (code: $code)." -ForegroundColor Green
    $copiedVal = $true
}

# 3. Phan quyen thu muc (SID doc lap ngon ngu *S-1-5-32-545 = BUILTIN\Users)
Write-Host "[3/6] Đang thiết lập quyền truy cập thư mục (icacls)..." -ForegroundColor Cyan
$programDataRiot = "C:\ProgramData\Riot Games"
$aclDirs = New-Object System.Collections.Generic.HashSet[string] ([System.StringComparer]::OrdinalIgnoreCase)
foreach ($d in @($RiotRoot, (Split-Path -Path $RiotClientDir -Parent), $programDataRiot)) {
    if ($d) { [void]$aclDirs.Add($d) }
}
if ($copiedLoL -and $LoLDir) { [void]$aclDirs.Add((Split-Path -Path $LoLDir -Parent)) }
if ($copiedVal -and $ValorantLiveDir) { [void]$aclDirs.Add((Get-ValorantInstallRoot -ValorantLiveDir $ValorantLiveDir -FallbackRoot $RiotRoot)) }

foreach ($dir in $aclDirs) {
    if (-not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    & icacls $dir /grant "*S-1-5-32-545:(OI)(CI)M" /T /C /Q | Out-Null
}
Write-Host "      Đã cấp quyền Modify cho nhóm Users." -ForegroundColor Green

# 4. Ghi RiotClientInstalls.json va chep/cap nhat Metadata
Write-Host "[4/6] Đang cấu hình RiotClientInstalls.json & Metadata..." -ForegroundColor Cyan
$rcExeWin = Join-Path $RiotClientDir "RiotClientServices.exe"
$rcExeFwd = ConvertTo-RiotPath $rcExeWin
$installsJsonObj = [ordered]@{
    patchlines = [ordered]@{
        KeystoneFoundationLiveWin = $rcExeFwd
    }
    rc_default = $rcExeFwd
    rc_live    = $rcExeFwd
}
$installsJsonText = $installsJsonObj | ConvertTo-Json -Depth 4
[System.IO.File]::WriteAllText((Join-Path $programDataRiot "RiotClientInstalls.json"), $installsJsonText, $utf8NoBom)

$dstMetaRoot = Join-Path $programDataRiot "Metadata"
if (-not (Test-Path -LiteralPath $dstMetaRoot)) {
    New-Item -ItemType Directory -Path $dstMetaRoot -Force | Out-Null
}

$hasValMeta = $false
$hasLoLMeta = $false

$srcMetaSub = Join-Path $srcMetaTpl "Metadata"
if (Test-Path -LiteralPath $srcMetaSub) {
    $code = Invoke-RobocopySafe -Source $srcMetaSub -Destination $dstMetaRoot -ExtraArgs @("/E", "/MT:4", "/R:2", "/W:1", "/XF", "lockfile", "*.lockfile")
    Write-Host "      Đã chép Metadata_Template -> '$dstMetaRoot' (code: $code)." -ForegroundColor Green

    # Cap nhat Riot Client.settings.yaml theo user hien tai
    $rcMetaDst = Join-Path $dstMetaRoot "Riot Client"
    if (-not (Test-Path -LiteralPath $rcMetaDst)) {
        New-Item -ItemType Directory -Path $rcMetaDst -Force | Out-Null
    }
    $localAppDataRiot = ConvertTo-RiotPath (Join-Path $env:LOCALAPPDATA "Riot Games\Riot Client")
    $rcSettingsContent = "user_data_paths:`n- `"$localAppDataRiot`"`n"
    [System.IO.File]::WriteAllText((Join-Path $rcMetaDst "Riot Client.settings.yaml"), $rcSettingsContent, $utf8NoBom)

    # Cap nhat valorant.live.product_settings.yaml
    $valYaml = Join-Path $dstMetaRoot "valorant.live\valorant.live.product_settings.yaml"
    if ($copiedVal -and (Test-Path -LiteralPath $valYaml)) {
        $valInstallRoot = Get-ValorantInstallRoot -ValorantLiveDir $ValorantLiveDir -FallbackRoot $RiotRoot
        $hasValMeta = Update-ProductSettingsYaml -YamlPath $valYaml -ProductInstallRoot $valInstallRoot -ProductInstallFullPath $ValorantLiveDir
        if ($hasValMeta) {
            Write-Host "      Đã cập nhật valorant.live.product_settings.yaml (root: $valInstallRoot)." -ForegroundColor Green
        }
    }

    # Cap nhat league_of_legends.live.product_settings.yaml
    $lolYaml = Join-Path $dstMetaRoot "league_of_legends.live\league_of_legends.live.product_settings.yaml"
    if ($copiedLoL -and (Test-Path -LiteralPath $lolYaml)) {
        $lolInstallRoot = Split-Path -Path $LoLDir -Parent
        $hasLoLMeta = Update-ProductSettingsYaml -YamlPath $lolYaml -ProductInstallRoot $lolInstallRoot -ProductInstallFullPath $LoLDir
        if ($hasLoLMeta) {
            Write-Host "      Đã cập nhật league_of_legends.live.product_settings.yaml (root: $lolInstallRoot)." -ForegroundColor Green
        }
    }
} else {
    Write-Warning "Chưa có Metadata_Template trong '$SourceDir'. Riot Client sẽ cần Verify file có sẵn."
}

# 5. Cap nhat Registry Uninstall va Desktop Shortcut
Write-Host "[5/6] Đang tạo Registry Uninstall & Desktop Shortcuts..." -ForegroundColor Cyan
$publicDesktop = "C:\Users\Public\Desktop"
if (Test-Path -LiteralPath $rcExeWin) {
    Set-RiotUninstallKey -SubKeyName "Riot Game Riot_Client." -DisplayName "Riot Client " -InstallLocation $RiotClientDir -RiotClientExe $rcExeWin -ProductArg "Riot_Client" -PatchlineArg "" -IconPath $rcExeWin
    New-DesktopShortcut -ShortcutPath (Join-Path $publicDesktop "Riot Client.lnk") -TargetPath $rcExeWin -WorkingDirectory $RiotClientDir -IconLocation $rcExeWin

    if ($copiedVal) {
        $valIco = Join-Path $dstMetaRoot "valorant.live\valorant.live.ico"
        if (-not (Test-Path -LiteralPath $valIco)) { $valIco = Join-Path $ValorantLiveDir "VALORANT.exe" }
        Set-RiotUninstallKey -SubKeyName "Riot Game valorant.live" -DisplayName "VALORANT" -InstallLocation $ValorantLiveDir -RiotClientExe $rcExeWin -ProductArg "valorant" -PatchlineArg "live" -IconPath $valIco
        New-DesktopShortcut -ShortcutPath (Join-Path $publicDesktop "VALORANT.lnk") -TargetPath $rcExeWin -Arguments "--launch-product=valorant --launch-patchline=live" -WorkingDirectory $RiotClientDir -IconLocation $valIco
    }

    if ($copiedLoL) {
        $lolIco = Join-Path $dstMetaRoot "league_of_legends.live\league_of_legends.live.ico"
        if (-not (Test-Path -LiteralPath $lolIco)) { $lolIco = Join-Path $LoLDir "LeagueClient.exe" }
        Set-RiotUninstallKey -SubKeyName "Riot Game league_of_legends.live" -DisplayName "League of Legends" -InstallLocation $LoLDir -RiotClientExe $rcExeWin -ProductArg "league_of_legends" -PatchlineArg "live" -IconPath $lolIco
        New-DesktopShortcut -ShortcutPath (Join-Path $publicDesktop "League of Legends.lnk") -TargetPath $rcExeWin -Arguments "--launch-product=league_of_legends --launch-patchline=live" -WorkingDirectory $RiotClientDir -IconLocation $lolIco
    }
    Write-Host "      Hoàn tất tạo Registry & Shortcut trên Public Desktop." -ForegroundColor Green
} else {
    Write-Warning "Không thấy '$rcExeWin' nên bỏ qua tạo shortcut."
}

# 6. Kiem tra Vanguard
Write-Host "[6/6] Đang kiểm tra Riot Vanguard..." -ForegroundColor Cyan
$vgk = Get-Service -Name "vgk" -ErrorAction SilentlyContinue
if ($vgk) {
    $vanguardMsg = "Đã cài sẵn (dịch vụ vgk: $($vgk.Status))."
    Write-Host "      $vanguardMsg" -ForegroundColor Green
} else {
    $vanguardMsg = "Chưa cài - mở Riot Client để tải ~220 MB rồi khởi động lại máy."
    Write-Host "      $vanguardMsg" -ForegroundColor Yellow
}

$stopwatch.Stop()
$elapsed = $stopwatch.Elapsed.ToString("mm\:ss")

Write-Host ""
Write-Host "================ HOÀN TẤT TRIỂN KHAI ($elapsed) ================" -ForegroundColor Green
Write-Host "Riot Root        : $RiotRoot"
Write-Host "Riot Client      : $(if ($copiedRC) { 'Đã chép' } elseif (Test-Path -LiteralPath $rcExeWin) { 'Có sẵn' } else { 'Chưa có' })"
Write-Host "VALORANT         : $(if ($copiedVal) { 'Đã chép' } else { 'Bỏ qua' }) | Metadata: $(if ($hasValMeta) { 'OK (nhận sẵn)' } else { 'Chưa có' })"
Write-Host "League of Legends: $(if ($copiedLoL) { 'Đã chép' } else { 'Bỏ qua' }) | Metadata: $(if ($hasLoLMeta) { 'OK (nhận sẵn)' } else { 'Chưa có' })"
Write-Host "Vanguard         : $vanguardMsg"
if ($copiedVal -and -not $hasValMeta) {
    Write-Host ""
    Write-Host "[LƯU Ý VALORANT] Chưa có Metadata valorant.live." -ForegroundColor Yellow
    Write-Host "  Trong Riot Client -> bấm nút INSTALL (KHÔNG bấm 'Already installed?')," -ForegroundColor Yellow
    Write-Host "  chọn thư mục cha để ô hiển thị '$ValorantLiveDir'." -ForegroundColor Yellow
}
if ($copiedLoL -and -not $hasLoLMeta) {
    Write-Host ""
    Write-Host "[LƯU Ý LOL] Chưa có Metadata league_of_legends.live." -ForegroundColor Yellow
    Write-Host "  Trong Riot Client -> bấm nút INSTALL (KHÔNG bấm 'Already installed?')," -ForegroundColor Yellow
    Write-Host "  chọn thư mục cha để ô hiển thị '$LoLDir'." -ForegroundColor Yellow
}
Write-Host "==============================================================" -ForegroundColor Green

if (-not $NoLaunch -and -not $NonInteractive -and (Test-Path -LiteralPath $rcExeWin)) {
    Write-Host ""
    $openAns = Read-Host "Mở Riot Client ngay bây giờ? [Enter = Có / N = Không]"
    if ([string]::IsNullOrWhiteSpace($openAns) -or $openAns.Trim().ToUpper() -ne "N") {
        Start-Process -FilePath $rcExeWin -WorkingDirectory $RiotClientDir
    }
}
