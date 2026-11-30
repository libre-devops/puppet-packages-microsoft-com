# Changelog

Notable changes to this module. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/).

## Unreleased

## 1.0.0 - 2026-11-30

### Added

- Microsoft's signing keys for packages.microsoft.com, bundled and checked by fingerprint, and a virtual repository for each release channel (`prod`, `insiders-slow`, `insiders-fast`), which modules realise as they need them, so several can share one channel on a node.
- The same files as Microsoft's `packages-microsoft-prod` package, for dnf, yum, zypper and apt, with package and metadata signature checks on, and the repository path worked out from the node's facts as Microsoft's scripts do.
- `url` and `path`, for a mirror with the same layout.
- On apt, an update whenever a source changes or has no package lists yet.
- Unit tests on every supported system with OpenVox 8 and 9 and Puppet 8, and acceptance tests in containers with OpenVox 8 and 9 agents on AlmaLinux 9, Rocky 10, Debian 13, Ubuntu 24.04 and SLES 15.
