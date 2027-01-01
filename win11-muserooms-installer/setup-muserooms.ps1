#Requires -Version 5.1
<#
.SYNOPSIS
    Echo Show 5 (1st gen H23K37/checkers & 2nd gen C76N8S/cronos) -> LineageOS 18.1 + MuseRooms Setup Wizard (Windows 11)
.DESCRIPTION
    Checks/installs missing tools (winget: Python, Git, Platform-Tools), guides the physical/XDA unlock step,
    downloads & verifies LineageOS 18.1 (checkers v0.9 / cronos v0.6), applies JP Wi-Fi country code & keylayout
    (gating.kl for 1st gen, gpio-privacy-button.kl for 2nd gen), downloads & verifies latest MuseRooms signed APK,
    registers SDK token, and optionally sets up Kiosk mode.
#>

param(
    [int]$StartStep = -1,
    [ValidateSet("", "1", "2")]
    [string]$Gen = "",
    [string]$WorkDir = "C:\echo-muserooms"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Ensure TLS 1.2 for downloads on Windows PowerShell 5.1
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
} catch {}

# Directories
$DownloadDir = Join-Path $WorkDir "downloads"
$ExtractDir  = Join-Path $WorkDir "extracted"
$StateFile   = Join-Path $WorkDir "progress.json"
$LogFile     = Join-Path $WorkDir "setup.log"

$DeviceConfigs = @{
    "1" = [pscustomobject]@{
        Gen            = "1"
        Label          = "第1世代 (2019)"
        Model          = "H23K37"
        Codename       = "checkers"
        AmonetPattern  = "*amonet*checkers*.zip"
        AmonetLabel    = "amonet-checkers"
        AmonetNote     = "最新の checkers 用 amonet ZIP（例: v2.0.2）をダウンロードしてください。"
        XdaUnlockUrl   = "https://xdaforums.com/t/unlock-root-twrp-unbrick-amazon-echo-show-5-1st-gen-2019-checkers.4762900/"
        LineageVersion = "v0.9"
        LineageZip     = "lineage-18.1-20261101-UNOFFICIAL-checkers.zip"
        LineageUrl     = "https://github.com/amazon-oss/releases/releases/download/lineage-18.1-checkers-v0.9/lineage-18.1-20261101-UNOFFICIAL-checkers.zip"
        LineageSha256  = "7ec3016e2c848cade7fc62a998e0bc89f4b2f49733ce892c8c0087ddcd5c88cd"
        KeylayoutFile  = "gating.kl"
    }
    "2" = [pscustomobject]@{
        Gen            = "2"
        Label          = "第2世代 (2021)"
        Model          = "C76N8S"
        Codename       = "cronos"
        AmonetPattern  = "*amonet*cronos*.zip"
        AmonetLabel    = "amonet-cronos"
        AmonetNote     = "v2.0.1 以降の cronos 用 amonet ZIP を使用してください（旧版はアンロック未完了になる恐れがあります）。"
        XdaUnlockUrl   = "https://xdaforums.com/t/unlock-root-twrp-unbrick-amazon-echo-show-5-2nd-gen-2021-cronos.4772596/"
        LineageVersion = "v0.6"
        LineageZip     = "lineage-18.1-20261101-UNOFFICIAL-cronos.zip"
        LineageUrl     = "https://github.com/amazon-oss/releases/releases/download/lineage-18.1-cronos-v0.6/lineage-18.1-20261101-UNOFFICIAL-cronos.zip"
        LineageSha256  = "45f5464ca6ec8b518a66d916de87d8865b73f03c77a487d21155cadcdfe9fa22"
        KeylayoutFile  = "gpio-privacy-button.kl"
    }
}

$DevCfg       = $DeviceConfigs["1"]
$MuseTokenUrl = "https://gadgets.muse.ai/settings/sdk-tokens"
$SetTokenUrl  = "https://raw.githubusercontent.com/muserooms/echo/main/scripts/set-sdk-token.ps1"
$KioskUrl     = "https://github.com/muserooms/echo/releases/latest/download/setup-kiosk.ps1"
$GoogleUsbUrl = "https://developer.android.com/studio/run/win-usb"

New-Item -ItemType Directory -Force -Path $WorkDir, $DownloadDir, $ExtractDir | Out-Null

function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $ts = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $line = "[$ts] [$Level] $Message"
    Add-Content -Path $LogFile -Value $line -Encoding UTF8
}

function Write-Banner {
    param([string]$Title)
    Write-Host ""
    Write-Host "==================================================================" -ForegroundColor Cyan
    Write-Host "  $Title" -ForegroundColor Cyan
    Write-Host "==================================================================" -ForegroundColor Cyan
    Write-Log "=== $Title ==="
}

function Write-Ok   { param([string]$m) Write-Host "  [OK] $m" -ForegroundColor Green;  Write-Log $m "OK" }
function Write-Info { param([string]$m) Write-Host "  [i]  $m" -ForegroundColor Gray;   Write-Log $m "INFO" }
function Write-Warn { param([string]$m) Write-Host "  [!]  $m" -ForegroundColor Yellow; Write-Log $m "WARN" }
function Write-Err  { param([string]$m) Write-Host "  [X]  $m" -ForegroundColor Red;    Write-Log $m "ERROR" }

function Pause-Enter {
    param([string]$Prompt = "準備ができたら Enter キーを押してください")
    Write-Host ""
    Read-Host "  >> $Prompt" | Out-Null
}

function Confirm-YesNo {
    param([string]$Prompt, [bool]$DefaultYes = $true)
    $hint = if ($DefaultYes) { "[Y/n]" } else { "[y/N]" }
    while ($true) {
        $ans = Read-Host "  >> $Prompt $hint"
        if ([string]::IsNullOrWhiteSpace($ans)) { return $DefaultYes }
        switch ($ans.Trim().ToLower()) {
            "y"   { return $true }
            "yes" { return $true }
            "n"   { return $false }
            "no"  { return $false }
        }
    }
}

function Confirm-ExactWord {
    param([string]$Prompt, [string]$Word = "YES")
    $ans = Read-Host "  >> $Prompt [続行: $Word / 安全に中断: n または Enter]"
    $trimmed = if ($null -eq $ans) { "" } else { $ans.Trim() }
    if ($trimmed -eq "" -or $trimmed -match "^(n|no|q|quit|cancel)$") {
        return $false
    }
    return ($trimmed -ceq $Word)
}

