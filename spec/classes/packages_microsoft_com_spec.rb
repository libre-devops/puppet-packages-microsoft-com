# frozen_string_literal: true

require 'spec_helper'

describe 'packages_microsoft_com' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }

      it { is_expected.to compile.with_all_deps }
      it { is_expected.to contain_class('packages_microsoft_com::keys') }

      it 'declares every channel virtually and realises none' do
        is_expected.not_to contain_packages_microsoft_com__repository('prod')
        is_expected.not_to contain_file('/etc/yum.repos.d/microsoft-prod.repo')
        is_expected.not_to contain_file('/etc/apt/sources.list.d/microsoft-prod.list')
      end

      if os_facts[:os]['family'] == 'Debian'
        it 'installs the apt keyring' do
          is_expected.to contain_file('/usr/share/keyrings/microsoft-prod.gpg').with(
            ensure: 'file', owner: 'root', group: 'root', mode: '0644',
            source: 'puppet:///modules/packages_microsoft_com/microsoft-prod.gpg'
          )
        end

        it 'refreshes apt when a source changes, and when a source has no package lists' do
          is_expected.to contain_exec('packages_microsoft_com apt-get update').with(refreshonly: true)
          is_expected.to contain_exec('packages_microsoft_com apt-get update for missing lists').with(
            onlyif: 'ls /etc/apt/sources.list.d/microsoft-*.list >/dev/null 2>&1',
            unless: "ls /var/lib/apt/lists/ | grep -qF 'packages.microsoft.com'",
          )
        end

        it { is_expected.not_to contain_exec('packages_microsoft_com import microsoft.asc') }
      else
        {
          'microsoft.asc' => %w[be1229cf bc528686b50d79e339d3721ceb3e94adbe1229cf],
          'microsoft-2025.asc' => %w[f748182b aa86f75e427a19dd33346403ee4d7792f748182b],
        }.each do |file, (key_id, fingerprint)|
          it "installs and imports #{file} unless rpm has its key" do
            is_expected.to contain_file("/etc/pki/rpm-gpg/#{file}").with(
              source: "puppet:///modules/packages_microsoft_com/#{file}", mode: '0644',
            )
            is_expected.to contain_exec("packages_microsoft_com import #{file}").with(
              command: "rpm --import /etc/pki/rpm-gpg/#{file}",
              unless: "rpm -q gpg-pubkey --queryformat '%{VERSION}\\n' | grep -qix -e #{key_id} -e #{fingerprint}",
            ).that_requires("File[/etc/pki/rpm-gpg/#{file}]")
          end
        end

        it { is_expected.not_to contain_file('/usr/share/keyrings/microsoft-prod.gpg') }
        it { is_expected.not_to contain_exec('packages_microsoft_com apt-get update') }
      end
    end
  end

  context 'on an unsupported system' do
    let(:facts) { { os: { 'family' => 'Archlinux', 'name' => 'Archlinux', 'release' => { 'major' => '1', 'full' => '1' } } } }

    it { is_expected.to compile.and_raise_error(%r{not Archlinux}) }
  end

  context 'with a mirror URL with a trailing slash' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'] }
    let(:params) { { url: 'https://mirror.example.com/microsoft/' } }

    it 'looks for the mirror host in the package lists' do
      is_expected.to contain_exec('packages_microsoft_com apt-get update for missing lists').with(
        unless: "ls /var/lib/apt/lists/ | grep -qF 'mirror.example.com'",
      )
    end
  end

  context 'with a URL that is not HTTP' do
    let(:facts) { on_supported_os['redhat-9-x86_64'] }
    let(:params) { { url: 'ftp://mirror.example.com' } }

    it { is_expected.to compile.and_raise_error(%r{parameter 'url' expects a match}) }
  end
end
