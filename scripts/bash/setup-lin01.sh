#!/usr/bin/env bash
# Prepare this Ubuntu as lin01. Run as root from the repository folder; the admin's public SSH key comes on stdin.
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "run as root" >&2; exit 1; }
IFS= read -r key
key="${key%$'\r'}"
[[ "$key" == ssh-* ]] || { echo "no public key on stdin" >&2; exit 1; }
if ! [ -x /usr/sbin/sshd ]; then
  # A fresh Ubuntu may still be updating itself and hold the apt lock: try for up to two minutes.
  for _ in $(seq 12); do apt-get update -qq && break; sleep 10; done
  DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=300 install -y -qq openssh-server sudo >/dev/null
fi
# Primary group is users, not admin: Ubuntu's sudoers file gives the group admin full rights.
id admin >/dev/null 2>&1 || useradd --create-home --shell /bin/bash --gid users admin
grp="$(id -gn admin)"
install -d -m 700 -o admin -g "$grp" /home/admin/.ssh
touch /home/admin/.ssh/authorized_keys
grep -qxF "$key" /home/admin/.ssh/authorized_keys || echo "$key" >> /home/admin/.ssh/authorized_keys
chown "admin:$grp" /home/admin/.ssh/authorized_keys
chmod 600 /home/admin/.ssh/authorized_keys
install -d -o root -g root -m 755 /opt/qonyrau/scripts/bash
install -o root -g root -m 755 scripts/bash/onboard.sh scripts/bash/inventory.sh /opt/qonyrau/scripts/bash/
visudo -c -f scripts/bash/sudoers-qonyrau
install -o root -g root -m 440 scripts/bash/sudoers-qonyrau /etc/sudoers.d/qonyrau
hostname lin01 2>/dev/null || true      # WSL copies the Windows name; the inventory needs its own
grep -q 'lin01' /etc/hosts || echo '127.0.1.1 lin01' >> /etc/hosts
systemctl start ssh 2>/dev/null || service ssh start
echo "lin01 is ready"
