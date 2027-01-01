# Testing Guide

LNS v0.2.4 has undergone both automated repository checks and manual network integration testing. These are separate layers: the automated checks are intentionally non-disruptive, while network-changing tests are performed in a disposable virtual machine with local-console access.

## Automated repository checks

Run:

```bash
bash -n src/lns.sh
bash -n src/start.sh
bash -n tests/run.sh
bash tests/run.sh
```

The current CI workflow runs the Bash syntax checks and `tests/run.sh`. The test script verifies the reported version, required help options, and safe CLI behavior. These automated checks do not modify the host network.

The ISO workflow additionally installs `xorriso`, repeats the safe checks, builds the data ISO, and uploads the ISO and checksum as a workflow artifact. A tagged build attaches those files to the GitHub Release.

## Manual integration testing completed for v0.2.4

The maintainer manually tested LNS on an **Ubuntu Server 24.04 LTS / AMD64 virtual machine hosted on VMware ESXi**, using the VM's local console.

The completed verification included:

- Applying a static IPv4 configuration through Netplan.
- Confirming the 120-second `netplan try` prompt at the local VM console.
- Verifying the configured network and gateway reachability.
- Verifying SSH connectivity after the network change.
- Rebooting the VM and confirming that the network configuration persisted.
- Testing an unconfirmed network change and verifying that the previous network configuration was restored.
- Verifying the restore/recovery path from the local console.

This manual integration testing is the basis for describing v0.2.4 as the first public tested release. It is not a claim that every supported-looking option, Linux distribution, NIC type, VLAN topology, or renderer has been exhaustively tested.

## Repeatable manual test procedure

For additional validation, use a disposable Ubuntu Server 24.04 AMD64 VM in ESXi:

1. Take an ESXi snapshot.
2. Ensure you have access to the VM's local console.
3. Attach the LNS data ISO or clone the repository.
4. Record the initial network configuration and confirm an independent recovery path.
5. Run LNS and configure a test static address.
6. Confirm the 120-second Netplan prompt from the local console.
7. Verify the address, route, gateway reachability, DNS behavior, and SSH service.
8. Reboot and verify persistence.
9. Exercise the restore workflow from the local console.
10. Verify that the previous network configuration returns, then reboot and verify again.

Do not perform integration tests over SSH alone. Never use a production network or host as the test target.

## Evidence to record

Record VM OS/version, kernel, virtual NIC type, Netplan renderer, address/prefix, gateway test, console confirmation result, SSH result, post-reboot status, and restore/rollback result. Redact public IPs, credentials, customer details, and sensitive network plans before publishing logs.
