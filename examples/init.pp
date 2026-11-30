# Microsoft's signing keys and its production repository. `puppet apply examples/init.pp`.
include packages_microsoft_com
realize(Packages_microsoft_com::Repository['prod'])
