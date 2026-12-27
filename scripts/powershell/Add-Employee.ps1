#Requires -RunAsAdministrator
# ONE command: create (or repair) an employee on win01 AND lin01. Safe to run twice.
#   .\Add-Employee.ps1 -Login aidana.k -Role operator
#   .\Add-Employee.ps1 -FromRoster      # after a re-image: re-create everyone from lin01's roster
param(
    [Parameter(ParameterSetName = 'One', Mandatory)][string]$Login,
    [Parameter(ParameterSetName = 'One', Mandatory)][ValidateSet('operator', 'supervisor', 'trainer', 'manager')][string]$Role,
    [Parameter(ParameterSetName = 'Roster', Mandatory)][switch]$FromRoster,
    [string]$Lin01 = 'admin@192.168.56.10'
)
$ErrorActionPreference = 'Stop'
$onboard = '/opt/qonyrau/scripts/bash/onboard.sh'

function Add-One([string]$L, [string]$R) {
    # One random temporary password for both nodes, shown once, changed at first logon.
    $plain = -join ((48..57) + (65..90) + (97..122) | Get-Random -Count 12 | ForEach-Object { [char]$_ })
    $secure = ConvertTo-SecureString $plain -AsPlainText -Force
    $isNew = -not (Get-LocalUser -Name $L -ErrorAction SilentlyContinue)
    & "$PSScriptRoot\New-Employee.ps1" -Login $L -Role $R -Password $secure
    # The password goes through stdin, never on the ssh command line.
    $plain | ssh $Lin01 "sudo $onboard $L $R --password-stdin"
    if ($LASTEXITCODE -ne 0) { throw "lin01: onboard.sh failed for $L (exit $LASTEXITCODE)" }
    if ($isNew) { "temporary password for $L (shown once, same on both nodes): $plain" }
}

if ($FromRoster) {
    $roster = ssh $Lin01 'cat /srv/share/roster.csv' | ConvertFrom-Csv
    foreach ($e in $roster) { Add-One $e.login $e.role }
} else {
    Add-One $Login $Role
}
