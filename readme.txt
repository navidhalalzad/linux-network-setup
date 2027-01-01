LNS 0.2.4-dev - Ubuntu Server 24.04 LTS / AMD64
Offline data ISO for ESXi. Not bootable.

Attach this ISO to the VM virtual CD/DVD drive and boot the installed Ubuntu system.

Run: sudo mkdir -p /mnt/lns
     sudo mount -o ro /dev/sr0 /mnt/lns
     sudo bash /mnt/lns/start.sh

The 120-second Netplan confirmation window is interactive. Confirm only from the local VM console.
For restore, use: sudo bash /mnt/lns/lns.sh --restore

Engineering preview only. Test on a disposable VM and retain an ESXi snapshot.
