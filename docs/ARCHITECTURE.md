# Architecture Overview

## Purpose

LNS provides an offline-first, local-console workflow for configuring a static network on a fresh or isolated Linux installation.

## Current implementation

- `src/start.sh` resolves its own directory and launches `lns.sh`.
- `src/lns.sh` validates inputs, discovers interfaces, renders Netplan YAML, snapshots current configuration, applies changes, and provides a restore workflow.
- Netplan is the configuration backend.
- Cloud-init network generation is disabled through a dedicated configuration drop-in managed by LNS.
- Backups are stored under `/var/backups/lns` by default and include SHA-256 manifests.
- Network application and restore use `netplan try` with a 120-second confirmation window.

## Safety model

1. Show the proposed configuration before applying it.
2. Require explicit takeover consent if existing Netplan YAML is detected.
3. Snapshot current Netplan and Cloud-init state before changes.
4. Validate generated configuration with `netplan generate`.
5. Apply through `netplan try`, requiring confirmation at the local console.
6. Retain backups and create a safety copy before restore.

The local console requirement is important: SSH can be disconnected by the network change being tested.

## Validated target and limitations

The first public tested release is **v0.2.4**. Manual integration testing was completed on Ubuntu Server 24.04 LTS / AMD64 in an ESXi-hosted virtual machine. See [TESTING.md](TESTING.md) for the recorded test scope.

This validation does not imply support for every Linux distribution, release, boot environment, NIC driver, VLAN topology, or network manager. Ubuntu Server 24.04 LTS / AMD64 is the only currently validated target. Additional platform and topology coverage requires separate testing before being claimed as supported.
