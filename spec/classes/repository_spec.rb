# frozen_string_literal: true

require 'spec_helper'

# What each system's repository path should be, as Microsoft's install scripts work it out.
EXPECTED_PATHS = {
  'redhat-8-x86_64' => 'rhel/8',
  'redhat-9-x86_64' => 'rhel/9',
  'rocky-9-x86_64' => 'rhel/9',
  'almalinux-9-x86_64' => 'rhel/9',
  'oraclelinux-9-x86_64' => 'rhel/9',
  'amazon-2023-x86_64' => 'amazonlinux/2023',
  'debian-12-x86_64' => 'debian/12',
  'ubuntu-22.04-x86_64' => 'ubuntu/22.04',
  'ubuntu-24.04-x86_64' => 'ubuntu/24.04',
  'sles-15-x86_64' => 'sles/15',
}.freeze

# The class declares each channel virtually, so these tests realise one, as a module using it does.
describe 'packages_microsoft_com' do
  let(:channel) { 'prod' }
  let(:post_condition) { "realize(Packages_microsoft_com::Repository['#{channel}'])" }

  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }

      it { is_expected.to compile.with_all_deps }

      if os_facts[:os]['family'] == 'Debian'
        it 'writes the same source line as Microsoft, signed by the bundled keyring' do
          path = EXPECTED_PATHS.fetch(os, nil)
          line = %r{^deb \[arch=amd64,arm64,armhf signed-by=/usr/share/keyrings/microsoft-prod\.gpg\] https://packages\.microsoft\.com/#{path || '[a-z]+/[0-9.]+'}/prod #{os_facts[:os]['distro']['codename']} main$}
          is_expected.to contain_file('/etc/apt/sources.list.d/microsoft-prod.list')
            .with(ensure: 'file', mode: '0644')
            .with_content(line)
            .that_requires('Class[packages_microsoft_com::keys]')
            .that_notifies('Exec[packages_microsoft_com apt-get update]')
        end
      else
        it "writes Microsoft's repository definition where the package manager looks, with every signature check on" do
          repo_dir = (os_facts[:os]['family'] == 'Suse') ? '/etc/zypp/repos.d' : '/etc/yum.repos.d'
          path = EXPECTED_PATHS.fetch(os, nil)
          is_expected.to contain_file("#{repo_dir}/microsoft-prod.repo")
            .with(ensure: 'file', mode: '0644')
            .with_content(%r{^\[packages-microsoft-com-prod\]$})
            .with_content(%r{^name=Microsoft Production$})
            .with_content(%r{^baseurl=https://packages\.microsoft\.com/#{path || '[a-z]+/[0-9]+'}/prod/$})
            .with_content(%r{^gpgcheck=1$})
            .with_content(%r{^repo_gpgcheck=1$})
            .with_content(%r{^gpgkey=file:///etc/pki/rpm-gpg/microsoft\.asc file:///etc/pki/rpm-gpg/microsoft-2025\.asc$})
            .with_content(%r{^sslverify=1$})
            .that_requires('Class[packages_microsoft_com::keys]')
        end
      end
    end
  end

  context 'with the insiders-fast channel' do
    let(:channel) { 'insiders-fast' }

    context 'on RHEL 9' do
      let(:facts) { on_supported_os['redhat-9-x86_64'] }

      it do
        is_expected.to contain_file('/etc/yum.repos.d/microsoft-insiders-fast.repo')
          .with_content(%r{^\[packages-microsoft-com-insiders-fast\]$})
          .with_content(%r{^name=Microsoft Insiders-Fast$})
          .with_content(%r{^baseurl=https://packages\.microsoft\.com/rhel/9/insiders-fast/$})
      end
    end

    context 'on Ubuntu 24.04' do
      let(:facts) { on_supported_os['ubuntu-24.04-x86_64'] }

      it 'uses the prod path with the channel as the suite, as Microsoft does' do
        is_expected.to contain_file('/etc/apt/sources.list.d/microsoft-insiders-fast.list')
          .with_content(%r{ https://packages\.microsoft\.com/ubuntu/24\.04/prod insiders-fast main$})
      end
    end
  end

  context 'with a collector that removes the channel' do
    let(:facts) { on_supported_os['redhat-9-x86_64'] }
    let(:post_condition) { "Packages_microsoft_com::Repository <| title == 'prod' |> { ensure => absent }" }

    it { is_expected.to contain_file('/etc/yum.repos.d/microsoft-prod.repo').with_ensure('absent') }
  end

  context 'with a mirror and a path' do
    let(:facts) { on_supported_os['redhat-9-x86_64'] }
    let(:params) { { url: 'https://mirror.example.com/ms//', path: 'rhel/8' } }

    it { is_expected.to contain_file('/etc/yum.repos.d/microsoft-prod.repo').with_content(%r{^baseurl=https://mirror\.example\.com/ms/rhel/8/prod/$}) }
  end

  {
    '42' => 'rhel/8',
    '43' => 'fedora/43',
  }.each do |release, path|
    context "on Fedora #{release}" do
      let(:facts) do
        on_supported_os['redhat-9-x86_64'].merge(os: { 'family' => 'RedHat', 'name' => 'Fedora', 'release' => { 'major' => release, 'full' => release } })
      end

      it { is_expected.to contain_file('/etc/yum.repos.d/microsoft-prod.repo').with_content(%r{^baseurl=https://packages\.microsoft\.com/#{path}/prod/$}) }
    end
  end

  context 'with two modules realising the same channel' do
    let(:facts) { on_supported_os['redhat-9-x86_64'] }
    let(:post_condition) do
      "realize(Packages_microsoft_com::Repository['prod'])\nrealize(Packages_microsoft_com::Repository['prod', 'insiders-fast'])"
    end

    it { is_expected.to compile.with_all_deps }
    it { is_expected.to contain_file('/etc/yum.repos.d/microsoft-prod.repo') }
    it { is_expected.to contain_file('/etc/yum.repos.d/microsoft-insiders-fast.repo') }
    it { is_expected.not_to contain_file('/etc/yum.repos.d/microsoft-insiders-slow.repo') }
  end
end
