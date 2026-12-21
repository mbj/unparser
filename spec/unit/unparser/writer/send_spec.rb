# frozen_string_literal: true

RSpec.describe Unparser::Writer::Send, mutant_expression: 'Unparser*' do
  let(:selectors) { described_class.const_get(:CONSTANT_SELECTORS) }

  around do |example|
    selectors.clear
    example.run
  ensure
    selectors.clear
  end

  def unparse_call(selector)
    Unparser.unparse(s(:send, nil, selector))
  end

  describe 'a call without receiver nor arguments' do
    it 'keeps whether its selector parses as a constant' do
      unparse_call(:foo)
      unparse_call(:Foo)

      expect(selectors).to eql(foo: false, Foo: true)
    end

    it 'writes parentheses when a local variable has the name of the selector' do
      node = s(:begin, s(:lvasgn, :foo, s(:int, 1)), s(:send, nil, :foo))

      expect(Unparser.unparse(node)).to eql("foo = 1\nfoo()\n")
      expect(selectors).to eql({})
    end

    it 'takes the answer that it kept for the selector' do
      selectors[:foo] = true

      expect(unparse_call(:foo)).to eql('foo()')
    end

    it 'parses each selector once' do
      allow(Unparser).to receive(:parse_ast_either).and_call_original

      2.times { unparse_call(:foo) }

      expect(Unparser).to have_received(:parse_ast_either).with('foo').once
    end

    it 'raises for a selector that does not parse, and keeps no answer for it' do
      node = s(:send, nil, :module)

      expect { Unparser.unparse(node) }.to raise_error(
        an_instance_of(Unparser::InvalidNodeError)
          .and(having_attributes(message: 'Invalid selector for send node: :module', node:))
      )
      expect(selectors).to eql({})
    end

    context 'when the kept selectors reach the limit' do
      before { stub_const("#{described_class}::CONSTANT_SELECTORS_LIMIT", 2) }

      it 'keeps selectors up to the limit' do
        unparse_call(:a)
        unparse_call(:b)

        expect(selectors).to eql(a: false, b: false)
      end

      it 'starts again with the next selector' do
        unparse_call(:a)
        unparse_call(:b)
        unparse_call(:c)

        expect(selectors).to eql(c: false)
      end

      it 'starts again when it holds more than the limit' do
        selectors.update(a: false, b: false, c: false)

        unparse_call(:d)

        expect(selectors).to eql(d: false)
      end
    end
  end
end
