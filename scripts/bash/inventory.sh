#!/usr/bin/env bash
# Print one inventory row for this Linux machine (same columns as Get-Inventory.ps1).
# Usage: inventory.sh            -> header + row to stdout
#        inventory.sh FILE.csv   -> add or replace this machine's row in FILE.csv
set -euo pipefail
header='host,role,cpu,ram_gb,disk_gb,os,os_build,image_version,apps_hash,collected'
host="$(hostname)"
cpu="$(LC_ALL=C lscpu | awk -F': +' '/^Model name/ {print $2; exit}')"
ram="$(awk '/^MemTotal/ {printf "%.1f", $2/1048576}' /proc/meminfo)"
disk="$(df -BG --output=size / | tail -n 1 | tr -dc '0-9')"
# shellcheck source=/dev/null
os="$(. /etc/os-release && printf '%s' "$PRETTY_NAME")"
build="$(uname -r)"
image="$(cat /etc/qonyrau-image 2>/dev/null || echo none)"
# Fingerprint of installed packages: identical machines give an identical hash.
apps="$(dpkg-query -W -f='${Package} ${Version}\n' 2>/dev/null | sort | sha256sum | cut -c1-16)"
row="$(printf '"%s","server","%s",%s,%s,"%s","%s","%s",%s,%s' \
  "$host" "${cpu:-unknown}" "$ram" "$disk" "$os" "$build" "$image" "$apps" "$(date +%F)")"
if [ $# -eq 0 ]; then
  echo "$header"; echo "$row"; exit 0
fi
out="$1"; tmp="$(mktemp)"
{
  echo "$header"
  if [ -f "$out" ]; then tail -n +2 "$out" | grep -v "^\"$host\"," || true; fi
  echo "$row"
} > "$tmp"
mv "$tmp" "$out"; chmod 644 "$out"; cat "$out"
