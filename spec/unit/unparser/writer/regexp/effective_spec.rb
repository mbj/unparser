# frozen_string_literal: true

RSpec.describe Unparser::Writer::Regexp::Effective, mutant_expression: 'Unparser*' do
  def write(string)
    buffer = Unparser::Buffer.new
    node   = s(:regexp, s(:str, string), s(:regopt))

    described_class.new(buffer:, token_close: '/', token_open: '/', **context(node)).dispatch

    buffer.content
  end

  def context(node)
    {
      comments:             Unparser::Comments.new([]),
      explicit_encoding:    nil,
      local_variable_scope: Unparser::AST::LocalVariableScope.new(node:, static_local_variables: Set.new),
      node:
    }
  end

  it 'escapes the new lines of a segment that starts with one' do
    expect(write("\na\nb")).to eql('/\c*a\c*b/')
  end

  it 'escapes the new lines of a segment of two characters' do
    expect(write("\na")).to eql('/\c*a/')
  end

  it 'writes a segment that is only a new line as it is' do
    expect(write("\n")).to eql("/\n/")
  end

  it 'writes the new lines of a segment that starts otherwise as they are' do
    expect(write("a\nb")).to eql("/a\nb/")
  end
end
