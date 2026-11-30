# frozen_string_literal: true

# Acceptance tests run with Beaker through voxpupuli-acceptance: a container per system with a
# real OpenVox agent, this module installed from the checkout, and serverspec checks.
require 'voxpupuli/acceptance/spec_helper_acceptance'

configure_beaker(modules: :metadata)
