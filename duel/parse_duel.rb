# frozen_string_literal: true

# Unparser's parsing helpers, which build the AST that unparser
# understands (with the parser gem or Prism's translation, depending on
# the Ruby), and unparse_validate, which checks a round trip.
#
# Each benchmark of parsing keeps an AST of its source. Ruby frees a symbol
# that nothing refers to, so without one, an iteration would create a symbol
# for each name in the source that lib/ does not use itself, and a change to
# the names in lib/ would look like one to parsing.

require_relative 'duel_helper'

duel 'parse: a short method' do
  once do
    @source = <<~RUBY
      def call(input)
        return if input.empty?

        input.map { |item| item.fetch(:name) }.join(', ')
      end
    RUBY
    @ast = Unparser.parse(@source)
  end
  Unparser.parse(@source)
end

duel 'parse: a typical file' do
  once do
    @source = fixture('lib/cli.rb')
    @ast    = Unparser.parse(@source)
  end
  Unparser.parse(@source)
end

duel 'parse: a large file with comments' do
  once do
    @source = fixture('lib/generation.rb')
    @ast    = Unparser.parse_ast(@source)
  end
  Unparser.parse_ast(@source)
end

duel 'validate: a typical method' do
  once { @node = def_node('lib/cli.rb', :process_target) }
  Unparser.unparse_validate(@node)
end

duel 'validate: a large file' do
  once { @node = fixture_node('lib/generation.rb') }
  Unparser.unparse_validate(@node)
end
