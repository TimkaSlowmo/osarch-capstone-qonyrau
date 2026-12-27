#Requires -Version 5.1
#Requires -RunAsAdministrator
# Milestone 2 test run on one laptop: this Windows = win01, an Ubuntu VM in QEMU = lin01.
# Prepares lin01, onboards test.op twice, collects the inventory, saves evidence, removes test.op.
# Works in the PowerShell that is built into Windows (5.1), nothing extra to install.
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$log   = Join-Path $PSScriptRoot 'evidence\m2-run.txt'
$lin   = 'ssh://admin@127.0.0.1:2222'    # the account the scripts use: may run only onboard.sh as root
$setup = 'ssh://ubuntu@127.0.0.1:2222'   # the VM's first account: used here only to prepare and clean up lin01
function Check($what) { if ($LASTEXITCODE -ne 0) { throw "$what failed (exit $LASTEXITCODE)" } }
# The temporary password must never reach the public repository.
function Save {
    process {
        $line = "$_" -replace '(shown once, same on both nodes\): ).*', '$1[hidden]'
        Add-Content -Path $log -Value $line -Encoding UTF8
        $line
    }
}

if (Get-LocalUser -Name 'test.op' -ErrorAction SilentlyContinue) { throw 'Account test.op already exists on this PC. Remove it first.' }
& "$PSScriptRoot\scripts\powershell\Start-Lin01.ps1"
try {
    scp -q -P 2222 -r scripts ubuntu@127.0.0.1:; Check 'Copying the scripts to lin01'
    Get-Content "$HOME\.ssh\id_ed25519.pub" | ssh $setup 'sudo bash scripts/bash/setup-lin01.sh'; Check 'setup-lin01.sh'
    ssh -o BatchMode=yes $lin true; Check 'SSH to lin01 as admin'

    $img = 'C:\ProgramData\Qonyrau\image-version.txt'
    if (-not (Test-Path $img)) {
        New-Item -ItemType Directory -Force (Split-Path $img) | Out-Null
        'qonyrau-op-1.0' | Set-Content $img
    }
    Set-Content -Path $log -Value "Milestone 2 test run, $(Get-Date -Format 'yyyy-MM-dd HH:mm')" -Encoding UTF8
    'win01 = a Windows laptop, lin01 = Ubuntu 24.04 VM in QEMU on the same laptop (not on the host-only network from architecture.md yet)' | Save
    'The image version label on win01 was written by this script: the laptop was not built from the golden image.' | Save
    '--- win01 -> lin01 over SSH (the QEMU user network forwards one port and does not carry ping)' | Save
    ssh $lin 'hostname; uname -sr; ip -4 -br address' | Save; Check 'lin01 details'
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
    ssh -o BatchMode=yes -o ConnectTimeout=10 $setup "id test.op >/dev/null 2>&1 && sudo userdel -r test.op 2>/dev/null; sudo rm -rf /srv/share/test.op; [ -f /srv/share/roster.csv ] && sudo sed -i '/^test\.op,/d' /srv/share/roster.csv; true"
}
