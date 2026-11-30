# Security policy

## Reporting a vulnerability

Report vulnerabilities in this module privately, through [GitHub's private vulnerability reporting](https://github.com/libre-devops/puppet-packages-microsoft-com/security/advisories/new). Do not open a public issue.

Vulnerabilities in Microsoft's packages or repository go to the [Microsoft Security Response Center](https://msrc.microsoft.com/report).

## What the module does that matters for security

- **Signing keys.** The module ships Microsoft's public keys for packages.microsoft.com, so nothing is downloaded on trust, and `just check-keys` checks their fingerprints in CI. On RPM systems each key is imported only when rpm does not already hold it.
- **Signature checks.** Every repository definition checks package and metadata signatures, and apt sources are bound to Microsoft's keyring with `signed-by`, so a key added for another repository cannot vouch for this one.
- **Releases.** Tags are signed, and the Forge archive is built and published by CI from the tagged commit.