function Refresh-Path {
    $machine = [System.Environment]::GetEnvironmentVariable("Path", "Machine")
    $user    = [System.Environment]::GetEnvironmentVariable("Path", "User")
    $env:Path = "$machine;$user"

    # Candidate directories to check and append if present
    $extra = New-Object System.Collections.Generic.List[string]
    $extra.Add((Join-Path $WorkDir "platform-tools"))
    $extra.Add((Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Links"))
    $extra.Add((Join-Path $env:LOCALAPPDATA "Android\Sdk\platform-tools"))
    $extra.Add("C:\platform-tools")
    $extra.Add("C:\echo-unlock\platform-tools")
    $extra.Add("C:\Program Files\Git\cmd")

    # Search WinGet Packages folder for Google.PlatformTools (winget sometimes doesn't add it to current PATH)
    $wgPkgRoot = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages"
    if (Test-Path $wgPkgRoot) {
        $ptDirs = Get-ChildItem -Path $wgPkgRoot -Directory -Filter "Google.PlatformTools*" -ErrorAction SilentlyContinue
        foreach ($d in $ptDirs) {
            $sub = Join-Path $d.FullName "platform-tools"
            if (Test-Path (Join-Path $sub "adb.exe")) { $extra.Add($sub) }
            if (Test-Path (Join-Path $d.FullName "adb.exe")) { $extra.Add($d.FullName) }
        }
    }

    foreach ($p in $extra) {
        if ($p -and (Test-Path $p) -and ($env:Path -notlike "*$p*")) {
            $env:Path = "$p;$env:Path"
        }
    }
}

function Ensure-AdbAvailable {
    Refresh-Path
    if (Get-Command "adb" -ErrorAction SilentlyContinue) {
        return $true
    }

    Write-Warn "adb が見つかりません。公式の Android SDK Platform-Tools を直接ダウンロードして導入します..."
    $ptUrl = "https://dl.google.com/android/repository/platform-tools-latest-windows.zip"
    $ptZip = Join-Path $DownloadDir "platform-tools-latest-windows.zip"
    $ptDest = $WorkDir  # zip contains a top-level "platform-tools" folder

    Download-File -Url $ptUrl -OutFile $ptZip
    $targetPt = Join-Path $WorkDir "platform-tools"
    if (Test-Path $targetPt) { Remove-Item -Recurse -Force $targetPt }
    Expand-Archive -Path $ptZip -DestinationPath $ptDest -Force

    Refresh-Path
    if (Get-Command "adb" -ErrorAction SilentlyContinue) {
        $src = (Get-Command "adb").Source
        Write-Ok "adb の自動導入に成功しました ($src)"
        return $true
    }

    throw "adb の自動導入後も認識できませんでした。$targetPt\adb.exe の存在を確認してください。"
}

function Save-Progress {
    param([int]$StepDone)
    $obj = @{
        generation        = $DevCfg.Gen
        lastCompletedStep = $StepDone
        updatedAt         = (Get-Date -Format "o")
    }
    $obj | ConvertTo-Json | Set-Content -Path $StateFile -Encoding UTF8
}

function Load-Progress {
    if (Test-Path $StateFile) {
        try {
            $obj = Get-Content -Path $StateFile -Raw -Encoding UTF8 | ConvertFrom-Json
            return [int]$obj.lastCompletedStep
        } catch {
            return -1
        }
    }
    return -1
}

function Load-SavedGeneration {
    if (Test-Path $StateFile) {
        try {
            $obj = Get-Content -Path $StateFile -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($obj.PSObject.Properties["generation"] -and ($obj.generation -eq "1" -or $obj.generation -eq "2")) {
                return [string]$obj.generation
            }
        } catch {}
    }
    return ""
}

function Ensure-WingetPackage {
    param(
        [string]$CommandName,
        [string]$PackageId,
        [string]$DisplayName
    )
    if (Get-Command $CommandName -ErrorAction SilentlyContinue) {
        $src = (Get-Command $CommandName).Source
        Write-Ok "$DisplayName は既に導入済みです ($src)"
        return $true
    }
    Write-Warn "$DisplayName ($CommandName) が見つかりません。"
    if (-not (Get-Command "winget" -ErrorAction SilentlyContinue)) {
        Write-Err "winget が利用できないため自動インストールできません。Microsoft Store で「アプリ インストーラー」を更新するか、手動で $DisplayName を導入してください。"
        return $false
    }
    if (Confirm-YesNo "winget で $DisplayName ($PackageId) を自動インストールしますか？" $true) {
        Write-Info "インストール中: $PackageId ..."
        & winget install --id $PackageId -e --accept-source-agreements --accept-package-agreements
        if ($LASTEXITCODE -ne 0) {
            Write-Warn "winget の終了コードが 0 以外でした ($LASTEXITCODE)。"
        }
        Refresh-Path
        if (Get-Command $CommandName -ErrorAction SilentlyContinue) {
            Write-Ok "$DisplayName のインストールと認識に成功しました！"
            return $true
        } else {
            Write-Warn "$DisplayName をまだ PATH 上で見つけられません。"
            return $false
        }
    }
    return $false
}

function Download-File {
    param([string]$Url, [string]$OutFile)
    Write-Info "ダウンロード中: $Url"
    Write-Info "保存先: $OutFile"
    if (Get-Command "curl.exe" -ErrorAction SilentlyContinue) {
        & curl.exe --proto "=https" --tlsv1.2 -fL --progress-bar -o $OutFile $Url
        if ($LASTEXITCODE -ne 0) {
            throw "curl.exe のダウンロードに失敗しました (exit $LASTEXITCODE)"
        }
    } else {
        Invoke-WebRequest -Uri $Url -OutFile $OutFile -UseBasicParsing
    }
}

function Get-Sha256Lower {
    param([string]$Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLower()
}

function Get-AdbDevicesRaw {
    $null = Ensure-AdbAvailable
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $out = & adb devices -l 2>&1 | ForEach-Object { "$_" }
    } finally {
        $ErrorActionPreference = $prev
    }
    return ($out -join "`n")
}

function Get-EchoUsbState {
    param([string]$ExpectedState = "")

    $adbRaw = Get-AdbDevicesRaw
    $fbRaw  = Get-FastbootDevicesRaw

    $result = [ordered]@{
        State   = "none"
        Detail  = ""
        Summary = "未接続（USBケーブルを接続してください）"
        AdbRaw  = $adbRaw
        FbRaw   = $fbRaw
    }

    # Check exact adb states first
    foreach ($st in @("recovery", "sideload", "device", "unauthorized", "offline")) {
        $matches = @($adbRaw -split "`r?`n" | Where-Object { $_ -match "\s+$st(\s|$)" })
        if ($matches.Count -gt 1 -and ($ExpectedState -eq "" -or $st -eq $ExpectedState)) {
            $result.State   = "multiple"
            $result.Detail  = "$($matches.Count) 台接続"
            $result.Summary = "複数の Android 端末が検出されました。Echo Show 5 だけを残してください"
            return [pscustomobject]$result
        }
        if ($matches.Count -eq 1) {
            $line = $matches[0].Trim()
            $result.State  = $st
            $result.Detail = $line
            switch ($st) {
                "recovery"     { $result.Summary = "TWRP (recovery) モードで接続中" }
                "sideload"     { $result.Summary = "ADB Sideload モードで接続中" }
                "device"       { $result.Summary = "OS 起動中 (ADB device) で接続中" }
                "unauthorized" { $result.Summary = "承認待ち (unauthorized): Echo 画面で「USBデバッグを許可」をタップしてください" }
                "offline"      { $result.Summary = "offline 状態です。USB ケーブルを抜き差ししてください" }
            }
            return [pscustomobject]$result
        }
    }

    # Check fastboot mode
    $fbLines = @($fbRaw -split "`r?`n" | Where-Object { $_ -match "\s+fastboot(\s|$)" })
    if ($fbLines.Count -ge 1) {
        $result.State   = "fastboot"
        $result.Detail  = $fbLines[0].Trim()
        $result.Summary = "FASTBOOT モードで接続中 ($($result.Detail))"
        return [pscustomobject]$result
    }

    # Fallback: check PnP for connected-but-driverless Android / Amazon / MediaTek devices
    try {
        $pnp = @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue |
            Where-Object {
                $_.FriendlyName -match "Android|Fastboot|MediaTek|Preloader|Amazon|MT65" -or
                $_.InstanceId   -match "VID_1949|VID_18D1|VID_0E8D"
            })
        if ($pnp.Count -gt 0) {
            $errDev = $pnp | Where-Object { $_.Status -ne "OK" } | Select-Object -First 1
            if ($errDev) {
                $result.State   = "driver_error"
                $result.Detail  = "$($errDev.FriendlyName) ($($errDev.InstanceId))"
                $result.Summary = "USB 接続を検出しましたがドライバー未適用です: $($errDev.FriendlyName)（d キーで診断）"
                return [pscustomobject]$result
            }
            $mtkDev = $pnp | Where-Object { $_.FriendlyName -match "MediaTek|Preloader|MT65" -or $_.InstanceId -match "VID_0E8D" } | Select-Object -First 1
            if ($mtkDev) {
                $result.State   = "mtk"
                $result.Detail  = $mtkDev.FriendlyName
                $result.Summary = "MediaTek (Preloader/BROM) モードで接続中: $($mtkDev.FriendlyName)"
                return [pscustomobject]$result
            }
        }
    } catch {}

    return [pscustomobject]$result
}

function Get-NextActionHint {
    param(
        [string]$ActualState,
        [string]$ExpectedState
    )
    if ($ActualState -eq "driver_error") {
        return "d キーを押して Google USB Driver / Zadig の診断を実行してください。"
    }
    if ($ActualState -eq "unauthorized") {
        return "Echo Show 5 の画面で「常に許可する」にチェックを入れて「許可」をタップしてください。"
    }
    if ($ActualState -eq "offline") {
        return "USB ケーブルを一度抜いて、数秒後に挿し直してください。"
    }
    if ($ActualState -eq "multiple") {
        return "PC から Echo Show 5 以外の Android 端末を取り外してください。"
    }
    if ($ActualState -eq "fastboot" -and $ExpectedState -eq "recovery") {
        return "TWRP へ切り替えてください: 電源と USB を両方抜いて画面を消し、「音量 ＋」だけを押しながら電源を挿す → TWRP が出たら USB 接続。（※ 未アンロックなら q で終了し、Step 1 の fastbrick.bat を実行してください）"
    }
    if ($ActualState -eq "recovery" -and $ExpectedState -eq "sideload") {
        return "Echo Show 5 (TWRP) の画面で「Wipe → Format Data → yes」、次に「Advanced → ADB Sideload」を開始してください。"
    }
    if ($ActualState -eq "recovery" -and $ExpectedState -eq "device") {
        return "Echo Show 5 (TWRP) の画面で「Reboot → System」をタップして LineageOS を起動し、USB デバッグを ON にしてください。"
    }
    if ($ActualState -eq "none") {
        switch ($ExpectedState) {
            "fastboot" { return "Echo Show 5 を 3ボタン同時押しで FASTBOOT モードにし、データ通信対応 USB ケーブルで接続してください。" }
            "recovery" { return "Echo Show 5 を TWRP 画面にして、データ通信対応 USB ケーブルで接続してください。" }
            "sideload" { return "TWRP で「Advanced → ADB Sideload」を開始して USB 接続してください。" }
            "device"   { return "LineageOS 起動後、USB デバッグを ON にしてデータ通信対応 USB ケーブルで接続してください。（※ USB 接続音が鳴らない場合は「開発者向けオプション」の「ワイヤレスデバッグ」または「ネットワーク経由の ADB」から別ウィンドウで adb connect しても自動で進みます）" }
        }
    }
    return "期待しているモード（$ExpectedState）に切り替えて USB 接続してください。"
}

function Wait-ForAdbState {
    param(
        [string]$ExpectedState, # "recovery" | "device" | "sideload" | "fastboot"
        [string]$Instruction
    )
    $null = Ensure-AdbAvailable
    Write-Info $Instruction

    $lastKey = ""
    while ($true) {
        $info = Get-EchoUsbState -ExpectedState $ExpectedState
        $key = "$($info.State)|$($info.Detail)"

        if ($info.State -eq $ExpectedState) {
            try { [Console]::Beep(880, 120) } catch {}
            Write-Ok "自動検出成功 ($ExpectedState): $($info.Detail) → 自動で次へ進みます"
            return $info.Detail
        }

        if ($key -ne $lastKey) {
            $lastKey = $key
            Write-Host ""
            switch ($info.State) {
                "none"         { Write-Host "  [現在の状態] $($info.Summary)" -ForegroundColor DarkGray }
                "driver_error" { Write-Warn "現在の状態: $($info.Summary)" }
                "unauthorized" { Write-Warn "現在の状態: $($info.Summary)" }
                "multiple"     { Write-Warn "現在の状態: $($info.Summary)" }
                default        { Write-Warn "現在の状態: $($info.Summary)（必要な状態: $ExpectedState）" }
            }
            $hint = Get-NextActionHint -ActualState $info.State -ExpectedState $ExpectedState
            Write-Host "  [すること]   $hint" -ForegroundColor Cyan
            Write-Host "  >> 適切なモードになれば自動で次へ進みます（d: 診断 / s: スキップ / q: 終了）" -ForegroundColor White
        }

        # Non-blocking sleep (1.5s) checking for key press
        $interactive = $true
        try { $null = [Console]::KeyAvailable } catch { $interactive = $false }

        if ($interactive) {
            for ($i = 0; $i -lt 15; $i++) {
                if ([Console]::KeyAvailable) {
                    $k = [Console]::ReadKey($true).KeyChar.ToString().ToLower()
                    if ($k -eq "q") { exit 0 }
                    if ($k -eq "s") { Write-Warn "ユーザー操作でスキップしました"; return $null }
                    if ($k -eq "d") {
                        Invoke-UsbTroubleshoot
                        $lastKey = ""
                        break
                    }
                }
                Start-Sleep -Milliseconds 100
            }
        } else {
            Start-Sleep -Milliseconds 1500
        }
    }
}

function Get-FastbootDevicesRaw {
    $null = Ensure-AdbAvailable
    if (-not (Get-Command "fastboot" -ErrorAction SilentlyContinue)) {
        return "(fastboot が見つかりません)"
    }
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $out = & fastboot devices 2>&1 | ForEach-Object { "$_" }
    } finally {
        $ErrorActionPreference = $prev
    }
    return ($out -join "`n")
}

