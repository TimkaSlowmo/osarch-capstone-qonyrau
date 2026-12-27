#Requires -RunAsAdministrator
# Create (or repair) one employee on this Windows node. Safe to run twice.
param(
    [Parameter(Mandatory)][ValidatePattern('^[a-z][a-z0-9._-]{1,19}$')][string]$Login,
    [Parameter(Mandatory)][ValidateSet('operator', 'supervisor', 'trainer', 'manager')][string]$Role,
    [securestring]$Password   # given by Add-Employee.ps1; asked for if missing
)
$ErrorActionPreference = 'Stop'
$group = @{ operator = 'operators'; supervisor = 'supervisors'; trainer = 'trainers'; manager = 'managers' }[$Role]

if (-not (Get-LocalGroup -Name $group -ErrorAction SilentlyContinue)) {
    New-LocalGroup -Name $group | Out-Null
}
if (Get-LocalUser -Name $Login -ErrorAction SilentlyContinue) {
    "user $Login exists, password not changed"
} else {
    if (-not $Password) { $Password = Read-Host "Temporary password for $Login" -AsSecureString }
    New-LocalUser -Name $Login -Password $Password | Out-Null
    net user $Login /logonpasswordchg:yes | Out-Null      # must change at first logon
    # S-1-5-32-545 is the built-in Users group in every Windows language.
    Add-LocalGroupMember -SID 'S-1-5-32-545' -Member $Login
    "user $Login created"
}
if (-not (Get-LocalGroupMember -Group $group | Where-Object Name -like "*\$Login")) {
    Add-LocalGroupMember -Group $group -Member $Login
}
Get-LocalUser -Name $Login | Select-Object Name, Enabled
"group: $group"
