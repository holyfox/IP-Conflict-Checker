param(
    [string]$TargetIP
)

# ตรวจสอบสิทธิ์ Administrator ถ้าไม่มีให้ทำการขอสิทธิ์ (UAC Prompt) อัตโนมัติ
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "[INFO] This script requires Administrator privileges for faster detection (clearing ARP cache)." -ForegroundColor Yellow
    Write-Host "[INFO] Requesting elevation... Please click 'Yes' on the UAC prompt." -ForegroundColor Cyan
    
    $argList = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    if ($TargetIP) {
        $argList += " -TargetIP `"$TargetIP`""
    }
    
    Start-Process PowerShell -ArgumentList $argList -Verb RunAs
    exit
}

# หากยังไม่ได้ระบุ IP ให้ถามผู้ใช้ (จะถามในหน้าต่าง Admin ที่เปิดขึ้นมาใหม่)
if (-not $TargetIP) {
    $TargetIP = Read-Host "Please enter the suspicious IP Address"
}

$durationMinutes = 10
$checkIntervalSeconds = 5 # Interval between checks in seconds

Write-Host "Starting IP Conflict Check (ADMIN MODE) for $TargetIP for $durationMinutes minutes" -ForegroundColor Cyan
Write-Host "------------------------------------------------------------"

function Get-MacAddress($ip) {
    # [ADMIN FEATURE]: ล้าง ARP Cache เฉพาะ IP นี้ทิ้งไปเลย เพื่อบังคับให้ค้นหาใหม่ทุกรอบ
    arp -d $ip 2>$null
    
    # Ping to trigger a fresh ARP Request across the network
    ping -n 1 -w 500 $ip | Out-Null
    
    # Read ARP Table
    $arpOutput = arp -a
    
    # Find the line with the IP and extract MAC Address
    $pattern = "\b$([regex]::Escape($ip))\b\s+([0-9a-fA-F\-]{17})"
    foreach ($line in $arpOutput) {
        if ($line -match $pattern) {
            return $matches[1]
        }
    }
    return $null
}

$startTime = Get-Date
$endTime = $startTime.AddMinutes($durationMinutes)
$initialMac = $null
$conflictDetected = $false
$checkCount = 1

while ((Get-Date) -lt $endTime) {
    Write-Host "[$((Get-Date).ToString('HH:mm:ss'))] Check iteration $checkCount..." -NoNewline
    $currentMac = Get-MacAddress $TargetIP
    
    if ($currentMac) {
        if (-not $initialMac) {
            $initialMac = $currentMac
            Write-Host " Found initial MAC Address: $initialMac" -ForegroundColor Cyan
        } elseif ($currentMac -ne $initialMac) {
            Write-Host "`n`n[!WARNING!] IP CONFLICT DETECTED!" -ForegroundColor Red
            Write-Host "Previous MAC Address: $initialMac" -ForegroundColor Red
            Write-Host "New MAC Address: $currentMac" -ForegroundColor Red
            $conflictDetected = $true
            break
        } else {
            Write-Host " MAC Address matched ($currentMac) - OK" -ForegroundColor Green
        }
    } else {
        Write-Host " MAC Address not found (Device might be offline or DAD kicked in)" -ForegroundColor Yellow
    }
    
    $checkCount++
    
    $timeLeft = $endTime - (Get-Date)
    if ($timeLeft.TotalSeconds -le 0) { break }
    
    $sleepTime = [math]::Min($checkIntervalSeconds, [math]::Floor($timeLeft.TotalSeconds))
    if ($sleepTime -le 0) { break }
    
    # Countdown loop
    for ($i = $sleepTime; $i -gt 0; $i--) {
        $minLeft = [math]::Floor($timeLeft.TotalMinutes)
        $secLeft = $timeLeft.Seconds
        $timeString = "{0:00}:{1:00}" -f $minLeft, $secLeft
        Write-Host -NoNewline "`rWaiting $i seconds for next check... (Total time left: $timeString)   "
        Start-Sleep -Seconds 1
        $timeLeft = $endTime - (Get-Date)
    }
    # Clear countdown line
    Write-Host -NoNewline "`r                                                                       `r"
}

Write-Host "`n------------------------------------------------------------"
if ($conflictDetected) {
    Write-Host "=== Result: FAILED ===" -ForegroundColor Red
    Write-Host "IP Address conflict detected ($TargetIP). More than one device is using this IP." -ForegroundColor Red
} else {
    Write-Host "=== Result: PASSED ===" -ForegroundColor Green
    Write-Host "No IP conflict detected during the $durationMinutes minute test (MAC Address did not change)." -ForegroundColor Green
}
Write-Host "------------------------------------------------------------`n"

# หยุดหน้าจอไว้ไม่ให้หน้าต่าง Admin ปิดไปเองหลังทำงานเสร็จ
Write-Host "Press any key to exit..."
$Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown") | Out-Null
