# @summary Microsoft's signing keys for packages.microsoft.com.
#
# Microsoft signs older repositories with its original key and newer ones (RHEL 10, Debian 13,
# Ubuntu 26.04 and SLES 16) with its 2025 key. Both are installed, so one definition works
# everywhere. The keys ship with the module, so nothing is downloaded on trust, and
# `just check-keys` checks their fingerprints in CI.
#
# @api private
class packages_microsoft_com::keys {
  if $facts['os']['family'] == 'Debian' {
    file { '/usr/share/keyrings/microsoft-prod.gpg':
      ensure => file,
      owner  => 'root',
      group  => 'root',
      mode   => '0644',
      source => 'puppet:///modules/packages_microsoft_com/microsoft-prod.gpg',
    }
  } else {
    # An exec rather than a file resource, so a module that manages /etc/pki/rpm-gpg itself can
    # sit alongside this one. SLES does not have the directory.
    exec { 'packages_microsoft_com rpm-gpg directory':
      command => 'mkdir -p /etc/pki/rpm-gpg',
      path    => ['/usr/bin', '/bin'],
      creates => '/etc/pki/rpm-gpg',
    }

    $keys = {
      'microsoft.asc'      => 'BC528686B50D79E339D3721CEB3E94ADBE1229CF',
      'microsoft-2025.asc' => 'AA86F75E427A19DD33346403EE4D7792F748182B',
    }
    $keys.each |String $file, String $fingerprint| {
      file { "/etc/pki/rpm-gpg/${file}":
        ensure  => file,
        owner   => 'root',
        group   => 'root',
        mode    => '0644',
        source  => "puppet:///modules/packages_microsoft_com/${file}",
        require => Exec['packages_microsoft_com rpm-gpg directory'],
      }

      # rpm names an imported key by its short key ID, or by its whole fingerprint from RPM 6.
      $key_id = downcase($fingerprint[-8, 8])
      exec { "packages_microsoft_com import ${file}":
        command  => "rpm --import /etc/pki/rpm-gpg/${file}",
        path     => ['/usr/bin', '/bin', '/usr/sbin', '/sbin'],
        provider => 'shell',
        unless   => "rpm -q gpg-pubkey --queryformat '%{VERSION}\\n' | grep -qix -e ${key_id} -e ${downcase($fingerprint)}",
        require  => File["/etc/pki/rpm-gpg/${file}"],
      }
    }
  }
}
