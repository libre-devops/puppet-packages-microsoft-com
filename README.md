<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Puppet module: packages.microsoft.com

Microsoft's signed packages.microsoft.com repository and its signing keys, for OpenVox and Puppet, shared by the modules that install Microsoft's Linux agents: [`libredevops-azure_arc`](https://github.com/libre-devops/puppet-azure-arc) and [`libredevops-mde_linux`](https://github.com/libre-devops/puppet-mde-linux). It writes the same files as Microsoft's own `packages-microsoft-prod` package, so one node with several of Microsoft's agents, or one set up by hand, has one definition of the repository, not several that conflict.

[![CI](https://github.com/libre-devops/puppet-packages-microsoft-com/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/puppet-packages-microsoft-com/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/puppet-packages-microsoft-com?sort=semver&label=release)](https://github.com/libre-devops/puppet-packages-microsoft-com/releases/latest)
[![Forge](https://img.shields.io/puppetforge/v/libredevops/packages_microsoft_com?label=forge)](https://forge.puppet.com/modules/libredevops/packages_microsoft_com)
[![Licence](https://img.shields.io/github/license/libre-devops/puppet-packages-microsoft-com)](./LICENSE)

---

## What it does

| Part | What it manages |
|---|---|
| `packages_microsoft_com` | Microsoft's signing keys, checked by fingerprint, and a virtual repository for each release channel: `prod`, `insiders-slow` and `insiders-fast`. On Debian and Ubuntu, an `apt-get update` whenever a source changes, or has no package lists yet. |
| `packages_microsoft_com::repository` | One channel's repository definition. Realise it rather than declare it, so several modules can ask for the same channel. |

Declaring a channel virtually and realising it is what lets two modules share it: `realize` can run any number of times for the same resource, where a second declaration fails the catalogue with a duplicate declaration error.

## Requirements

| What | Detail |
|---|---|
| Agent | OpenVox 8 or 9, or Puppet 8. No other modules. |
| Nodes | A [supported system](#supported-systems). |
| Network | HTTPS to `packages.microsoft.com`, or a mirror with the same layout. |

## Supported systems

| Family | Systems | Repository path |
|---|---|---|
| RHEL | RHEL 8, 9 and 10, and Rocky, AlmaLinux and Oracle Linux 8, 9 and 10, which use RHEL's repositories | `rhel/<major>` |
| Amazon | Amazon Linux 2023 | `amazonlinux/2023` |
| Fedora | Fedora 43 and later; earlier releases use RHEL 8's, as Microsoft's scripts do | `fedora/<major>` |
| Debian | Debian 11, 12 and 13 | `debian/<major>` |
| Ubuntu | Ubuntu 22.04, 24.04 and 26.04 | `ubuntu/<version>` |
| SUSE | SLES 15 | `sles/15` |

Which agent Microsoft publishes for which system is up to Microsoft: see each agent's module.

## Installation

From the Forge:

```bash
puppet module install libredevops-packages_microsoft_com
```

Or in a `Puppetfile` for r10k or g10k:

```ruby
mod 'libredevops-packages_microsoft_com', '1.0.0'
```

The agents' modules depend on this one, so installing them from the Forge installs it too.

## Usage

```puppet
include packages_microsoft_com
realize(Packages_microsoft_com::Repository['prod'])
```

Another module, or another class, can realise the same channel on the same node. A package from the repository should come after the class, so the keys, the definition and, on apt, the package lists are in place first:

```puppet
package { 'azcmagent':
  ensure  => installed,
  require => Class['packages_microsoft_com'],
}
```

### A mirror

Set the class's parameters in Hiera, where every module using the repository picks them up:

```yaml
packages_microsoft_com::url: https://mirror.example.com/microsoft
# Only to use another system's repository; unset works it out from the node's facts.
packages_microsoft_com::path: rhel/9
```

### Removing a channel

Override the channel with a collector. Only do this when nothing else on the node uses it, since the override wins over every module that realises it:

```puppet
include packages_microsoft_com
Packages_microsoft_com::Repository <| title == 'prod' |> { ensure => absent }
```

The keys stay, as other channels and other tools may need them.

## Files and signing keys

| Package manager | Files written |
|---|---|
| dnf or yum | `/etc/pki/rpm-gpg/microsoft.asc`, `/etc/pki/rpm-gpg/microsoft-2025.asc`, and `/etc/yum.repos.d/microsoft-<channel>.repo` (repository ID `packages-microsoft-com-<channel>`) |
| zypper | The same keys, and `/etc/zypp/repos.d/microsoft-<channel>.repo` |
| apt | `/usr/share/keyrings/microsoft-prod.gpg` and `/etc/apt/sources.list.d/microsoft-<channel>.list` |

Every repository definition checks package and metadata signatures (`gpgcheck`, `repo_gpgcheck`, or `signed-by` on apt). Microsoft signs older repositories with its original key and newer ones (RHEL 10, Debian 13, Ubuntu 26.04 and SLES 16) with its 2025 key. The module installs both:

| Key | Fingerprint |
|---|---|
| `microsoft.asc` | `BC52 8686 B50D 79E3 39D3 721C EB3E 94AD BE12 29CF` |
| `microsoft-2025.asc` | `AA86 F75E 427A 19DD 3334 6403 EE4D 7792 F748 182B` |

The keys ship with the module, so nothing is downloaded on trust, and on RPM systems each is imported only when rpm does not already hold it. `just check-keys` checks the bundled files have these fingerprints in CI. The fingerprints are published on [Microsoft Learn: Linux package repository](https://learn.microsoft.com/en-us/linux/packages).

## Reference

Every parameter is in [`REFERENCE.md`](./REFERENCE.md), written from the manifests by `just reference`.

## OpenVox and Puppet

The module is written for [OpenVox](https://voxpupuli.org/openvox/), Vox Pupuli's community fork of Puppet, and works the same on Puppet 8, since the two share the language. CI runs the unit tests on OpenVox 8, OpenVox 9 and Perforce's last public `puppet` gem (8.10), and the acceptance tests with OpenVox agents. Perforce's Puppet Core needs a licence to download, so its packages are not in the acceptance tests.

## Developing

You need Ruby 3.2 or later with its development headers and bundler, [just](https://github.com/casey/just), [uv](https://docs.astral.sh/uv/) for zizmor, and podman or Docker for the acceptance tests. CI runs the same recipes.

| Recipe | What it does |
|---|---|
| `just deps` | Installs the test and release gems into `vendor/bundle`. `PUPPET_GEM_VERSION='~> 8.10'` installs Perforce's puppet gem instead of OpenVox. |
| `just lint` | Syntax, puppet-lint with Vox Pupuli's plugins, the metadata, RuboCop, a check that `REFERENCE.md` is current, and zizmor on the workflows. |
| `just unit` | The rspec-puppet unit tests, on every system `metadata.json` supports. |
| `just acceptance <system> [collection]` | The acceptance tests in a container with a real OpenVox agent: the repository applied twice (the second run must change nothing), its signatures checked by the package manager, then the channel removed. `just acceptance debian13 openvox9`. |
| `just reference` | Writes `REFERENCE.md`. |
| `just check-keys` | Checks the bundled keys match the fingerprints the module trusts. |
| `just build` | Builds the Forge archive into `pkg/`. |
| `just secrets` | Scans the git history with gitleaks. |

Locally, the acceptance tests use podman's Docker-compatible socket when Docker is not running.

## Releasing

1. Move the Unreleased entries in [`CHANGELOG.md`](./CHANGELOG.md) under the new version, and set the version in `metadata.json`.
2. Run `just release 1.2.3`. It checks both, tags the commit, signed, and pushes the tag.
3. The Release workflow builds the archive, creates the GitHub release with it, and publishes it to the Forge with the `PUPPET_FORGE_API_KEY` secret. If publishing fails, fix the cause and run the Release workflow by hand with the tag.

## Licence

[MIT](./LICENSE).
