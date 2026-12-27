# OSA Capstone — Team 14 — Variant 4, Qonyrau Call Centre
Team: Adilkhan Adiya, Jaxibekov Temirlan, Potapov Yaroslav

Client: Yerlan B., operations manager. 30 operators, 3 shift supervisors, 1 trainer, 1 manager.
Request: every operator place identical; a broken PC working again in five minutes.
Special requirement: one standard operator image, re-deployable in minutes, and an inventory that proves all operator PCs are identical.

## Deploy
Follow `evidence/deployment-walkthrough.md` (Milestone 3). Network and roles: `docs/architecture.md`.

Milestone 2 test on one laptop: `powershell -ExecutionPolicy Bypass -File Run-M2.ps1` in PowerShell as administrator. lin01 is then a QEMU VM on the same laptop (decision 8).

## Scripts and why each shell
| File | Runs on | What it does | Why this shell |
|---|---|---|---|
| scripts/powershell/Add-Employee.ps1 | win01 | ONE command: employee on win01 and lin01; `-FromRoster` re-creates everyone after a re-image | the operator side is Windows; local accounts are objects in PowerShell; OpenSSH client is built into Windows |
| scripts/powershell/New-Employee.ps1 | win01 | local account, role group, first-logon password change; safe twice | PowerShell: `New-LocalUser`, `Add-LocalGroupMember` |
| scripts/bash/onboard.sh | lin01 | account, role group, folder on the share, roster line; safe twice | bash: `useradd`, `chpasswd`, `install` are native on Ubuntu |
| scripts/powershell/Get-Inventory.ps1 | every Windows PC | CPU, RAM, disk, OS, build, image version, fingerprint of installed programs | CIM and the registry are only reachable well from PowerShell |
| scripts/bash/inventory.sh | lin01 | the same columns for the Linux node | `lscpu`, `/proc/meminfo`, `dpkg-query` |
| scripts/powershell/Collect-Inventory.ps1 | win01 | one CSV for every machine + IDENTICAL / NOT IDENTICAL check of operator PCs | needs objects to compare fields |
| scripts/powershell/Start-Lin01.ps1 | win01 | test lin01: installs QEMU, downloads Ubuntu 24.04 (hash checked), starts the VM, waits for SSH | installs and starts Windows programs |
| Run-M2.ps1 | win01 | Milestone 2 test run on one laptop: starts and prepares lin01, onboards test.op twice, inventory, evidence, removes test.op | drives Windows and calls lin01 over SSH |
| scripts/bash/setup-lin01.sh | lin01 | SSH, the admin account, copies the scripts, sudo rule | bash: package manager and system files |

## Roles (agreed in writing — fill in and commit)
| Member | Owns | Reviews |
|---|---|---|
| Jaxibekov Temirlan | lin01, onboarding, inventory | Windows image |
| Adilkhan Adiya | ____ | ____ |
| Potapov Yaroslav | ____ | ____ |

Everyone must be able to explain every line (60-second rule).

## AI use
| File | Tool | For what |
|---|---|---|
| scripts/, docs/, README.md | Claude (Anthropic) | first draft; also debugging of the test run. Run on 27.12.2026 on Temirlan's laptop: evidence/m2-run.txt, reports/inventory.csv. Not yet run on the VMs from docs/architecture.md |
