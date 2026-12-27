# Architecture — Qonyrau Call Centre
```
                 host-only 192.168.56.0/24
 +---------------------------+              +----------------------------+
 | lin01 (Ubuntu Server)     |  SSH 22      | win01 (Windows 11)         |
 | .10                       |<-------------| .20  operator PC, built    |
 | /srv/share/<login>  Samba |  SMB 445     |      from the golden image |
 | /srv/images   golden OVA  |------------->| C:\ProgramData\Qonyrau\    |
 | /srv/share/roster.csv     |              |    image-version.txt       |
 | /srv/reports  inventory   |              +----------------------------+
 +---------------------------+              (win02 .21 = second clone of
        | NAT adapter (apt only)              the same image, for the proof)
```
| Node | Role | Address |
|---|---|---|
| lin01 | file share for operator data, golden image store, roster, reports | 192.168.56.10/24 static |
| win01 | operator PC (golden image) and admin console for the scripts | 192.168.56.20/24 static |
| win02 (optional) | second clone of the same image: proves "identical" and "five minutes" | 192.168.56.21/24 static |

Test setup used on 27.12.2026: win01 is a physical Windows 11 laptop, lin01 is a QEMU VM on it, reached through 127.0.0.1:2222 instead of the host-only network. The network above is still to be built.

How a broken PC comes back: import the golden image (VM export on lin01) → set name/IP → `Add-Employee.ps1 -FromRoster` → operator logs in, their files are on the share. Target: under five minutes, timed in the demo.
