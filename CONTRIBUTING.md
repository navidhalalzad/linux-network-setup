# Contributing

Thank you for considering contributing to Linux Network Setup (LNS).

## Before opening a change

1. Read the README and safety notes.
2. Keep changes small and focused.
3. Do not silently change network behavior or backup/restore semantics.
4. Add or update tests for every behavior change.
5. Update CHANGELOG.md for user-visible changes.

## Development checks

```bash
bash -n src/lns.sh
bash -n src/start.sh
bash tests/run.sh
```

Network-changing tests must run only in disposable virtual machines with local-console access. Do not run them against a production host or a host whose only access path is SSH.

## Pull requests

Include the problem, environment, exact test commands and results, and any impact on network connectivity, rollback, backups, or Cloud-init. Do not publish credentials, private keys, customer data, or sensitive network plans.
