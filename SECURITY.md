# Security Policy

## Supported release

The current public release is **v0.2.4**. The validated platform is Ubuntu Server 24.04 LTS on AMD64.

No formal security support window or guaranteed response-time SLA has been established. Security fixes, when issued, will be documented in the repository and associated release notes.

## Reporting a vulnerability

Please do not publish exploitable details in a public issue. Use GitHub's private vulnerability reporting feature for this repository, if available. If unavailable, contact the repository maintainer privately through GitHub.

Include the affected version, environment, impact, and safe reproduction details. Never include credentials, private keys, customer data, or sensitive network configurations.

## Operational caution

LNS runs with elevated privileges and changes network configuration. A mistake or unexpected interaction with the host's network stack can disconnect the system. Test changes in a disposable environment first, retain local-console or out-of-band recovery access, and take an appropriate system snapshot or backup before use.
