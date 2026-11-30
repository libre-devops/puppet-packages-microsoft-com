# @summary Microsoft's packages.microsoft.com repository and signing keys.
#
# Installs Microsoft's signing keys and declares a virtual repository for each release channel,
# which the modules that install Microsoft's agents realise as they need them. Two modules on one
# node can then use the same repository without declaring it twice:
# `libredevops-azure_arc` realises `prod`, and `libredevops-mde_linux` realises the channel it
# installs Defender for Endpoint from.
#
# The files written are the same as those of Microsoft's `packages-microsoft-prod` package, with
# the same names and repository IDs, so a node set up by hand ends up with one definition, not two.
#
# @example Microsoft's production repository
#   include packages_microsoft_com
#   realize(Packages_microsoft_com::Repository['prod'])
#
# @example A mirror with the same layout as packages.microsoft.com, set in Hiera
#   packages_microsoft_com::url: 'https://mirror.example.com/microsoft'
#
# @param url
#   Base URL of the repository. Point it at a mirror with the same layout if you have one.
# @param path
#   Path under the base URL, such as `rhel/9`. Unset works it out from the node's facts, the same
#   way Microsoft's install scripts do: RHEL rebuilds such as Rocky, Alma and Oracle Linux use the
#   RHEL repositories.
class packages_microsoft_com (
  Pattern[/\Ahttps?:\/\/\S+\z/] $url = 'https://packages.microsoft.com',
  Optional[Pattern[/\A[a-z0-9]+\/[0-9.]+\z/]] $path = undef,
) {
  $family = $facts['os']['family']
  unless $family in ['RedHat', 'Debian', 'Suse'] {
    fail("packages.microsoft.com has repositories for the RHEL, Debian, Ubuntu, SUSE and Amazon Linux families, not ${facts['os']['name']}.")
  }

  $major = $facts['os']['release']['major']
  $detected_path = $family ? {
    'Debian' => $facts['os']['name'] ? {
      'Ubuntu' => "ubuntu/${facts['os']['release']['full']}",
      default  => "debian/${major}",
    },
    'Suse'   => "sles/${major}",
    default  => $facts['os']['name'] ? {
      'Amazon' => "amazonlinux/${major}",
      # Fedora has repositories of its own from 43; before that Microsoft points it at RHEL 8's.
      'Fedora' => (Integer($major) >= 43) ? { true => "fedora/${major}", default => 'rhel/8' },
      default  => "rhel/${major}",
    },
  }

  # Read by packages_microsoft_com::repository.
  $repository_url = regsubst($url, '/+\z', '')
  $repository_path = $path ? {
    undef   => $detected_path,
    default => $path,
  }
  $repository_host = regsubst($repository_url, '\Ahttps?://([^/:]+).*\z', '\1')

  contain packages_microsoft_com::keys

  if $family == 'Debian' {
    # apt sees a new or changed source only after an update. The second exec covers a source
    # whose package lists are missing, as in an image built with its apt lists emptied.
    exec { 'packages_microsoft_com apt-get update':
      command     => 'apt-get update',
      path        => ['/usr/bin', '/bin', '/usr/sbin', '/sbin'],
      refreshonly => true,
      tries       => 3,
      try_sleep   => 10,
    }
    exec { 'packages_microsoft_com apt-get update for missing lists':
      command   => 'apt-get update',
      path      => ['/usr/bin', '/bin', '/usr/sbin', '/sbin'],
      provider  => 'shell',
      onlyif    => 'ls /etc/apt/sources.list.d/microsoft-*.list >/dev/null 2>&1',
      unless    => "ls /var/lib/apt/lists/ | grep -qF '${repository_host}'",
      tries     => 3,
      try_sleep => 10,
      require   => Exec['packages_microsoft_com apt-get update'],
    }
  }

  @packages_microsoft_com::repository { ['prod', 'insiders-slow', 'insiders-fast']: }
}
