# frozen_string_literal: true

source 'https://rubygems.org'

gemspec

gem 'mutant',       github: 'mbj/mutant', glob: 'ruby/*.gemspec', branch: 'main'
gem 'mutant-rspec', github: 'mbj/mutant', glob: 'ruby/*.gemspec', branch: 'main'

# Use the released gem again once one allows Prism 2:
# https://github.com/dgollahon/rspectre/pull/95
gem 'rspectre', github: 'sferik/rspectre', branch: 'allow-prism-2'

group :development do
  # Duel requires Ruby 3.3 or later. Platforms, rather than a check of
  # RUBY_VERSION, keep Gemfile.lock the same on every Ruby, where CI
  # installs the bundle in deployment mode. Add each new Ruby here.
  gem 'duel', '>= 0.4.0', platforms: %w[mri_33 mri_34 mri_40 mri_41]
  gem 'stackprof', platforms: :mri
end
