# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Unparser::Comments, '#consume' do

  let(:ast) do
    Unparser.parse_ast(<<~RUBY)
      def hi # EOL 1
      end # EOL 2
    RUBY
  end

  let(:object) { described_class.new(ast.comments) }

  it 'causes further EOL comments to be returned' do
    expect(object.take_eol_comments).to eql([])
    object.consume(ast.node, :name)
    expect(object.take_eol_comments).to eql([ast.comments[0]])
    object.consume(ast.node, :end)
    expect(object.take_eol_comments).to eql([ast.comments[1]])
  end

  it 'consumes the whole node by default' do
    object.consume(ast.node)
    expect(object.take_eol_comments).to eql(ast.comments)
  end

  it 'keeps the consumed range for a part the node does not have' do
    object.consume(ast.node, :name)
    object.consume(ast.node, :heredoc_end)
    expect(object.take_eol_comments).to eql([ast.comments[0]])
  end
end
