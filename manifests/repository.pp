# @summary One release channel of packages.microsoft.com.
#
# The `packages_microsoft_com` class declares one of these, virtually, for each channel. Realise
# the one you need rather than declaring it, so other modules can realise the same one:
#
#     include packages_microsoft_com
#     realize(Packages_microsoft_com::Repository['prod'])
#
# To remove a channel, override it with a collector. Only do so when nothing else on the node
# uses it:
#
#     Packages_microsoft_com::Repository <| title == 'prod' |> { ensure => absent }
#
# @example Microsoft's insiders-fast channel, for testing Defender for Endpoint previews
#   include packages_microsoft_com
#   realize(Packages_microsoft_com::Repository['insiders-fast'])
#
# @param ensure
#   `present` writes the repository definition, `absent` deletes it.
define packages_microsoft_com::repository (
  Enum['present', 'absent'] $ensure = 'present',
) {
  unless $title in ['prod', 'insiders-slow', 'insiders-fast'] {
    fail("packages.microsoft.com has the channels prod, insiders-slow and insiders-fast, not ${title}.")
  }

  $file_ensure = $ensure ? {
    'present' => 'file',
    default   => 'absent',
  }
  $url = $packages_microsoft_com::repository_url
  $path = $packages_microsoft_com::repository_path

  if $facts['os']['family'] == 'Debian' {
    # Microsoft publishes every Debian and Ubuntu channel under prod, with the channel as the suite.
    $suite = $title ? {
      'prod'  => $facts['os']['distro']['codename'],
      default => $title,
    }
    file { "/etc/apt/sources.list.d/microsoft-${title}.list":
      ensure  => $file_ensure,
      owner   => 'root',
      group   => 'root',
      mode    => '0644',
      content => epp('packages_microsoft_com/microsoft.list.epp', {
        'source' => "${url}/${path}/prod",
        'suite'  => $suite,
      }),
      require => Class['packages_microsoft_com::keys'],
      notify  => Exec['packages_microsoft_com apt-get update'],
      before  => Exec['packages_microsoft_com apt-get update for missing lists'],
    }
  } else {
    $repo_dir = $facts['os']['family'] ? {
      'Suse'  => '/etc/zypp/repos.d',
      default => '/etc/yum.repos.d',
    }
    $repo_name = $title ? {
      'prod'          => 'Microsoft Production',
      'insiders-slow' => 'Microsoft Insiders-Slow',
      default         => 'Microsoft Insiders-Fast',
    }
    file { "${repo_dir}/microsoft-${title}.repo":
      ensure  => $file_ensure,
      owner   => 'root',
      group   => 'root',
      mode    => '0644',
      content => epp('packages_microsoft_com/microsoft.repo.epp', {
        'channel' => $title,
        'name'    => $repo_name,
        'baseurl' => "${url}/${path}/${title}/",
      }),
      require => Class['packages_microsoft_com::keys'],
    }
  }
}
