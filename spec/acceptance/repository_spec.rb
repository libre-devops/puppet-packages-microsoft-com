# frozen_string_literal: true

require 'spec_helper_acceptance'

describe 'packages_microsoft_com' do
  family = fact('os.family')

  context 'with the prod channel' do
    it_behaves_like 'an idempotent resource' do
      let(:manifest) do
        <<~PUPPET
          include packages_microsoft_com
          realize(Packages_microsoft_com::Repository['prod'])
        PUPPET
      end
    end

    if family == 'Debian'
      describe file('/etc/apt/sources.list.d/microsoft-prod.list') do
        it { is_expected.to be_file }
        its(:content) { is_expected.to include('signed-by=/usr/share/keyrings/microsoft-prod.gpg] https://packages.microsoft.com/') }
      end

      # The source's signature checks out, so apt can see Microsoft's packages.
      describe command('apt-cache policy azcmagent mdatp') do
        its(:exit_status) { is_expected.to eq 0 }
        its(:stdout) { is_expected.to include('packages.microsoft.com') }
      end
    else
      repo = (family == 'Suse') ? '/etc/zypp/repos.d/microsoft-prod.repo' : '/etc/yum.repos.d/microsoft-prod.repo'

      describe file(repo) do
        it { is_expected.to be_file }
        its(:content) { is_expected.to match(%r{^repo_gpgcheck=1$}) }
      end

      describe command("rpm -q gpg-pubkey --queryformat '%{VERSION}\\n'") do
        its(:stdout) { is_expected.to match(%r{be1229cf}i) }
        its(:stdout) { is_expected.to match(%r{f748182b}i) }
      end

      # The metadata's signature checks out with the bundled keys. zypper reads rpm's keys, so it
      # refreshes without being asked to trust anything. dnf keeps a keyring of its own for
      # metadata signatures and imports the repository's keys into it when run with -y, as
      # Puppet's package provider runs it.
      list = if family == 'Suse'
               'zypper --non-interactive refresh packages-microsoft-com-prod && zypper --non-interactive search --repo packages-microsoft-com-prod mdatp'
             else
               'dnf -y -q --disablerepo=* --enablerepo=packages-microsoft-com-prod list --available mdatp'
             end
      describe command(list) do
        its(:exit_status) { is_expected.to eq 0 }
        its(:stdout) { is_expected.to include('mdatp') }
      end
    end
  end

  context 'with the prod channel removed' do
    it_behaves_like 'an idempotent resource' do
      let(:manifest) do
        <<~PUPPET
          include packages_microsoft_com
          Packages_microsoft_com::Repository <| title == 'prod' |> { ensure => absent }
        PUPPET
      end
    end

    describe file((family == 'Debian') ? '/etc/apt/sources.list.d/microsoft-prod.list' : '/etc/yum.repos.d/microsoft-prod.repo') do
      it { is_expected.not_to exist }
    end
  end
end
