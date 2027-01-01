# Changelog

## 0.2.4
- First public tested release for Ubuntu Server 24.04 LTS on AMD64.
- Run `netplan try --timeout 120` inside a util-linux `script` pseudo-terminal.
- Preserve the live countdown and confirmation prompt on the local ESXi/VM console.
- Require explicit acceptance detection and preserve the child exit status.
- Treat timeout, revert, cancellation, or missing confirmation as failure.
- On an unconfirmed change, restore the pre-change Netplan and Cloud-init snapshot and reapply it.
- Add checksummed backups, restore safety copies, and a reproducible ESXi data-ISO build workflow.
- Verified manually on an Ubuntu Server 24.04 LTS AMD64 VM under ESXi: static IPv4 setup, local-console confirmation, SSH connectivity, gateway reachability, and persistence after reboot.
- Verified rollback after an unconfirmed network change; the previous static configuration was restored.

## 0.2.3-dev
- Require explicit `Configuration accepted.` output as well as a zero exit status from `netplan try`.
- Treat timeout, revert, cancellation, or missing confirmation as failure.
- On an unconfirmed new configuration, restore the pre-change Netplan and Cloud-init snapshot non-interactively, then run `netplan generate` and `netplan apply`.
- Use the same explicit-confirmation check for interactive restore.
- Report recovery failure as critical instead of claiming success.

## 0.2.2-dev
- Add SHA256 manifests and complete Netplan/Cloud-init snapshots.
- Add pre-restore safety copies and Netplan validation.
