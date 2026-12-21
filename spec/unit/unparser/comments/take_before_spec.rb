# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Unparser::Comments, '#take_before' do
  let(:object) { described_class.new(ast.comments) }

  let(:ast) do
    Unparser.parse_ast(<<~RUBY)
      foo # EOL
    RUBY
  end

  it 'returns no comments if none are before the node' do
    expect(object.take_before(ast.node)).to eql([])
  end

  it 'returns no comments for a node without a location' do
    expect(object.take_before(Parser::AST::Node.new(:send, [nil, :baz]))).to eql([])
  end

  context 'when a doc comment ends where the node begins' do
    let(:ast) do
      Unparser.parse_ast(<<~RUBY)
        =begin
        doc
        =end
        foo
      RUBY
    end

    it 'returns the doc comment' do
      expect(object.take_before(ast.node)).to eql(ast.comments)
    end
  end
end
