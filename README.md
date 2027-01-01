# Linux Network Setup (LNS)

**Offline-first network configuration for fresh and isolated Linux installations.**

LNS is a small Bash utility designed to help configure a Linux server's network when DHCP or normal network access is unavailable during initial setup. The current engineering preview targets **Ubuntu Server 24.04 LTS on AMD64** and uses Netplan.

> **Status: engineering preview — 0.2.4-dev.** This is not a stable release. Validate on a disposable VM before using it on a physical or production system.

## Current capabilities

- Interactive selection of a detected network interface.
- Static IPv4 address and CIDR prefix input, with prefix guidance.
- Optional default gateway, DNS servers, and VLAN ID.
- Netplan renderer selection (networkd or NetworkManager).
- Preview of the generated Netplan configuration.
- Backup of existing Netplan configuration and Cloud-init network override state.
- Explicit takeover prompt when existing Netplan YAML is detected.
- Apply with `netplan try` and a 120-second confirmation window intended for the local VM console.
- Restore from the latest LNS backup, with a pre-restore safety copy.
- Optional enabling of an already-installed OpenSSH server.

## Requirements

- Ubuntu Server 24.04 LTS (AMD64) — current tested target.
- Bash, `iproute2`, `netplan.io`, `systemd`, and `util-linux` (`script` is used for the interactive confirmation PTY).
- Root privileges (run with `sudo`).
- A local console for confirming network changes. SSH alone is not sufficient for safely confirming a potentially disruptive change.

LNS is offline-first and does not install packages. Install required tools before disconnecting the machine from the network.

## Run from the source checkout

```bash
git clone https://github.com/navidhalalzad/linux-network-setup.git
cd linux-network-setup
sudo bash src/start.sh
```

## Run from the ESXi data ISO

The project ISO is a **data ISO, not a bootable operating-system image**. Build it locally with `bash scripts/build-iso.sh`, or download the `linux-network-setup-data-iso` artifact from the latest successful **Build data ISO** workflow run in GitHub Actions. Tagged versions publish the ISO and its checksum as GitHub Release assets. See [docs/ISO-BUILD.md](docs/ISO-BUILD.md) for the full build and ESXi attachment procedure.

Attach the ISO to the VM's virtual CD/DVD drive, enable **Connected** and **Connect at power on**, then boot the already-installed Ubuntu system. From the local VM console:

```bash
lsblk -f                         # identify the optical device (often /dev/sr0)
sudo mkdir -p /mnt/lns
sudo mount -o ro /dev/sr0 /mnt/lns
cd /mnt/lns
sha256sum -c sha256.txt
sudo bash /mnt/lns/start.sh
```

The device name may differ; always verify it with `lsblk -f`. Do not boot from this ISO; it is not bootable.

## Restore

From the local VM console:

```bash
sudo bash src/lns.sh --restore
```

When running from the ISO, use the mounted path:

```bash
sudo bash /mnt/lns/lns.sh --restore
```

Restore uses the latest LNS backup and asks for the explicit word `RESTORE`. Keep access to the local console throughout the operation.

## Non-interactive preview

```bash
sudo bash src/lns.sh --interface ens160 --ip 192.168.2.52/24 \
  --gateway 192.168.2.1 --dns 1.1.1.1,8.8.8.8 --dry-run
```

Review `--help` for all available options. Use `--takeover-existing` only after reviewing existing Netplan files; it backs up and disables existing YAML files in the managed Netplan directory.

## Safety notes

- Take an ESXi snapshot or equivalent backup before testing.
- Never confirm a network change over the SSH session that may be interrupted by that change. Confirm at the local console.
- Check that the selected IP address is unused and that the prefix, gateway, VLAN, and DNS values match the target network.
- LNS modifies system network configuration and may disconnect active sessions.
- Backups are stored under `/var/backups/lns` by default.
- Do not use this preview on production systems without independent recovery access.

## Development

See [CONTRIBUTING.md](CONTRIBUTING.md), [docs/TESTING.md](docs/TESTING.md), and [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## License

MIT. See [LICENSE](LICENSE).
