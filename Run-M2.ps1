#Requires -Version 5.1
#Requires -RunAsAdministrator
# Milestone 2 test run on one laptop: this Windows = win01, Ubuntu in WSL2 = lin01.
# Prepares lin01, onboards test.op twice, collects the inventory, saves evidence, removes test.op.
# Works in the PowerShell that is built into Windows (5.1), nothing extra to install.
param([string]$Distro = 'Ubuntu')
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$log = Join-Path $PSScriptRoot 'evidence\m2-run.txt'
function Check($what) { if ($LASTEXITCODE -ne 0) { throw "$what failed (exit $LASTEXITCODE)" } }
# The temporary password must never reach the public repository.
function Save {
    process {
        $line = "$_" -replace '(shown once, same on both nodes\): ).*', '$1[hidden]'
        Add-Content -Path $log -Value $line -Encoding UTF8
        $line
    }
}

wsl -d $Distro -u root true; Check 'Starting Ubuntu in WSL'
if (Get-LocalUser -Name 'test.op' -ErrorAction SilentlyContinue) { throw 'Account test.op already exists on this PC. Remove it first.' }
$keep = Start-Process wsl -ArgumentList '-d', $Distro, '-u', 'root', 'sleep', '1200' -WindowStyle Hidden -PassThru   # keeps WSL awake
try {
    $key = "$HOME\.ssh\id_ed25519"
    if (-not (Test-Path $key)) {
        New-Item -ItemType Directory -Force "$HOME\.ssh" | Out-Null
        # cmd passes the empty passphrase "" correctly in every PowerShell version
        cmd /c "ssh-keygen -q -t ed25519 -N """" -f ""%USERPROFILE%\.ssh\id_ed25519"""; Check 'ssh-keygen'
    }
    Get-Content "$key.pub" | wsl -d $Distro -u root bash scripts/bash/setup-lin01.sh; Check 'setup-lin01.sh'
    $ip = @((wsl -d $Distro -u root hostname -I) -split '\s+' | Where-Object { $_ })[0]
    $lin = "admin@$ip"
    ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new $lin true; Check 'SSH to lin01'

    $img = 'C:\ProgramData\Qonyrau\image-version.txt'
    if (-not (Test-Path $img)) {
        New-Item -ItemType Directory -Force (Split-Path $img) | Out-Null
        'qonyrau-op-1.0' | Set-Content $img
    }
    Set-Content -Path $log -Value "Milestone 2 test run, $(Get-Date -Format 'yyyy-MM-dd HH:mm')" -Encoding UTF8
    'win01 = a Windows laptop, lin01 = Ubuntu in WSL2 on the same laptop (not the two VMs from architecture.md yet)' | Save
    'The image version label on win01 was written by this script: the laptop was not built from the golden image.' | Save
    '--- ping win01 -> lin01' | Save
    ping -n 2 $ip | Save
    '--- ping lin01 -> win01 (Windows Firewall may block it)' | Save
    $gw = (wsl -d $Distro -u root ip route show default) -split '\s+' | Select-Object -Index 2
    wsl -d $Distro -u root ping -c 2 -W 2 $gw | Save
    foreach ($n in 1, 2) {
        "--- onboarding test.op, run $n" | Save
        & "$PSScriptRoot\scripts\powershell\Add-Employee.ps1" -Login test.op -Role operator -Lin01 $lin | Out-String -Stream -Width 200 | Save
    }
    '--- check on both nodes' | Save
    Get-LocalUser test.op | Out-String -Stream -Width 200 | Save
    ssh $lin id test.op | Save; Check 'test.op on lin01'
    '--- inventory' | Save
    & "$PSScriptRoot\scripts\powershell\Collect-Inventory.ps1" -Lin01 $lin -Out reports/inventory.csv | Out-String -Stream -Width 200 | Save
    'DONE. Evidence: evidence/m2-run.txt, report: reports/inventory.csv'
} finally {
    if (Get-LocalUser -Name 'test.op' -ErrorAction SilentlyContinue) { Remove-LocalUser -Name 'test.op' }
    wsl -d $Distro -u root bash -c "id test.op >/dev/null 2>&1 && userdel -r test.op 2>/dev/null; rm -rf /srv/share/test.op; [ -f /srv/share/roster.csv ] && sed -i '/^test\.op,/d' /srv/share/roster.csv; true"
    if (-not $keep.HasExited) { Stop-Process -Id $keep.Id -ErrorAction SilentlyContinue }
}