function Ensure-GoogleUsbDriver {
    param([switch]$ForcePrompt)

    $driverDir = Join-Path $WorkDir "usb_driver"
    $infPath   = Join-Path $driverDir "android_winusb.inf"
    $driverZipUrl = "https://dl.google.com/android/repository/latest_usb_driver_windows.zip"
    $driverZipPath = Join-Path $DownloadDir "latest_usb_driver_windows.zip"

    # Check Windows driver store via pnputil
    $pnpFound = $false
    try {
        $prev = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        $pnpOut = (& pnputil /enum-drivers 2>&1 | ForEach-Object { "$_" }) -join "`n"
        $ErrorActionPreference = $prev
        if ($pnpOut -match "android_winusb\.inf|Google,\s*Inc\..*Android") {
            $pnpFound = $true
        }
    } catch {}

    if ($pnpFound) {
        Write-Ok "Google USB Driver (android_winusb.inf) が Windows に登録済みです"
    } else {
        Write-Warn "Windows のドライバーストアに Google USB Driver が見つかりません（FASTBOOT/ADB で「ほかのデバイス > Android」になる原因です）"
    }

    if (Test-Path $infPath) {
        Write-Ok "展開済みの android_winusb.inf があります: $infPath"
        return $infPath
    }

    if ($ForcePrompt -or (-not $pnpFound)) {
        if (Confirm-YesNo "Google USB Driver (latest_usb_driver_windows.zip) を $driverDir にダウンロード・展開しますか？" $true) {
            Download-File -Url $driverZipUrl -OutFile $driverZipPath
            if (Test-Path $driverDir) { Remove-Item -Recurse -Force $driverDir }
            $tmpExtract = Join-Path $ExtractDir "google_usb_driver_tmp"
            if (Test-Path $tmpExtract) { Remove-Item -Recurse -Force $tmpExtract }
            Expand-Archive -Path $driverZipPath -DestinationPath $tmpExtract -Force
            $foundInf = Get-ChildItem -Path $tmpExtract -Recurse -Filter "android_winusb.inf" -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($foundInf) {
                Copy-Item -Path $foundInf.DirectoryName -Destination $driverDir -Recurse -Force
                Remove-Item -Recurse -Force $tmpExtract
                Write-Ok "Google USB Driver を展開しました: $infPath"
                return $infPath
            } else {
                Write-Err "展開した ZIP 内に android_winusb.inf が見つかりませんでした。"
            }
        }
    }

    return $null
}

