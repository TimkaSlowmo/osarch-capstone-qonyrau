# Inventory row for this Windows machine (same columns as inventory.sh).
param([string]$Out)            # no -Out: return the object; with -Out: add/replace row in that CSV
$ErrorActionPreference = 'Stop'
$cs   = Get-CimInstance Win32_ComputerSystem
$osi  = Get-CimInstance Win32_OperatingSystem
$disk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$($env:SystemDrive)'"
$imageFile = 'C:\ProgramData\Qonyrau\image-version.txt'
# Fingerprint of installed programs: identical operator PCs give an identical hash.
$apps = Get-ItemProperty 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
                         'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue |
        Where-Object DisplayName | ForEach-Object { "$($_.DisplayName) $($_.DisplayVersion)" } | Sort-Object -Unique
$bytes = [Text.Encoding]::UTF8.GetBytes(($apps -join "`n"))
$hash  = -join ([Security.Cryptography.SHA256]::Create().ComputeHash($bytes)[0..7] | ForEach-Object { $_.ToString('x2') })
$row = [pscustomobject]@{
    host          = $env:COMPUTERNAME
    role          = if (Test-Path $imageFile) { 'operator' } else { 'other' }
    cpu           = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name.Trim()
    ram_gb        = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
    disk_gb       = [math]::Round($disk.Size / 1GB)
    os            = $osi.Caption
    os_build      = $osi.BuildNumber
    image_version = if (Test-Path $imageFile) { (Get-Content $imageFile -First 1).Trim() } else { 'none' }
    apps_hash     = $hash
    collected     = Get-Date -Format 'yyyy-MM-dd'
}
if (-not $Out) { return $row }
$rows = @()
if (Test-Path $Out) { $rows = @(Import-Csv $Out | Where-Object host -ne $row.host) }
@($rows) + $row | Export-Csv $Out -NoTypeInformation -Encoding UTF8
Import-Csv $Out | Format-Table
