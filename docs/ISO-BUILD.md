# Building the LNS data ISO

LNS uses a **data ISO**, not a bootable installer. The ISO contains the launcher, main script, usage notes, changelog, and a SHA-256 manifest at its root.

## Build locally (Ubuntu/Debian)

Install the ISO authoring tool:

```bash
sudo apt-get update
sudo apt-get install -y xorriso
```

From the repository root:

```bash
bash scripts/build-iso.sh
```

For the v0.2.4 source, the output is:

- `build/linux-network-setup-0.2.4-amd64.iso`
- `build/linux-network-setup-0.2.4-amd64.iso.sha256`

The version is read from `src/lns.sh`. The output directory can be overridden with `OUT_DIR=/path/to/output`.

## Build with GitHub Actions

- Every push to `main` builds an ISO and publishes it as a workflow artifact.
- A tag matching `v*` builds the same ISO and attaches it, plus its checksum file, to a GitHub Release.
- A manual run is available from the Actions tab using **Build data ISO**.

Workflow artifacts are temporary CI downloads; tagged GitHub Releases are the recommended way to distribute versioned ISO files.

## Attach to an ESXi VM

1. Download the ISO artifact or GitHub Release asset to the machine running the vSphere/ESXi client.
2. Edit the VM settings and add/select a CD/DVD drive.
3. Choose **Datastore ISO file** (or the applicable ISO source) and select the downloaded ISO.
4. Enable **Connected** and **Connect at power on**.
5. Boot the already-installed Ubuntu Server guest. Do not boot from this ISO; it is not bootable.
6. From the Ubuntu local console, identify the optical device:

   ```bash
   lsblk -f
   ```

7. Mount the actual device (commonly `/dev/sr0`) read-only, verify the ISO contents, and run the launcher:

   ```bash
   sudo mkdir -p /mnt/lns
   sudo mount -o ro /dev/sr0 /mnt/lns
   cd /mnt/lns
   sha256sum -c sha256.txt
   sudo bash /mnt/lns/start.sh
   ```

8. Keep the local VM console open and confirm the Netplan try prompt there. Do not confirm over the SSH session that may be interrupted.

If the optical device is not `/dev/sr0`, use the device reported by `lsblk -f`. Unmount when finished with `sudo umount /mnt/lns`.