function Invoke-UsbTroubleshoot {
    Write-Banner "USB / Fastboot / Google USB Driver 診断 & トラブルシューティング"
    $null = Ensure-AdbAvailable

    $adbPath = (Get-Command "adb" -ErrorAction SilentlyContinue).Source
    $fbPath  = (Get-Command "fastboot" -ErrorAction SilentlyContinue).Source
    Write-Host "  [ツールのパス]" -ForegroundColor Cyan
    Write-Host "    adb      : $adbPath"
    Write-Host "    fastboot : $fbPath"
    Write-Host ""

    Write-Host "  [adb devices -l の結果]" -ForegroundColor Cyan
    $adbRaw = (Get-AdbDevicesRaw).Trim()
    if ($adbRaw) { Write-Host $adbRaw } else { Write-Host "    (出力なし)" }
    Write-Host ""

    Write-Host "  [fastboot devices の結果]" -ForegroundColor Cyan
    $fbRaw = (Get-FastbootDevicesRaw).Trim()
    if ($fbRaw) { Write-Host $fbRaw } else { Write-Host "    (出力なし — FASTBOOT モードでない、またはドライバー未適用)" }
    Write-Host ""

    Write-Host "  [デバイスマネージャー上の関連デバイス]" -ForegroundColor Cyan
    $hasErrorDevice = $false
    try {
        $pnpDevs = @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue |
            Where-Object {
                $_.FriendlyName -match "Android|Fastboot|MediaTek|Preloader|Amazon|MT65|WinUSB|ADB|Echo" -or
                $_.InstanceId   -match "VID_1949|VID_18D1|VID_0E8D"
            })
        if ($pnpDevs.Count -gt 0) {
            foreach ($d in $pnpDevs) {
                $color = if ($d.Status -eq "OK") { "Green" } else { "Yellow"; $hasErrorDevice = $true }
                Write-Host "    [$($d.Status)] $($d.Class) | $($d.FriendlyName) | $($d.InstanceId)" -ForegroundColor $color
            }
        } else {
            Write-Host "    (関連デバイスが見つかりません。充電専用ケーブルか電源/モードを確認してください)" -ForegroundColor Yellow
        }
    } catch {
        Write-Warn "Get-PnpDevice での列挙に失敗しました: $($_.Exception.Message)"
    }
    Write-Host ""

    $infPath = Ensure-GoogleUsbDriver -ForcePrompt

    if ($hasErrorDevice -or (-not $fbRaw -and $adbRaw -notmatch "\s+(device|recovery|sideload)(\s|$)")) {
        Write-Host ""
        Write-Host "  [「ほかのデバイス > Android」で認識されない時の直し方]" -ForegroundColor Yellow
        Write-Host "   方法 1（手動で一覧から選択）:" -ForegroundColor White
        Write-Host "     1. デバイスマネージャーで「ほかのデバイス」の Android を右クリック →「ドライバーの更新」"
        Write-Host "     2.「コンピューターを参照してドライバーを検索」"
        Write-Host "     3. ※「次へ」を押さず、「コンピューター上の利用可能なドライバーの一覧から選択します」をクリック"
        Write-Host "     4.「すべてのデバイスを表示」→「次へ」→「ディスク使用…」"
        if ($infPath) {
            Write-Host "     5.「参照…」で次を選ぶ: $infPath"
        } else {
            Write-Host "     5.「参照…」で Google USB Driver フォルダ内の android_winusb.inf を選ぶ"
        }
        Write-Host "     6.「Android Bootloader Interface」を選んで「次へ」→ 警告は「はい」"
        Write-Host ""
        Write-Host "   方法 2（Zadig で WinUSB を当てる・一発で通りやすい）:" -ForegroundColor White
        Write-Host "     1. https://zadig.akeo.ie/ を起動 → Options > List All Devices にチェック"
        Write-Host "     2. Android を選び、右側を WinUSB にして「Install Driver / Replace Driver」"
        Write-Host ""

        if (Confirm-YesNo "デバイスマネージャー (devmgmt.msc) を今すぐ開きますか？" $false) {
            Start-Process "devmgmt.msc"
        }
        if (Confirm-YesNo "ブラウザで Zadig の公式サイトを開きますか？" $false) {
            Start-Process "https://zadig.akeo.ie/"
        }
    } else {
        Write-Ok "重大なドライバーエラーは検出されませんでした。"
    }
}

# ==============================================================================
# Step Functions
# ==============================================================================

