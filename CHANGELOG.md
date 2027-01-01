# Changelog

## 0.2.4-dev
- Run `netplan try --timeout 120` inside a util-linux `script` pseudo-terminal.
- Preserve the live countdown and confirmation prompt on the local ESXi/VM console.
- Keep a transcript for explicit acceptance detection and preserve the child exit status.
- Fail early with a clear message if the PTY helper is unavailable.
- Apply and restore paths share the same PTY-backed confirmation routine.

## 0.2.3-dev
- Require explicit `Configuration accepted.` output as well as a zero exit status from `netplan try`.
- Treat timeout, revert, cancellation, or missing confirmation as failure.
- On an unconfirmed new configuration, restore the pre-change Netplan and Cloud-init snapshot non-interactively, then run `netplan generate` and `netplan apply`.
- Use the same explicit-confirmation check for interactive restore.
- Report recovery failure as critical instead of claiming success.

## 0.2.2-dev
- Add SHA256 manifests and complete Netplan/Cloud-init snapshots.
- Add pre-restore safety copies and Netplan validation.
