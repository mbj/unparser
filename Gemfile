# frozen_string_literal: true

source 'https://rubygems.org'

gemspec

gem 'mutant',       github: 'mbj/mutant', glob: 'ruby/*.gemspec', branch: 'main'
gem 'mutant-rspec', github: 'mbj/mutant', glob: 'ruby/*.gemspec', branch: 'main'

# Use the released gem again once one allows Prism 2:
# https://github.com/dgollahon/rspectre/pull/95
gem 'rspectre', github: 'sferik/rspectre', branch: 'allow-prism-2'

group :development do
  gem 'duel',      '>= 0.4.0', platforms: :mri
  gem 'stackprof', platforms: :mri
end
