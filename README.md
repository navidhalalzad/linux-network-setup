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

## Download and run the program

There are **two different ZIP downloads on GitHub**. They are not interchangeable:

- **Code → Download ZIP** downloads the *source code*. It is **not an ISO** and cannot be attached to a VM as a CD/DVD image.
- **Build data ISO → workflow artifact** is a ZIP archive that contains the ready-made `.iso` file and its `.sha256` checksum. Download and extract this ZIP first; then attach the extracted ISO to the VM.

### Option A — Download the ready-made ISO (recommended)

1. Open the repository's [Actions page](https://github.com/navidhalalzad/linux-network-setup/actions).
2. Open the latest successful **Build data ISO** workflow run.
3. In the **Artifacts** section at the bottom, download `linux-network-setup-data-iso`.
4. Extract the downloaded ZIP on your computer. Inside it you will find:
   - `linux-network-setup-0.2.4-dev-amd64.iso`
   - `linux-network-setup-0.2.4-dev-amd64.iso.sha256`
5. Upload the extracted `.iso` file (not the ZIP) to an ESXi datastore using the Datastore Browser.

> A GitHub Actions artifact is itself delivered as a ZIP. Extract it before selecting the ISO in ESXi. Do not select the artifact ZIP or the **Code → Download ZIP** source archive as a virtual CD/DVD image.

### Option B — You downloaded Code → Download ZIP

1. Download the source ZIP from the green **Code** button and extract it.
2. Transfer the extracted project folder to an Ubuntu/Debian machine that has `xorriso` installed. If needed, install it while internet access is available:
   ```bash
   sudo apt-get update
   sudo apt-get install -y xorriso
   ```
3. Open a terminal in the extracted project folder and build the data ISO:
   ```bash
   bash scripts/build-iso.sh
   ```
4. The ISO and checksum are created in the project's `build/` directory. Upload the `.iso` file to the ESXi datastore.

You can also run the source directly on the installed Ubuntu system without creating an ISO; see [Run from the source checkout](#run-from-the-source-checkout).

## Attach the ISO to an ESXi virtual machine

The LNS image is a **data ISO, not a bootable operating-system installer**. It contains the LNS scripts and documentation. It does not install or boot Ubuntu.

1. In the ESXi/vSphere client, open the target VM's **Edit Settings**.
2. Add or select a **CD/DVD Drive**.
3. Select **Datastore ISO file** and choose the extracted `.iso` uploaded in the previous section.
4. Enable **Connected** and **Connect at power on**, then save the VM settings.
5. Start or reboot the VM into its already-installed Ubuntu Server. Do **not** boot from the LNS ISO.

## Run LNS from the attached ISO

Open the VM's **local console** (not an SSH session) and identify the CD/DVD device:

```bash
lsblk -f
```

It is commonly `/dev/sr0`, but the name can differ. Use the device shown as `iso9660` with the LNS volume label, then run:

```bash
sudo mkdir -p /mnt/lns
sudo mount -o ro /dev/sr0 /mnt/lns
cd /mnt/lns
sha256sum -c sha256.txt
sudo bash /mnt/lns/start.sh
```

The checksum command must report `OK` for every listed file before you run the program. If your optical device is not `/dev/sr0`, replace that path with the correct device from `lsblk -f`.

Keep the local VM console open while configuring the network. The 120-second Netplan confirmation must be accepted at that console; do not rely on SSH to confirm a change that may disconnect SSH.

For restoring the latest LNS backup from the ISO, run:

```bash
sudo bash /mnt/lns/lns.sh --restore
```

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
