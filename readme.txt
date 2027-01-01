Linux Network Setup (LNS) v0.2.4
Ubuntu Server 24.04 LTS / AMD64
Offline data ISO for ESXi. This is not a bootable installer.

Attach this ISO to the virtual CD/DVD drive and boot the already-installed Ubuntu Server system.

Run from the local VM console:
  sudo mkdir -p /mnt/lns
  sudo mount -o ro /dev/sr0 /mnt/lns
  sha256sum -c /mnt/lns/sha256.txt
  sudo bash /mnt/lns/start.sh

The 120-second Netplan confirmation window is interactive.
Confirm only from the local VM console, not over SSH.

For restore:
  sudo bash /mnt/lns/lns.sh --restore

Release v0.2.4 has been manually tested on Ubuntu Server 24.04 LTS / AMD64 under ESXi. Test in a disposable VM and retain an ESXi snapshot before use.