function Step-0-Environment {
    Write-Banner "Step 0: PC 環境チェック & 不足ツールの自動構築"
    Write-Info "作業フォルダ: $WorkDir"
    Refresh-Path

    $ok = $true
    $ok = (Ensure-WingetPackage -CommandName "python"   -PackageId "Python.Python.3.12"  -DisplayName "Python 3.12") -and $ok
    $ok = (Ensure-WingetPackage -CommandName "git"      -PackageId "Git.Git"             -DisplayName "Git for Windows") -and $ok
    $adbOk = Ensure-WingetPackage -CommandName "adb"     -PackageId "Google.PlatformTools" -DisplayName "Android SDK Platform-Tools (adb/fastboot)"
    if (-not $adbOk) {
        $adbOk = Ensure-AdbAvailable
    }
    $ok = $adbOk -and $ok

    if (Get-Command "curl.exe" -ErrorAction SilentlyContinue) {
        Write-Ok "curl.exe は利用可能です"
    } else {
        Write-Warn "curl.exe が見つかりません（Invoke-WebRequest で代替します）"
    }

    Write-Host ""
    Write-Info "Google USB Driver の状態を確認中..."
    $null = Ensure-GoogleUsbDriver

    if (-not $ok) {
        Write-Err "必須ツールが不足しています。上記のメッセージを確認してから再実行してください。"
        if (-not (Confirm-YesNo "それでも次へ進みますか？" $false)) { exit 1 }
    }

    Write-Host ""
    Write-Info "バージョン確認:"
    try { Write-Host "    python  : $(python --version 2>&1)" } catch {}
    try { Write-Host "    git     : $(git --version 2>&1)" } catch {}
    try { Write-Host "    adb     : $((adb version 2>&1 | Select-Object -First 1))" } catch {}
    try { Write-Host "    fastboot: $((fastboot --version 2>&1 | Select-Object -First 1))" } catch {}

    Save-Progress 0
    Write-Ok "Step 0 完了"
}

function Step-1-UnlockCheck {
    Write-Banner "Step 1: 本体確認・OTA遮断・ブートローダー解除 ($($DevCfg.AmonetLabel))"
    Write-Host "  [重要チェック]" -ForegroundColor Yellow
    Write-Host "   1. 本体底面の型番が $($DevCfg.Model) ($($DevCfg.Label) / $($DevCfg.Codename)) であること"
    Write-Host "   2. アンロック完了まで Fire OS を Wi-Fi につないで通常起動しないこと"
    Write-Host "   3. データ通信対応 Micro-USB ケーブルを使うこと"
    Write-Host "   4. 電源アダプターを挿したまま作業すること"
    Write-Host ""

    if (-not (Confirm-YesNo "上記 4 点を確認しましたか？" $false)) {
        Write-Warn "確認できるまで作業を中断します。"
        exit 0
    }

    if (Confirm-YesNo "すでにブートローダー解除済みで、TWRP が開ける状態ですか？" $false) {
        Write-Info "アンロック実行をスキップして TWRP 接続確認へ進みます。"
    } else {
        # Search for amonet zip
        $userDownloads = Join-Path $env:USERPROFILE "Downloads"
        $candidates = @()
        foreach ($d in @($DownloadDir, $userDownloads)) {
            if (Test-Path $d) {
                $candidates += Get-ChildItem -Path $d -Filter $DevCfg.AmonetPattern -ErrorAction SilentlyContinue
            }
        }

        if ($candidates.Count -eq 0) {
            Write-Warn "$($DevCfg.AmonetPattern) がまだ見つかりません。"
            Write-Info "XDA Forums（要無料アカウント）から $($DevCfg.AmonetNote)"
            if (Confirm-YesNo "ブラウザで XDA の $($DevCfg.AmonetLabel) スレッドを開きますか？" $true) {
                Start-Process $DevCfg.XdaUnlockUrl
            }
            Write-Info "ダウンロードした ZIP を $DownloadDir （または Downloads）に置いてください。"
            Pause-Enter "配置できたら Enter を押してください"
            foreach ($d in @($DownloadDir, $userDownloads)) {
                if (Test-Path $d) {
                    $candidates += Get-ChildItem -Path $d -Filter $DevCfg.AmonetPattern -ErrorAction SilentlyContinue
                }
            }
        }

        if ($candidates.Count -gt 0) {
            $zip = $candidates | Sort-Object LastWriteTime -Descending | Select-Object -First 1
            Write-Ok "検出: $($zip.FullName)"
            $target = Join-Path $ExtractDir $DevCfg.AmonetLabel
            if (Confirm-YesNo "この ZIP を $target に展開して確認しますか？" $true) {
                if (Test-Path $target) { Remove-Item -Recurse -Force $target }
                Expand-Archive -Path $zip.FullName -DestinationPath $target -Force
                Write-Ok "展開完了: $target"

                $bat = Get-ChildItem -Path $target -Recurse -Filter "fastbrick.bat" -ErrorAction SilentlyContinue | Select-Object -First 1
                if ($bat) {
                    Write-Info "fastbrick.bat を検出: $($bat.FullName)"
                    Write-Warn "これ以降はブートローダーを書き換えます。中断すると起動不能（文鎮化）の恐れがあります。"
                    Write-Warn "事前に XDA スレッドで対象ビルド (LK) の注意書きを必ず確認してください。"
                    $curUsb = Get-EchoUsbState -ExpectedState "fastboot"
                    Write-Info "現在のUSB接続状態: $($curUsb.Summary)"
                    if (Confirm-YesNo "fastboot 接続を自動待機してから起動しますか？（先に3ボタン同時押しでFASTBOOTへ入る場合）" $false) {
                        $null = Wait-ForAdbState -ExpectedState "fastboot" -Instruction "Echo Show 5 を FASTBOOT モード（3ボタン同時押し）で USB 接続してください..."
                    }
                    if (Confirm-ExactWord "fastbrick.bat を起動しますか？" "YES") {
                        Push-Location $bat.DirectoryName
                        try {
                            & .\fastbrick.bat
                        } finally {
                            Pop-Location
                        }
                    } else {
                        Write-Info "fastbrick.bat の自動起動はスキップしました。手動実行後に Enter で続行できます。"
                    }
                } else {
                    Write-Warn "ZIP 内に fastbrick.bat が見つかりませんでした。$target の README / 手順に従ってください。"
                }
            }
        } else {
            Write-Warn "ZIP が見つからないため、手動でアンロックを実施してください。"
        }

        Write-Info "ヒント: Windows で USB 認識しない場合は Google USB ドライバーが必要なことがあります。"
        if (Confirm-YesNo "Google USB ドライバーの公式ページを開きますか？" $false) {
            Start-Process $GoogleUsbUrl
        }
    }

    Write-Host ""
    Write-Info "次に、Echo Show 5 を TWRP 画面にして USB 接続してください。"
    Write-Info "（開き直すには、電源と USB を両方抜いて「音量 ＋」だけを押しながら電源アダプターを挿します）"
    $null = Wait-ForAdbState -ExpectedState "recovery" -Instruction "TWRP 接続を待機しています..."

    Save-Progress 1
    Write-Ok "Step 1 完了"
}

