# frozen_string_literal: true

RSpec.describe Unparser do
  # Only the parser gem needs this, so test it without parsing
  describe Unparser::Writer::Regexp::Escaped do
    it 'escapes each character that is read as the end of the file' do
      buffer = Unparser::Buffer.new
      node   = s(:regexp, s(:str, "a\x1A\0"), s(:begin, s(:send, nil, :b)), s(:str, "\x04\x04"), s(:regopt, :i))

      described_class.new(
        buffer:,
        comments:             Unparser::Comments.new([]),
        explicit_encoding:    nil,
        local_variable_scope: Unparser::AST::LocalVariableScope.new(node:, static_local_variables: Set.new),
        node:,
        token_close:          '}',
        token_open:           '%r{'
      ).dispatch

      expect(buffer.content).to eql('%r{a\cZ\c@#{b}\cD\cD}i')
    end
  end
end
