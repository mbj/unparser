# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Unparser::Comments, '#consume' do
  let(:ast) do
    Unparser.parse_ast(<<~RUBY)
      foo # EOL 1
      bar # EOL 2
    RUBY
  end

  let(:object) { described_class.new(ast.comments) }

  it 'causes further EOL comments to be returned' do
    expect(object.take_eol_comments).to eql([])
    object.consume(ast.node.children.first)
    expect(object.take_eol_comments).to eql([ast.comments[0]])
    object.consume(ast.node.children.last)
    expect(object.take_eol_comments).to eql([ast.comments[1]])
  end

  it 'consumes the whole node' do
    object.consume(ast.node)
    expect(object.take_eol_comments).to eql(ast.comments)
  end

  it 'keeps the consumed range for a node without a location' do
    object.consume(ast.node.children.first)
    object.consume(Parser::AST::Node.new(:send, [nil, :baz]))
    expect(object.take_eol_comments).to eql([ast.comments[0]])
  end
end