function Step-2-LineageOS {
    $lZip = $DevCfg.LineageZip
    $lUrl = $DevCfg.LineageUrl
    $lSha = $DevCfg.LineageSha256
    $lVer = $DevCfg.LineageVersion
    $kl   = $DevCfg.KeylayoutFile

    Write-Banner "Step 2: LineageOS 18.1 ($($DevCfg.Label) $($DevCfg.Codename) $lVer) のダウンロードと書き込み"

    $zipPath = Join-Path $DownloadDir $lZip
    $needDownload = $true

    if (Test-Path $zipPath) {
        $existingHash = Get-Sha256Lower $zipPath
        if ($existingHash -eq $lSha) {
            Write-Ok "検証済みの $lZip が既に存在します ($existingHash)"
            $needDownload = $false
        } else {
            Write-Warn "既存の $lZip の SHA-256 が一致しません。再ダウンロードします。"
            Remove-Item -Force $zipPath
        }
    }

    if ($needDownload) {
        Download-File -Url $lUrl -OutFile $zipPath
        $actualHash = Get-Sha256Lower $zipPath
        Write-Info "期待値: $lSha"
        Write-Info "計算値: $actualHash"
        if ($actualHash -ne $lSha) {
            throw "SHA-256 が一致しません！ファイルが破損している可能性があります: $zipPath"
        }
        Write-Ok "SHA-256 検証 OK!"
    }

    Write-Host ""
    Write-Warn "ここから Echo Show 5 内の Fire OS とデータはすべて消去されます。"
    if (-not (Confirm-ExactWord "LineageOS 18.1 ($($DevCfg.Codename) $lVer) を書き込みますか？" "YES")) {
        Write-Info "Step 2 の書き込みを中断しました。"
        exit 0
    }

    Write-Host ""
    Write-Host "  書き込み方法を選択してください:" -ForegroundColor White
    Write-Host "   [1] 自動 TWRP 書き込み（推奨: Format Data → push → SHA256検証 → install）"
    Write-Host "   [2] ADB Sideload（TWRP 画面で Format Data → ADB Sideload を手動操作）"
    $mode = Read-Host "  >> 選択 [1/2] (既定: 1)"
    if ([string]::IsNullOrWhiteSpace($mode)) { $mode = "1" }

    $recLine = Wait-ForAdbState -ExpectedState "recovery" -Instruction "TWRP (recovery) 状態の Echo Show 5 ($($DevCfg.Codename)) を確認中..."

    # Safety guard: ensure connected TWRP matches selected generation
    if ($recLine -and ($recLine -match "device:(\S+)")) {
        $detected = $Matches[1]
        if ($detected -ne $DevCfg.Codename) {
            throw "接続中の端末は '$detected' ですが、選択されている世代は '$($DevCfg.Codename)' ($($DevCfg.Label)) です！別機種 ROM の誤書き込みを防ぐため停止しました。"
        }
        Write-Ok "機種コード一致確認 OK: device:$detected"
    }

    if ($mode -eq "1") {
        Write-Info "1/5 Data フォーマットとワイプを実行中..."
        & adb shell "twrp format data"
        & adb shell "twrp wipe cache && twrp wipe dalvik && twrp wipe system"

        Write-Info "2/5 ZIP を端末 (/sdcard/update.zip) へ転送中..."
        & adb shell "mount /data 2>/dev/null; mkdir -p /data/media/0"
        & adb push $zipPath /sdcard/update.zip
        if ($LASTEXITCODE -ne 0) { throw "adb push に失敗しました" }

        Write-Info "3/5 転送後の SHA-256 を検証中..."
        $devHashOut = (& adb shell "sha256sum /sdcard/update.zip" | Out-String).Trim()
        Write-Info "端末側: $devHashOut"
        if ($devHashOut -notlike "$lSha*") {
            throw "端末上の ZIP の SHA-256 が一致しません！"
        }
        Write-Ok "端末上の SHA-256 一致 OK!"

        Write-Info "4/5 LineageOS 18.1 をインストール中（1〜2分・ケーブル抜去厳禁）..."
        & adb shell "twrp install /sdcard/update.zip"
        if ($LASTEXITCODE -ne 0) { throw "twrp install に失敗しました" }

        Write-Info "5/5 一時 ZIP を削除中..."
        & adb shell "rm -f /sdcard/update.zip"
    } else {
        Write-Host ""
        Write-Host "  Echo Show 5 (TWRP) 画面で以下を操作してください:" -ForegroundColor Yellow
        Write-Host "   1. 「Wipe」→「Format Data」→ yes と入力して実行"
        Write-Host "   2. 最初の画面に戻り、「Advanced」→「ADB Sideload」を開始"
        $null = Wait-ForAdbState -ExpectedState "sideload" -Instruction "sideload 状態を待機しています..."
        Write-Info "adb sideload を実行中（数分かかります・ケーブル抜去厳禁）..."
        & adb sideload $zipPath
        Write-Info "TWRP 画面にエラーが出ていないことを確認してください。"
        if (Confirm-YesNo "JP 国コードと $kl を書き込むため、TWRP のままにしますか？" $true) {
            $null = Wait-ForAdbState -ExpectedState "recovery" -Instruction "TWRP のメイン画面に戻り、recovery 認識を待っています..."
        }
    }

    # Optional recommended: JP Wi-Fi country code + generation-specific keylayout
    Write-Host ""
    if (Confirm-YesNo "再起動前に Wi-Fi 国コード JP 固定と $($DevCfg.Label) 用 $kl を書き込みますか？（推奨）" $true) {
        Write-Info "system をマウントして設定を反映中..."
        & adb shell "mkdir -p /tmp/sysmnt; umount /system_root 2>/dev/null; umount /system 2>/dev/null; mount -t ext4 -o rw /dev/block/by-name/system /tmp/sysmnt"
        & adb shell "grep -q ^ro.boot.wificountrycode= /tmp/sysmnt/system/vendor/build.prop || (echo >> /tmp/sysmnt/system/vendor/build.prop && echo ro.boot.wificountrycode=JP >> /tmp/sysmnt/system/vendor/build.prop)"
        & adb shell "echo key 116 WAKEUP > /tmp/sysmnt/system/usr/keylayout/$kl && chown 0:0 /tmp/sysmnt/system/usr/keylayout/$kl && chmod 0644 /tmp/sysmnt/system/usr/keylayout/$kl && chcon u:object_r:system_file:s0 /tmp/sysmnt/system/usr/keylayout/$kl"
        Write-Info "反映確認:"
        & adb shell "grep ^ro.boot.wificountrycode= /tmp/sysmnt/system/vendor/build.prop && ls -laZ /tmp/sysmnt/system/usr/keylayout/$kl && sync && umount /tmp/sysmnt"
        Write-Ok "JP 国コード固定 & $kl の反映完了"
    }

    if (Confirm-YesNo "Echo Show 5 を再起動して LineageOS 18.1 を起動しますか？" $true) {
        & adb reboot
        Write-Ok "再起動コマンドを送信しました（初回起動は 2〜3 分かかります）"
    }

    Save-Progress 2
    Write-Ok "Step 2 完了"
}

