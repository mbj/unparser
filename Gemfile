# frozen_string_literal: true

source 'https://rubygems.org'

gemspec

gem 'mutant',       github: 'mbj/mutant', glob: 'ruby/*.gemspec', branch: 'main'
gem 'mutant-rspec', github: 'mbj/mutant', glob: 'ruby/*.gemspec', branch: 'main'

group :development do
  # Duel, for the performance regression guards (rake duel), runs on every
  # Ruby unparser supports, on CRuby.
  gem 'duel', '>= 0.3.2', platforms: :mri
  gem 'stackprof', platforms: :mri
end
