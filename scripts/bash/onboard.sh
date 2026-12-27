#!/usr/bin/env bash
# Create (or repair) one employee on lin01. Safe to run twice.
# Usage: sudo onboard.sh LOGIN ROLE [--password-stdin]
#   ROLE: operator | supervisor | trainer | manager
#   --password-stdin: read the temporary password from stdin (used by Add-Employee.ps1,
#   so the same password works on both nodes and never appears in a command line).
set -euo pipefail
login="${1:?usage: sudo onboard.sh LOGIN ROLE [--password-stdin]}"
role="${2:?role: operator|supervisor|trainer|manager}"
mode="${3:-}"
[[ "$login" =~ ^[a-z][a-z0-9._-]{1,19}$ ]] || { echo "bad login: $login" >&2; exit 1; }
case "$role" in
  operator) group=operators ;;
  supervisor) group=supervisors ;;
  trainer) group=trainers ;;
  manager) group=managers ;;
  *) echo "unknown role: $role" >&2; exit 1 ;;
esac
[ "$(id -u)" -eq 0 ] || { echo "run with sudo" >&2; exit 1; }

getent group "$group" >/dev/null || groupadd "$group"
if id "$login" >/dev/null 2>&1; then
  echo "user $login exists, password not changed"
else
  if [ "$mode" = "--password-stdin" ]; then
    IFS= read -r pass
    pass="${pass%$'\r'}"      # PowerShell ends the line with CR LF: drop the CR
  else
    pass="$(openssl rand -base64 12)"
    echo "temporary password (shown once): $pass"
  fi
  useradd --create-home --shell /bin/bash "$login"
  printf '%s:%s\n' "$login" "$pass" | chpasswd
  chage -d 0 "$login"          # must change at first login
  echo "user $login created"
fi
usermod -aG "$group" "$login"
# Personal folder on the share: survives a re-image of the operator PC.
install -d -m 755 /srv/share
install -d -o "$login" -g "$group" -m 750 "/srv/share/$login"
# Roster: one line per employee, used to re-create accounts after a re-image.
roster=/srv/share/roster.csv
[ -f "$roster" ] || echo "login,role" > "$roster"
grep -q "^$login," "$roster" || echo "$login,$role" >> "$roster"
id "$login"
