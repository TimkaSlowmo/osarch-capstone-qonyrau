# ONE CSV for every machine, and a check that all operator PCs are identical.
#   .\Collect-Inventory.ps1 -Operators win01,win02
# Each operator PC needs PowerShell remoting enabled (Enable-PSRemoting) - see decisions.md.
param(
    [string[]]$Operators = @($env:COMPUTERNAME),
    [string]$Lin01 = 'admin@192.168.56.10',
    [string]$Out = "inventory-$(Get-Date -Format 'yyyy-MM-dd').csv"
)
$ErrorActionPreference = 'Stop'
$script = Get-Content "$PSScriptRoot\Get-Inventory.ps1" -Raw
$rows = foreach ($pc in $Operators) {
    if ($pc -eq $env:COMPUTERNAME) { & "$PSScriptRoot\Get-Inventory.ps1" }
    else { Invoke-Command -ComputerName $pc -ScriptBlock ([scriptblock]::Create($script)) |
           Select-Object * -ExcludeProperty PSComputerName, RunspaceId, PSShowComputerName }
}
$rows = @($rows) + @(ssh $Lin01 'bash /opt/qonyrau/scripts/bash/inventory.sh' | ConvertFrom-Csv)
$rows | Export-Csv $Out -NoTypeInformation -Encoding UTF8
$rows | Format-Table host, role, cpu, ram_gb, disk_gb, os_build, image_version, apps_hash

# Proof for the client: every operator PC must match the first one on every field except its name and date.
$ops = @($rows | Where-Object role -eq 'operator')
$fields = 'cpu', 'ram_gb', 'disk_gb', 'os', 'os_build', 'image_version', 'apps_hash'
$bad = foreach ($o in $ops) {
    $diff = $fields | Where-Object { "$($o.$_)" -ne "$($ops[0].$_)" }
    if ($diff) { "$($o.host): differs in $($diff -join ', ')" }
}
if ($ops.Count -eq 0) { 'No operator PCs found (missing C:\ProgramData\Qonyrau\image-version.txt).' }
elseif ($bad) { 'NOT IDENTICAL:'; $bad }
else { "IDENTICAL: $($ops.Count) operator PC(s), image $($ops[0].image_version)" }
"saved: $Out"