function Step-3-UsbDebug {
    Write-Banner "Step 3: LineageOS 初期設定 & USB デバッグ有効化"
    Write-Host "  Echo Show 5 の画面で以下を行ってください:" -ForegroundColor Yellow
    Write-Host "   1. 初期設定で言語を「日本語」にし、自宅 Wi-Fi に接続"
    Write-Host "      （※ 後でキオスク化する場合、Google 等のアカウントは追加しないでください）"
    Write-Host "   2. 「設定」→「タブレット情報」→「ビルド番号」を 7 回連続タップ"
    Write-Host "   3. 「設定」→「システム」→「詳細設定」→「開発者向けオプション」→「USBデバッグ」ON"
    Write-Host "   4. PC と USB 接続し、「このパソコンからのUSBデバッグを常に許可する」にチェックして許可"
    Write-Host ""

    $null = Wait-ForAdbState -ExpectedState "device" -Instruction "LineageOS (device) 状態の接続を待機しています..."

    Write-Info "端末情報・国コード・BLE 機能を確認中..."
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $info = (& adb shell "getprop ro.lineage.version; cmd wifi get-country-code; pm list features | grep bluetooth_le" 2>&1 | ForEach-Object { "$_" }) -join "`n"
    } finally {
        $ErrorActionPreference = $prev
    }
    Write-Host $info -ForegroundColor White

    if ($info -notmatch "bluetooth_le") {
        Write-Warn "feature:android.hardware.bluetooth_le が見当たりません。LineageOS のバージョンを確認してください。"
    } else {
        Write-Ok "BLE 機能を確認しました！"
    }

    Save-Progress 3
    Write-Ok "Step 3 完了"
}

function Step-4-MuseRoomsApk {
    Write-Banner "Step 4: MuseRooms 最新署名済み APK の自動ダウンロード・検証・導入"

    $null = Wait-ForAdbState -ExpectedState "device" -Instruction "USB デバッグ接続を確認中..."

    Write-Info "muserooms/android の最新リリース情報を取得中..."
    $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/muserooms/android/releases/latest" -Headers @{ "User-Agent" = "muserooms-win11-wizard" }
    $tag = $rel.tag_name
    $apkAsset = $rel.assets | Where-Object { $_.name -match "^muse-rooms-v.*\.apk$" } | Select-Object -First 1
    $sumAsset = $rel.assets | Where-Object { $_.name -eq "SHA256SUMS" } | Select-Object -First 1

    if (-not $apkAsset -or -not $sumAsset) {
        throw "最新リリース ($tag) から APK または SHA256SUMS を取得できませんでした。"
    }

    Write-Ok "最新リリース: $tag ($($apkAsset.name))"
    $apkPath = Join-Path $DownloadDir $apkAsset.name
    $sumPath = Join-Path $DownloadDir "SHA256SUMS-$tag"

    Download-File -Url $sumAsset.browser_download_url -OutFile $sumPath
    $expectedHash = ((Get-Content $sumPath -Raw).Trim() -split "\s+")[0].ToLower()

    $needDl = $true
    if (Test-Path $apkPath) {
        if ((Get-Sha256Lower $apkPath) -eq $expectedHash) {
            Write-Ok "検証済みの $($apkAsset.name) が既に存在します"
            $needDl = $false
        } else {
            Remove-Item -Force $apkPath
        }
    }
    if ($needDl) {
        Download-File -Url $apkAsset.browser_download_url -OutFile $apkPath
    }

    $actualHash = Get-Sha256Lower $apkPath
    Write-Info "期待値: $expectedHash"
    Write-Info "計算値: $actualHash"
    if ($actualHash -ne $expectedHash) {
        throw "MuseRooms APK の SHA-256 が一致しません！"
    }
    Write-Ok "APK SHA-256 検証 OK!"

    Write-Info "インストール・オーバーレイ権限付与・起動を実行中..."
    & adb install -r -g $apkPath
    if ($LASTEXITCODE -ne 0) { throw "adb install に失敗しました" }
    & adb shell -n appops set io.github.muserooms SYSTEM_ALERT_WINDOW allow
    & adb shell -n am start -n io.github.muserooms/io.github.muserooms.ui.MainActivity

    Write-Ok "MuseRooms ($tag) をインストールして起動しました！"
    Save-Progress 4
    Write-Ok "Step 4 完了"
}

