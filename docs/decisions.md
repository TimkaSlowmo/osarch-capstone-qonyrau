# Decision log

## Decision 1: host-only network, NAT only on lin01
**Date:** 21.12.2026 (proposed, confirm with the team)
**Considered:** NAT only, host-only, bridged
**Chose:** host-only for all nodes, plus a NAT adapter on lin01 for apt
**Why:** the same addresses on all three of our laptops and on campus; the demo does not depend on outside DHCP.
**Cost:** operator PCs have no internet in the lab; a real call centre needs a router and a phone system on the network.

## Decision 2: static addresses
**Date:** 21.12.2026 (proposed)
**Considered:** hypervisor DHCP, own DHCP server, static
**Chose:** static (.10 server, .20+ operator PCs)
**Why:** scripts and runbooks use fixed addresses; a re-imaged PC gets the same address back.
**Cost:** each clone needs its name and address set by hand (one step in the walkthrough); 30 real desks would need DHCP reservations.

## Decision 3: one golden image as a VM export, not a deployment server
**Date:** 21.12.2026 (proposed)
**Considered:** WDS/MDT deployment server, Clonezilla, VM export (OVA) + sysprep
**Chose:** sysprepped Windows VM exported to /srv/images on lin01, version written to C:\ProgramData\Qonyrau\image-version.txt
**Why:** importing a VM takes minutes and every step can be shown live; WDS needs a Windows Server and a domain we do not have.
**Cost:** works for VMs, not for real hardware; in production the same image would go through WDS or Clonezilla.

## Decision 4: the gap — a re-image wipes the operator's data and accounts
**Date:** 21.12.2026 (proposed)
**The client did not say:** what happens to the operator's files, notes and account when the PC is replaced in five minutes.
**Considered:** keep data on the PC and copy it back, roaming profiles (needs a domain), data on a share + roster
**Chose:** personal folders on lin01 (/srv/share/<login>), and a roster (/srv/share/roster.csv) from which `Add-Employee.ps1 -FromRoster` re-creates every account on a fresh clone.
**Why:** nothing that matters lives on the PC, so any PC can be thrown away.
**Cost:** if lin01 is down, operators lose their folders until it is back (runbook in Milestone 3); local accounts are not central logins.

## Decision 5: one onboarding command runs from win01 over SSH
**Date:** 21.12.2026 (proposed)
**Considered:** bash on lin01 reaching Windows (needs OpenSSH Server on every PC), two separate commands, PowerShell on win01 calling lin01 over SSH
**Chose:** `Add-Employee.ps1` on win01: creates the local account, then runs `onboard.sh` on lin01 through `ssh`
**Why:** the OpenSSH client is built into Windows; only lin01 needs an SSH server, which it has anyway.
**Cost:** needs a key for admin@lin01 and a sudoers line that allows only onboard.sh without a password.

## Decision 6: one temporary password for both nodes, passed through stdin
**Date:** 21.12.2026 (proposed)
**Considered:** two different passwords, password as a command argument, one password through stdin
**Chose:** a random 12-character password, shown once, sent to lin01 through stdin, change forced at first login on both nodes
**Why:** an argument is visible in `ps` and in shell history; one password is easier for a new operator.
**Cost:** the admin sees the password once on screen.

## Decision 7: "identical" means the same hardware, OS build, image version and program list
**Date:** 21.12.2026 (proposed)
**Considered:** comparing only the OS name, comparing full program lists, a short fingerprint
**Chose:** inventory columns os_build, image_version and apps_hash (SHA-256 of the sorted program list); `Collect-Inventory.ps1` prints IDENTICAL or the fields that differ
**Why:** the client asked for proof, not a promise; one hash column shows a changed program at a glance.
**Cost:** a hash says *that* something differs, not *what*; for that, compare the two program lists.

## Decision 8: QEMU without hardware acceleration for the Milestone 2 test
**Date:** 27.12.2026 (proposed, confirm with the team)
**Considered:** Ubuntu in WSL2, VirtualBox, QEMU with software emulation
**Chose:** an Ubuntu 24.04 VM in QEMU, software emulation (tcg), SSH through a forwarded port on 127.0.0.1
**Why:** WSL2 was tried first: Windows 11 build 26300 on this laptop could not enable VirtualMachinePlatform (error 0xc1900401). Software emulation needs no Windows virtualization features.
**Cost:** slow (first boot took about two minutes), the port forward does not carry ping, and it is not the host-only network from decision 1. For the defence both nodes must be on the real network.
