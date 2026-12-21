# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Unparser::Comments, '#take_before_end' do
  let(:object) { described_class.new(ast.comments) }

  let(:ast) do
    Unparser.parse_ast(<<~RUBY)
      def hi # EOL 1
        # comment
      end # EOL 2
    RUBY
  end

  it 'returns only the comments that are before the end keyword' do
    expect(object.take_before_end(ast.node)).to eql(ast.comments.first(2))
    expect(object.take_all).to eql([ast.comments[2]])
  end

  it 'returns no comments for a node that has no end keyword' do
    expect(object.take_before_end(Unparser.parse_ast('def hi = 1 # EOL').node)).to eql([])
  end

  it 'returns no comments for a node without a location' do
    expect(object.take_before_end(Parser::AST::Node.new(:def, [:hi, nil, nil]))).to eql([])
  end

  context 'with a node whose source map knows of no end keyword' do
    let(:ast) do
      Unparser.parse_ast(<<~RUBY)
        expression ? :foo : :bar # EOL 1
        # EOL 2
      RUBY
    end

    it 'returns no comments' do
      expect(object.take_before_end(ast.node)).to eql([])
    end
  end
end
