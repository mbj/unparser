# frozen_string_literal: true

RSpec.describe Unparser::Writer::Regexp::SlashEscaped, mutant_expression: 'Unparser*' do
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

  it 'escapes every slash' do
    expect(write('/a//')).to eql('/\/a\/\//')
  end

  it 'escapes a slash after an even number of backslashes' do
    expect(write('\\\\/')).to eql('/\\\\\\//')
  end

  it 'leaves a slash after an odd number of backslashes as it is' do
    expect(write('\\/')).to eql('/\\//')
  end
end
