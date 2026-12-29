$ErrorActionPreference = "Continue"

$Project = "$env:USERPROFILE\Desktop\VERITAS"
$Adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
$Emulator = "$env:LOCALAPPDATA\Android\Sdk\emulator\emulator.exe"
$Package = "com.veritas.app.veritas"
$Port = 8010
$AVD = "Pixel_7"
$Report = Join-Path $Project "VERITAS_COMPLETE_RECOVERY_REPORT.txt"

$Results = New-Object System.Collections.Generic.List[object]

function Add-Result {
    param(
        [string]$Name,
        [string]$Status,
        [string]$Details
    )

    $Results.Add([PSCustomObject]@{
        Name = $Name
        Status = $Status
        Details = $Details
    })

    $Color = "Yellow"
    if ($Status -eq "PASS") { $Color = "Green" }
    if ($Status -eq "FAIL") { $Color = "Red" }

    Write-Host "[$Status] $Name - $Details" -ForegroundColor $Color
}

function Test-Endpoint {
    param([string]$Url)

    try {
        return Invoke-RestMethod -Uri $Url -TimeoutSec 5
    }
    catch {
        return $null
    }
}

Write-Host "`n==================================================" -ForegroundColor Cyan
Write-Host "       VERITAS COMPLETE AUTOMATED RECOVERY" -ForegroundColor Cyan
Write-Host "==================================================" -ForegroundColor Cyan

Set-Location $Project

# 1. PROJECT
Write-Host "`n===== 1. PROJECT =====" -ForegroundColor Cyan

if (Test-Path $Project) {
    Add-Result "Project directory" "PASS" $Project
}
else {
    Add-Result "Project directory" "FAIL" "Project directory missing"
    throw "Project directory not found."
}

# 2. PYTHON ENVIRONMENT
Write-Host "`n===== 2. PYTHON ENVIRONMENT =====" -ForegroundColor Cyan

$Python = $null
$Uvicorn = $null

foreach ($Folder in @("backend\.venv", "backend\venv")) {
    $P = Join-Path $Project "$Folder\Scripts\python.exe"
    $U = Join-Path $Project "$Folder\Scripts\uvicorn.exe"

    if ((Test-Path $P) -and (Test-Path $U)) {
        $Python = $P
        $Uvicorn = $U
        break
    }
}

if ($Python) {
    Add-Result "Python environment" "PASS" $Python
    Add-Result "Uvicorn executable" "PASS" $Uvicorn
}
else {
    Add-Result "Python environment" "FAIL" "Python or Uvicorn missing"
}

# 3. BACKEND FILES
Write-Host "`n===== 3. BACKEND FILES =====" -ForegroundColor Cyan

foreach ($File in @(
    "backend\app\main.py",
    "backend\app\core\config.py",
    "backend\app\core\security.py"
)) {
    if (Test-Path (Join-Path $Project $File)) {
        Add-Result "Backend file" "PASS" $File
    }
    else {
        Add-Result "Backend file" "FAIL" "$File missing"
    }
}

# 4. BACKEND HEALTH BEFORE STARTUP
Write-Host "`n===== 4. BACKEND STARTUP =====" -ForegroundColor Cyan

$Health = Test-Endpoint "http://127.0.0.1:8010/health"

