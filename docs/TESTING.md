# Testing Guide

## Automated checks

Run:

```bash
bash tests/run.sh
```

The test script checks Bash syntax, CLI help/version output, and interface-list mode when the host has the required tools. These checks do not apply network configuration.

## Manual integration test

Use a disposable Ubuntu Server 24.04 AMD64 VM in ESXi.

1. Take an ESXi snapshot.
2. Ensure you have access to the VM's local console.
3. Attach the LNS data ISO or clone the repository.
4. Run LNS and configure a test static address.
5. Confirm the 120-second Netplan prompt from the local console.
6. Verify the address, route, DNS, and SSH service.
7. Reboot and verify persistence.
8. Run the restore workflow from the local console.
9. Verify that the previous network configuration returns.
10. Reboot and verify again.

Do not perform integration tests over SSH alone. Never use a production network or host as the test target.

## Evidence to record

Record VM OS/version, kernel, virtual NIC type, Netplan renderer, console confirmation result, post-reboot status, and restore result. Redact sensitive network details before publishing logs.
