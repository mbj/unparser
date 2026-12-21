# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Unparser::Comments, '#take_all' do
  let(:ast) do
    Unparser.parse_ast(<<~RUBY)
      def hi # EOL 1
      end # EOL 2
    RUBY
  end

  let(:object) { described_class.new(ast.comments) }

  it 'takes all comments' do
    expect(object.take_all).to eql(ast.comments)
    expect(object.take_all).to eql([])
  end
end
