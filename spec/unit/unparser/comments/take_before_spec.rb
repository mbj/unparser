# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Unparser::Comments, '#take_before' do
  let(:object) { described_class.new(ast.comments) }

  context 'when node responds to source part' do
    let(:ast) do
      Unparser.parse_ast(<<~RUBY)
        def hi # EOL 1
          # comment
        end # EOL 2
      RUBY
    end

    it 'returns no comments if none are before the node' do
      expect(object.take_before(ast.node, :expression)).to eql([])
    end

    it 'returns only the comments that are before the specified part of the node' do
      expect(object.take_before(ast.node, :end)).to eql(ast.comments.first(2))
      expect(object.take_all).to eql([ast.comments[2]])
    end
  end

  context 'when node does not respond to source part' do

    let(:ast) do
      Unparser.parse_ast(<<~RUBY)
        expression ? :foo : :bar # EOL 1
        # EOL 2
      RUBY
    end

    it 'returns no comments if none are before the node' do
      expect(object.take_before(ast.node, :expression)).to eql([])
    end

    it 'returns only the comments that are before the specified part of the node' do
      expect(object.take_before(ast.node, :end)).to eql([])
    end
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
      expect(object.take_before(ast.node, :expression)).to eql(ast.comments)
    end
  end
end
