# Linux Network Setup (LNS)

**Offline-first network configuration for fresh and isolated Linux installations.**

LNS is a small Bash utility designed to configure a Linux server's network when DHCP or normal network access is unavailable during initial setup. The first public tested release is **v0.2.4**, targeting **Ubuntu Server 24.04 LTS on AMD64** and using Netplan.

> **Release status: v0.2.4 — first public tested release.** The current validated target is Ubuntu Server 24.04 LTS on AMD64. Review the safety notes and validate in a disposable VM before using it on a physical or production system.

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

1. Open the [Releases page](https://github.com/navidhalalzad/linux-network-setup/releases).
2. Open release **v0.2.4**.
3. Under **Assets**, download both files:
   - `linux-network-setup-0.2.4-amd64.iso`
   - `linux-network-setup-0.2.4-amd64.iso.sha256`
4. Verify the ISO checksum before using it:
   - On Linux:
     ```bash
     sha256sum -c linux-network-setup-0.2.4-amd64.iso.sha256
     ```
   - On Windows (PowerShell):
     ```powershell
     Get-FileHash .\linux-network-setup-0.2.4-amd64.iso -Algorithm SHA256
     ```
     Compare the displayed hash with the value in the downloaded `.sha256` file.
5. Upload the verified `.iso` file (not the checksum file) to an ESXi datastore using the Datastore Browser.

> Download the ISO directly from **Releases → Assets**. Do not use **Code → Download ZIP** as a virtual CD/DVD image; that ZIP contains source code, not the ready-made ISO.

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
- Although v0.2.4 has been manually tested in an ESXi-hosted Ubuntu Server VM, validate it in your own disposable environment and retain independent recovery access before production use.

## Development

See [CONTRIBUTING.md](CONTRIBUTING.md), [docs/TESTING.md](docs/TESTING.md), and [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## License

MIT. See [LICENSE](LICENSE).
