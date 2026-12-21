# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Unparser::Comments, '#take_eol_comments' do
  let(:ast) do
    Unparser.parse_ast(<<~RUBY)
      def hi(a) # EOL 1
      =begin
      doc comment
      =end
      end # EOL 2
    RUBY
  end

  let(:object) { described_class.new(ast.comments) }

  it 'returns no comments if nothing has been consumed' do
    expect(object.take_eol_comments).to eql([])
  end

  it 'returns comments once their line has been consumed' do
    object.consume(ast.node.children[1])
    expect(object.take_eol_comments).to eql([ast.comments[0]])
  end

  it 'leaves doc comments to be taken later' do
    object.consume(ast.node)
    expect(object.take_eol_comments).to eql([ast.comments[0], ast.comments[2]])
    expect(object.take_all).to eql([ast.comments[1]])
  end

  it 'puts several doc comments back in their order' do
    ast = Unparser.parse_ast(<<~RUBY)
      =begin
      first
      =end
      =begin
      second
      =end
      foo # EOL
      # after
    RUBY

    object = described_class.new(ast.comments)
    object.consume(ast.node)

    expect(object.take_eol_comments).to eql([ast.comments[2]])
    expect(object.take_all).to eql([ast.comments[0], ast.comments[1], ast.comments[3]])
  end
end