if ($Health) {
    Add-Result "Existing backend" "PASS" "Already responding on port 8010"
}
elseif ($Uvicorn) {
    $PortOwner = Get-NetTCPConnection -State Listen -LocalPort 8010 -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if ($PortOwner) {
        Add-Result "Port 8010" "FAIL" "Port occupied by PID $($PortOwner.OwningProcess), but health endpoint failed"
    }
    else {
        $Stdout = Join-Path $Project "backend_recovery_stdout.log"
        $Stderr = Join-Path $Project "backend_recovery_stderr.log"

        try {
            $BackendProcess = Start-Process `
                -FilePath $Uvicorn `
                -ArgumentList "backend.app.main:app --host 0.0.0.0 --port 8010" `
                -WorkingDirectory $Project `
                -PassThru `
                -WindowStyle Hidden `
                -RedirectStandardOutput $Stdout `
                -RedirectStandardError $Stderr

            Add-Result "Backend process" "PASS" "Started PID $($BackendProcess.Id)"
        }
        catch {
            Add-Result "Backend process" "FAIL" $_.Exception.Message
        }
    }
}
else {
    Add-Result "Backend process" "FAIL" "Uvicorn unavailable"
}

# 5. HEALTH RETRY
Write-Host "`n===== 5. BACKEND HEALTH =====" -ForegroundColor Cyan

$Health = $null

for ($i = 1; $i -le 20; $i++) {
    $Health = Test-Endpoint "http://127.0.0.1:8010/health"
    if ($Health) { break }
    Start-Sleep -Seconds 2
}

if ($Health) {
    Add-Result "Backend health" "PASS" ($Health | ConvertTo-Json -Compress)
}
else {
    Add-Result "Backend health" "FAIL" "No health response after 40 seconds"

    $ErrorLog = Join-Path $Project "backend_recovery_stderr.log"
    if (Test-Path $ErrorLog) {
        Write-Host "`n===== BACKEND ERROR LOG =====" -ForegroundColor Red
        Get-Content $ErrorLog -Tail 40
    }
}

# 6. OPENAPI
Write-Host "`n===== 6. OPENAPI =====" -ForegroundColor Cyan

$Api = Test-Endpoint "http://127.0.0.1:8010/api/v1/openapi.json"

if ($Api) {
    $RouteCount = @($Api.paths.PSObject.Properties).Count
    Add-Result "OpenAPI" "PASS" "Title: $($Api.info.title); Routes: $RouteCount"
}
else {
    Add-Result "OpenAPI" "FAIL" "OpenAPI endpoint unavailable"
}

# 7. ANDROID SDK
Write-Host "`n===== 7. ANDROID SDK =====" -ForegroundColor Cyan

if (Test-Path $Adb) {
    Add-Result "ADB" "PASS" $Adb
}
else {
    Add-Result "ADB" "FAIL" "ADB not found"
}

if (Test-Path $Emulator) {
    Add-Result "Emulator executable" "PASS" $Emulator
}
else {
    Add-Result "Emulator executable" "FAIL" "Emulator not found"
}

# 8. EMULATOR START
Write-Host "`n===== 8. ANDROID EMULATOR =====" -ForegroundColor Cyan

$DeviceConnected = $false

if (Test-Path $Adb) {
    & $Adb start-server | Out-Null
    Start-Sleep -Seconds 2

    $Devices = @(& $Adb devices)

    $DeviceConnected = @(
        $Devices | Where-Object { $_ -match "^\S+\s+device$" }
    ).Count -gt 0

    if (-not $DeviceConnected -and (Test-Path $Emulator)) {
        $RunningAVD = Get-CimInstance Win32_Process -Filter "Name='emulator.exe'" |
            Where-Object { $_.CommandLine -match "-avd\s+$AVD" }

        if (-not $RunningAVD) {
            try {
                Start-Process -FilePath $Emulator `
                    -ArgumentList "-avd $AVD" `
                    -WorkingDirectory (Split-Path $Emulator)

                Add-Result "Emulator startup" "PASS" "Started AVD $AVD"
            }
            catch {
                Add-Result "Emulator startup" "FAIL" $_.Exception.Message
            }
        }
        else {
            Add-Result "Emulator startup" "PASS" "AVD process already running"
        }

        Write-Host "Waiting for Android emulator boot..." -ForegroundColor Yellow

        for ($i = 1; $i -le 90; $i++) {
            Start-Sleep -Seconds 2

            $Devices = @(& $Adb devices)
            $DeviceConnected = @(
                $Devices | Where-Object { $_ -match "^\S+\s+device$" }
            ).Count -gt 0

            if ($DeviceConnected) { break }
        }
    }

    if ($DeviceConnected) {
        Add-Result "Android ADB connection" "PASS" "Device connected"
    }
    else {
        Add-Result "Android ADB connection" "WARN" "No device connected after waiting"
    }
}

# 9. ANDROID BOOT
Write-Host "`n===== 9. ANDROID BOOT =====" -ForegroundColor Cyan

if ($DeviceConnected) {
    $Boot = ""

    for ($i = 1; $i -le 60; $i++) {
        $Boot = (& $Adb shell getprop sys.boot_completed 2>$null | Out-String).Trim()
        if ($Boot -eq "1") { break }
        Start-Sleep -Seconds 2
    }

    if ($Boot -eq "1") {
        Add-Result "Android boot" "PASS" "Boot completed"
    }
    else {
        Add-Result "Android boot" "WARN" "Device connected but boot not confirmed"
    }
}
else {
    Add-Result "Android boot" "WARN" "No connected device"
}

# 10. INSTALLED APP
Write-Host "`n===== 10. VERITAS APP =====" -ForegroundColor Cyan

if ($DeviceConnected) {
    $Installed = (& $Adb shell pm path $Package 2>$null | Out-String).Trim()

    if ($Installed -match "package:") {
        Add-Result "VERITAS installed" "PASS" $Installed
    }
    else {
        Add-Result "VERITAS installed" "WARN" "App not installed; Flutter run can install it"
    }
}
else {
    Add-Result "VERITAS installed" "WARN" "No connected Android device"
}

# 11. APK
Write-Host "`n===== 11. DEBUG APK =====" -ForegroundColor Cyan

$APK = Join-Path $Project "build\app\outputs\flutter-apk\app-debug.apk"

if (Test-Path $APK) {
    $APKInfo = Get-Item $APK
    Add-Result "Debug APK" "PASS" "$([math]::Round($APKInfo.Length / 1MB, 2)) MB"
}
else {
    Add-Result "Debug APK" "WARN" "Existing debug APK not found"
}

# 12. GIT - READ ONLY
Write-Host "`n===== 12. GIT SAFETY =====" -ForegroundColor Cyan

$GitRoot = git -C $Project rev-parse --show-toplevel 2>$null

if ($LASTEXITCODE -eq 0 -and $GitRoot) {
    $GitBranch = git -C $Project branch --show-current
    $GitRemote = git -C $Project remote get-url origin 2>$null

    Write-Host "Git root: $GitRoot"
    Write-Host "Git branch: $GitBranch"
    Write-Host "Git remote: $GitRemote"

    $NormalizedRoot = $GitRoot.Trim().Replace("\","/").TrimEnd("/")
    $NormalizedProject = $Project.Replace("\","/").TrimEnd("/")

    if ($NormalizedRoot -eq $NormalizedProject) {
        Add-Result "Git boundary" "PASS" "VERITAS has its own Git root"
    }
    else {
        Add-Result "Git boundary" "WARN" "VERITAS inherits parent Desktop repository"
    }
}
else {
    Add-Result "Git repository" "WARN" "No Git repository found"
}

# 13. FINAL SUMMARY
Write-Host "`n==================================================" -ForegroundColor Cyan
Write-Host "             RECOVERY RESULTS" -ForegroundColor Cyan
Write-Host "==================================================" -ForegroundColor Cyan

$Pass = @($Results | Where-Object { $_.Status -eq "PASS" }).Count
$Fail = @($Results | Where-Object { $_.Status -eq "FAIL" }).Count
$Warn = @($Results | Where-Object { $_.Status -eq "WARN" }).Count

Write-Host "PASS: $Pass" -ForegroundColor Green
Write-Host "FAIL: $Fail" -ForegroundColor Red
Write-Host "WARN: $Warn" -ForegroundColor Yellow

$Verdict = "REVIEW REQUIRED"
if ($Fail -gt 0) {
    $Verdict = "FAILURES FOUND"
}
elseif ($Warn -eq 0) {
    $Verdict = "ALL CHECKED ITEMS PASSED"
}

Write-Host "VERDICT: $Verdict" -ForegroundColor Cyan

$ReportLines = @(
    "VERITAS COMPLETE RECOVERY REPORT"
    "Date: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
    "Project: $Project"
    "PASS: $Pass"
    "FAIL: $Fail"
    "WARN: $Warn"
    "VERDICT: $Verdict"
    ""
    "DETAILED RESULTS"
)

foreach ($Item in $Results) {
    $ReportLines += "[$($Item.Status)] $($Item.Name) - $($Item.Details)"
}

$ReportLines | Set-Content -Path $Report -Encoding UTF8

Write-Host "`nReport: $Report" -ForegroundColor Green

# 14. FLUTTER E2E LAUNCH
Write-Host "`n==================================================" -ForegroundColor Cyan
Write-Host "             FLUTTER APP LAUNCH" -ForegroundColor Cyan
Write-Host "==================================================" -ForegroundColor Cyan

if ($DeviceConnected -and $Boot -eq "1" -and $Health) {
    $Flutter = Get-Command flutter -ErrorAction SilentlyContinue

    if ($Flutter) {
        Write-Host "Launching VERITAS with emulator backend URL:" -ForegroundColor Green
        Write-Host "http://10.0.2.2:8010" -ForegroundColor Green
        Write-Host "Flutter run will install/update the app and launch it." -ForegroundColor Yellow
        Write-Host "Use Ctrl+C in this window to stop Flutter run." -ForegroundColor Yellow

        & flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8010
    }
    else {
        Write-Host "Flutter command not found in PATH." -ForegroundColor Red
    }
}
else {
    Write-Host "Flutter launch skipped: backend health or Android boot is not confirmed." -ForegroundColor Yellow
}

Write-Host "`nVERITAS recovery script finished." -ForegroundColor Cyan
