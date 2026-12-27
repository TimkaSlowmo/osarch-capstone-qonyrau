#Requires -Version 5.1
#Requires -RunAsAdministrator
# Start lin01: an Ubuntu 24.04 VM in QEMU on this PC. SSH: ubuntu@127.0.0.1, port 2222. Safe to run again.
# First run: installs QEMU, downloads the Ubuntu image (both checked by hash) and puts your SSH public key on the first-boot disk.
# Software emulation (tcg) on purpose: it needs no Windows virtualization features. See decision 8.
$ErrorActionPreference = 'Stop'
$dir  = "$env:LOCALAPPDATA\Qonyrau\lin01"
$qemu = "$env:ProgramFiles\qemu"
$key  = "$HOME\.ssh\id_ed25519"
New-Item -ItemType Directory -Force $dir, "$HOME\.ssh" | Out-Null

function Get-Checked($Url, $File, $Algorithm, $Hash) {
    if (-not (Test-Path $File)) {
        "downloading $Url"
        curl.exe -fL --retry 5 -o "$File.part" $Url
        if ($LASTEXITCODE -ne 0) { throw "download failed (curl exit $LASTEXITCODE): $Url" }
        Move-Item -Force "$File.part" $File
    }
    if ((Get-FileHash $File -Algorithm $Algorithm).Hash -ne $Hash) { Remove-Item $File; throw "wrong hash, file deleted: $File" }
}

# 1. QEMU
if (-not (Test-Path "$qemu\qemu-system-x86_64.exe")) {
    Get-Checked 'https://qemu.weilnetz.de/w64/2026/qemu-w64-setup-20261218.exe' "$dir\qemu-setup.exe" SHA512 'ce9e978ccf715a9cb987c7097ce7e99eb60567af771672eb215895943e89e3e0fa86dafa21394cd4dcfcb9b3f796515c43daa3dd1bef8983917bcc0466a6d2c8'
    'installing QEMU'
    Start-Process "$dir\qemu-setup.exe" -ArgumentList '/S' -Wait
    if (-not (Test-Path "$qemu\qemu-system-x86_64.exe")) { throw "QEMU was not installed to $qemu" }
}

# 2. SSH key of the admin (no passphrase: the scripts run without questions)
if (-not (Test-Path $key)) {
    cmd /c 'ssh-keygen -q -t ed25519 -N "" -f "%USERPROFILE%\.ssh\id_ed25519"'
    if ($LASTEXITCODE -ne 0) { throw 'ssh-keygen failed' }
}

# 3. System disk and first-boot disk
if (-not (Test-Path "$dir\lin01.qcow2")) {
    Get-Checked 'https://cloud-images.ubuntu.com/minimal/releases/noble/release-20261211/ubuntu-24.04-minimal-cloudimg-amd64.img' "$dir\ubuntu.img" SHA256 '998917f30f02a11770923b651ee0b8526b54096b375981b4b3d1fbf232e59b60'
    # seed.iso holds user-data with an 80-character placeholder; an ed25519 public key has the same length.
    $latin1 = [Text.Encoding]::GetEncoding(28591)
    $iso    = $latin1.GetString([IO.File]::ReadAllBytes("$PSScriptRoot\..\lin01\seed.iso"))
    $mark   = 'ssh-ed25519 ' + ('X' * 68)
    $pub    = ((Get-Content "$key.pub" -TotalCount 1) -split ' ')[0..1] -join ' '
    if ($pub.Length -ne $mark.Length -or -not $iso.Contains($mark)) { throw 'cannot put the public key into seed.iso' }
    [IO.File]::WriteAllBytes("$dir\seed.iso", $latin1.GetBytes($iso.Replace($mark, $pub)))
    Copy-Item "$dir\ubuntu.img" "$dir\new.qcow2"
    & "$qemu\qemu-img.exe" resize -q "$dir\new.qcow2" 10G
    if ($LASTEXITCODE -ne 0) { throw 'qemu-img resize failed' }
    Move-Item "$dir\new.qcow2" "$dir\lin01.qcow2"
    # a new VM has a new host key: forget the old one
    if (Test-Path "$HOME\.ssh\known_hosts") { cmd /c 'ssh-keygen -R [127.0.0.1]:2222 >nul 2>nul' }
}

# 4. Start, unless it is already running
$running = Get-CimInstance Win32_Process -Filter "Name='qemu-system-x86_64.exe'" | Where-Object CommandLine -like '*-name lin01 *'
if (-not $running) {
    'starting lin01'
    $vm = '-name lin01 -machine q35 -accel tcg,thread=multi -cpu max -smp 4 -m 2048 ' +
          '-drive file=lin01.qcow2,if=virtio,format=qcow2 -drive file=seed.iso,if=virtio,format=raw,readonly=on ' +
          '-netdev user,id=n0,hostfwd=tcp:127.0.0.1:2222-:22 -device virtio-net-pci,netdev=n0 ' +
          '-display none -serial file:console.txt'
    Start-Process "$qemu\qemu-system-x86_64.exe" -ArgumentList $vm -WorkingDirectory $dir -WindowStyle Hidden -RedirectStandardError "$dir\qemu-error.txt"
}

# 5. Wait until SSH answers (the first boot takes a few minutes)
$start = Get-Date
do {
    cmd /c 'ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new -p 2222 ubuntu@127.0.0.1 true >nul 2>nul <nul'
    if ($LASTEXITCODE -eq 0) { "lin01 answers on 127.0.0.1:2222 after $([int]((Get-Date) - $start).TotalSeconds) s"; return }
    Start-Sleep -Seconds 5
} while (((Get-Date) - $start).TotalMinutes -lt 12)
throw "lin01 did not answer in 12 minutes, see $dir\console.txt and qemu-error.txt"