function Step-5-TokenAndPair {
    Write-Banner "Step 5: SDK トークン登録と Muse アプリのペアリング"

    Write-Info "1. gadgets.muse.ai で SDK トークン (mgst_... / 48文字) を発行します。"
    if (Confirm-YesNo "ブラウザで gadgets.muse.ai/settings/sdk-tokens を開きますか？" $true) {
        Start-Process $MuseTokenUrl
    }

    $tokenScript = Join-Path $DownloadDir "set-sdk-token.ps1"
    if (Confirm-YesNo "公式の set-sdk-token.ps1 をダウンロードしてトークンを Echo Show に送りますか？" $true) {
        $null = Wait-ForAdbState -ExpectedState "device" -Instruction "USB デバッグ接続を確認中..."
        Download-File -Url $SetTokenUrl -OutFile $tokenScript
        Write-Info "プロンプトが出たら mgst_... トークンを貼り付けて Enter を押してください（文字は画面に出ません）。"
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $tokenScript
    }

    Write-Host ""
    Write-Info "ペアリング前の位置情報（Location）状態を確認中..."
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $locMode = (& adb shell "settings get secure location_mode" 2>&1 | ForEach-Object { "$_" }) -join ""
        $locMode = $locMode.Trim()
    } catch {
        $locMode = ""
    } finally {
        $ErrorActionPreference = $prev
    }
    if ($locMode -eq "0") {
        Write-Warn "Echo Show 5 の「位置情報」が OFF です（Android 11 では OFF だと Wi-Fi 一覧がスマホ側に返らず「その他」しか出ません）。"
        if (Confirm-YesNo "ADB から位置情報を ON に切り替えますか？" $true) {
            & adb shell "settings put secure location_mode 3"
            Write-Ok "位置情報を ON にしました。"
        }
    } elseif ($locMode -match "^[123]$") {
        Write-Ok "Echo Show 5 の位置情報は ON です (location_mode=$locMode)"
    }

    Write-Host ""
    Write-Host "  [スマホでのペアリング手順]" -ForegroundColor Yellow
    Write-Host "   1. Echo Show 画面で「次へ」→「受付を開始」（10分間 BLE 待機）"
    Write-Host "   2. スマホの Bluetooth を ON にし、Muse アプリの"
    Write-Host "      「設定 > デバイス > 開発者モード > Allow community devices」を ON"
    Write-Host "   3. 「Add Device」から画面に出ている MuseGadget... を選択"
    Write-Host "   4. 「Wi-Fi ネットワークを選択」画面が出ます:" -ForegroundColor Cyan
    Write-Host "      ・【正常時】Echo Show 5 が接続中（またはスキャンで見つけた）"
    Write-Host "        自宅の Wi-Fi の SSID（ネットワーク名）が一覧に表示されます。"
    Write-Host "        すでにオンラインなので、そのまま選んで続行できます。"
    Write-Host "      ・【異常時】「その他」しか出ない（SSID / パスワードが空欄）場合:"
    Write-Host "        Echo Show 5 の「設定 > 位置情報」を一度 OFF → ON に切り替え、"
    Write-Host "        もう一度やり直してください（改善しない場合は「その他」に自宅 Wi-Fi の"
    Write-Host "        SSID とパスワードを手入力）。"
    Write-Host "      ・※「プロキシ経由でAPIに接続できません」が出た場合は、"
    Write-Host "        Wi-Fi 接続・日付/時刻・国コード JP を確認してください:"
    Write-Host "        adb shell `"cmd wifi get-country-code; date; ping -c 2 api.muse.ai`""
    Write-Host "   5. Echo Show 画面で設定用パスコード（4〜8桁）を設定 →「はじめる」"
    Write-Host "   6. 呼びかけるときは英語寄りに「ヘイ・ミューズ」と区切ると反応しやすいです！"
    Pause-Enter "ペアリングが終わったら Enter を押してください"

    Save-Progress 5
    Write-Ok "Step 5 完了"
}

function Step-6-Kiosk {
    Write-Banner "Step 6 (任意): キオスク（Muse 専用機）にする"
    Write-Info "ホーム画面・通知バー・ロック画面を消し、夜間自動アップデートと上部ボタンでの画面休止を有効にします。"
    Write-Info "（※ 後から PC で元に戻せます）"

    if (-not (Confirm-YesNo "今すぐキオスク化を実行しますか？" $false)) {
        Write-Info "キオスク化はスキップしました。あとから run.bat で Step 6 だけ実行することもできます。"
        return
    }

    Write-Host ""
    Write-Host "  [事前確認]" -ForegroundColor Yellow
    Write-Host "   1. Echo Show の「設定」→「アカウント」に Google 等のアカウントがないこと"
    Write-Host "   2. 「設定」→「システム」→「詳細設定」→「開発者向けオプション」→"
    Write-Host "      「ルート状態でのデバッグ (Rooted debugging)」が ON であること"
    Pause-Enter "確認できたら Enter を押してください"

    $null = Wait-ForAdbState -ExpectedState "device" -Instruction "USB デバッグ接続を確認中..."
    $kioskScript = Join-Path $DownloadDir "setup-kiosk.ps1"
    Download-File -Url $KioskUrl -OutFile $kioskScript
    Write-Info "setup-kiosk.ps1 を実行します（最後に Rooted debugging をオフにするか聞かれたら Enter）..."
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $kioskScript

    Save-Progress 6
    Write-Ok "Step 6 (キオスク化) 完了！"
}

# ==============================================================================
# Main Menu
# ==============================================================================

Clear-Host
Write-Host "==================================================================" -ForegroundColor DarkCyan
Write-Host "  Echo Show 5 (第1世代 H23K37 / 第2世代 C76N8S)" -ForegroundColor White
Write-Host "  LineageOS 18.1 + MuseRooms 自動構築ウィザード (Windows 11)" -ForegroundColor White
Write-Host "==================================================================" -ForegroundColor DarkCyan
Write-Host "  作業フォルダ: $WorkDir"
Write-Host "  ログファイル: $LogFile"

$savedGen = Load-SavedGeneration
if (-not $Gen) {
    $defGen = if ($savedGen) { $savedGen } else { "1" }
    Write-Host ""
    Write-Host "  対象の Echo Show 5 の世代を選んでください（本体底面で確認）:" -ForegroundColor Cyan
    Write-Host "   [1] 第1世代 (2019) — モデル H23K37 / checkers (LineageOS v0.9)"
    Write-Host "   [2] 第2世代 (2021) — モデル C76N8S / cronos   (LineageOS v0.6)"
    $gPick = Read-Host "  >> 世代番号 [既定: $defGen]"
    if ([string]::IsNullOrWhiteSpace($gPick)) { $Gen = $defGen } else { $Gen = $gPick.Trim() }
    if ($Gen -ne "1" -and $Gen -ne "2") {
        throw "世代は 1 または 2 を選んでください: $Gen"
    }
}
$DevCfg = $DeviceConfigs[$Gen]
Write-Ok "選択中の機種: $($DevCfg.Label) / $($DevCfg.Model) / $($DevCfg.Codename)"

$lastDone = Load-Progress
if ($StartStep -lt 0) {
    $suggested = [Math]::Min($lastDone + 1, 6)
    Write-Host ""
    Write-Host "  実行する開始ステップを選んでください:" -ForegroundColor Cyan
    Write-Host "   [0] PC 環境チェック & 自動構築 (winget: Python / Git / adb)"
    Write-Host "   [1] 本体確認 & ブートローダー解除 ($($DevCfg.AmonetLabel) / TWRP)"
    Write-Host "   [2] LineageOS 18.1 $($DevCfg.LineageVersion) 自動DL・検証・書き込み + JP固定/$($DevCfg.KeylayoutFile)"
    Write-Host "   [3] LineageOS 初期設定 & USB デバッグ確認"
    Write-Host "   [4] MuseRooms 最新 APK 自動DL・検証・インストール"
    Write-Host "   [5] SDK トークン登録 & Muse ペアリング案内"
    Write-Host "   [6] （任意）キオスク化 (setup-kiosk.ps1)"
    Write-Host "   [d] USB / Fastboot / Google USB Driver 診断 & トラブル対処"
    Write-Host "   [q] 終了"
    Write-Host ""
    $pick = Read-Host "  >> 開始番号 [既定: $suggested]"
    if ($pick -eq "q") { exit 0 }
    if ($pick -eq "d" -or $pick -eq "D") {
        Invoke-UsbTroubleshoot
        exit 0
    }
    if ([string]::IsNullOrWhiteSpace($pick)) {
        $StartStep = $suggested
    } else {
        $StartStep = [int]$pick
    }
}

$steps = @(
    { Step-0-Environment },
    { Step-1-UnlockCheck },
    { Step-2-LineageOS },
    { Step-3-UsbDebug },
    { Step-4-MuseRoomsApk },
    { Step-5-TokenAndPair },
    { Step-6-Kiosk }
)

try {
    for ($i = $StartStep; $i -lt $steps.Count; $i++) {
        & $steps[$i]
    }
    Write-Banner "全工程が完了しました！"
    Write-Ok "ログ: $LogFile"
    Write-Ok "途中で止めたい場合や再実行したい場合は、もう一度 run.bat を起動すれば続きから再開できます。"
} catch {
    Write-Err "エラーで停止しました: $($_.Exception.Message)"
    Write-Info "ログファイルを確認してください: $LogFile"
    exit 1
}
