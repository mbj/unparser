# frozen_string_literal: true

require 'benchmark'

RSpec.describe Unparser::Writer::DynamicString, mutant_expression: 'Unparser*' do
  describe 'dynamic string unparsing edge cases' do
    # Integration tests to verify roundtripping of various dynamic string patterns

    describe 'strings ending without newline' do
      it 'correctly unpars' do
        code = '"\n\n #{x}"'
        ast = Unparser.parse(code)
        unparsed = Unparser.unparse(ast)
        reparsed = Unparser.parse(unparsed)

        expect(ast).to eq(reparsed)
      end
    end

    describe 'strings with interpolation not at end' do
      it 'correctly unpars when interpolation is last' do
        code = '"foo\n#{x}"'
        ast = Unparser.parse(code)
        unparsed = Unparser.unparse(ast)
        reparsed = Unparser.parse(unparsed)

        expect(ast).to eq(reparsed)
      end

      it 'correctly unpars when str is last but no newline' do
        code = '"#{x}bar"'
        ast = Unparser.parse(code)
        unparsed = Unparser.unparse(ast)
        reparsed = Unparser.parse(unparsed)

        expect(ast).to eq(reparsed)
      end

      it 'correctly unpars when str is last with newline' do
        code = '"#{x}bar\n"'
        ast = Unparser.parse(code)
        unparsed = Unparser.unparse(ast)
        reparsed = Unparser.parse(unparsed)

        expect(ast).to eq(reparsed)
      end
    end

    describe 'complex and large dynamic strings' do
      it 'handles patterns with many interpolations' do
        # Create a complex pattern with many interpolations
        code = '"a" "#{a}" "b" "#{b}" "c" "#{c}" "d" "#{d}" "e"'
        ast = Unparser.parse(code)
        unparsed = Unparser.unparse(ast)
        reparsed = Unparser.parse(unparsed)

        expect(ast).to eq(reparsed)
      end

      it 'handles very large dynamic strings without performance issues' do
        # Create a large dynamic string with many segments
        parts = []
        20.times do |i|
          parts << "\"str#{i}\""
          parts << "\"\#{var#{i}}\""
        end
        code = parts.join(' ')

        ast = Unparser.parse(code)

        unparsed = nil
        elapsed = Benchmark.realtime { unparsed = Unparser.unparse(ast) }

        expect(elapsed).to be < 5.0 # Should complete in under 5 seconds

        reparsed = Unparser.parse(unparsed)
        expect(ast).to eq(reparsed)
      end

      # The local variable is assigned outside of the string, so no way to
      # write it round trips. Trying each way to split it never finished.
      it 'fails for a large dynamic string that does not round trip' do
        dstr = Unparser.parse(%(x = 1; "#{'#{x}a' * 20}")).children.last

        expect { Unparser.unparse(dstr) }.to raise_error(Unparser::UnsupportedNodeError)
      end

      it 'handles deeply nested string concatenation' do
        code = '"a" "b" "c" "#{x}" "d" "e" "f" "#{y}" "g" "h"'
        ast = Unparser.parse(code)
        unparsed = Unparser.unparse(ast)
        reparsed = Unparser.parse(unparsed)

        expect(ast).to eq(reparsed)
      end
    end
  end

  describe 'strings that only round trip with escapes' do
    let(:string) { %("a\\\\\n\#{x}\n\\\\d\nb") }

    it 'writes one string with escapes' do
      expect(Unparser.unparse(Unparser.parse(string))).to eql(%("a\\\\\\n\#{x}\n\\\\d\nb"))
    end

    it 'writes a heredoc if that round trips' do
      source = %(<<-HEREDOC\na\n\\\\d\n\#{x}\n\\\\d\nb\nHEREDOC\n)

      expect(Unparser.unparse(Unparser.parse(source))).to eql(source)
    end

    # The string would have to span the line where the heredoc starts
    it 'fails after a heredoc on the same line' do
      heredoc = Unparser.parse("<<-HEREDOC\n#{"a\n" * 8}HEREDOC\n")
      node    = Parser::AST::Node.new(:array, [heredoc, Unparser.parse(string)])

      expect { Unparser.unparse(node) }.to raise_error(Unparser::UnsupportedNodeError)
    end

    it 'fails if the string does not round trip with escapes either' do
      node = Unparser.parse('x = 1; "#{x}"').children.last

      expect { Unparser.unparse(node) }.to raise_error(Unparser::UnsupportedNodeError)
    end
  end

  describe 'heredocs' do
    it 'escapes a new line inside of a segment' do
      source = %("a\\nb\#{x}\#{x}\#{x}\#{x}\#{x}\#{x}\#{x}\\n")

      expect(Unparser.unparse(Unparser.parse(source)))
        .to eql(%(<<-HEREDOC\na\\nb\#{x}\#{x}\#{x}\#{x}\#{x}\#{x}\#{x}\nHEREDOC\n))
    end
  end
end
