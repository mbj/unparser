# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Unparser, mutant_expression: 'Unparser*' do
  describe '.buffer' do
    let(:source) { 'a + b' }

    def apply
      described_class.buffer(source)
    end

    it 'returns parser buffer with expected name' do
      expect(apply.name).to eql('(string)')
    end

    it 'returns parser buffer with pre-filled source' do
      expect(apply.source).to eql(source)
    end

    context 'with a non default identification' do
      def apply
        described_class.buffer(source, '(foo)')
      end

      it 'returns parser buffer with expected name' do
        expect(apply.name).to eql('(foo)')
      end
    end
  end

  describe '.parse_ast' do
    def source_as_read(source)
      described_class.parse_ast(source).node.location.expression.source_buffer.source
    end

    it 'reads source in the encoding of a comment only Ruby reads' do
      expect(source_as_read("# vim: set fileencoding=euc-jp\n\"\xA4\xA2\"".b))
        .to eql("# vim: set fileencoding=euc-jp\n\"\u3042\"")
    end

    it 'reads source in the encoding of such a comment after a shebang' do
      expect(source_as_read("#!ruby\n# vim: set fileencoding=euc-jp\n\"\xA4\xA2\"".b))
        .to eql("#!ruby\n# vim: set fileencoding=euc-jp\n\"\u3042\"")
    end

    it 'reads source with such a binary comment as binary' do
      source = "# vim: set fileencoding=binary\n\"\xA4\xA2\""

      expect(source_as_read(source)).to eql(source.b)
    end

    it 'leaves source with a comment parser reads to parser' do
      expect(source_as_read("# encoding: euc-jp\n\"\xA4\xA2\"".b)).to eql("# encoding: euc-jp\n\"\u3042\"")
    end

    it 'keeps source without such a comment as it is' do
      source = "# a\n\"\u3042\""

      expect(source_as_read(source)).to eql(source)
    end

    it 'has the encoding of such a comment as its explicit encoding' do
      expect(described_class.parse_ast("# vim: set fileencoding=euc-jp\n1").explicit_encoding).to be(Encoding::EUC_JP)
    end
  end

  describe '.recognize_encoding' do
    def apply
      described_class.recognize_encoding(source.b)
    end

    {
      "# encoding: euc-jp\n"                 => Encoding::EUC_JP,
      "# vim: set fileencoding=euc-jp :\n"   => Encoding::EUC_JP,
      "# Coding: euc-jp\n"                   => Encoding::EUC_JP,
      "#!ruby\n# vim: fileencoding=euc-jp\n" => Encoding::EUC_JP,
      "# vim: fileencoding=euc-jp-unix\n"    => Encoding::EUC_JP,
      "# vim: fileencoding=utf8-mac\n"       => Encoding::UTF8_MAC,
      "# vim: fileencoding = binary\n"       => Encoding::BINARY,
      "# a\n# vim: fileencoding=euc-jp\n"    => nil,
      "a\n# vim: fileencoding=euc-jp\n"      => nil,
      "a # vim: fileencoding=euc-jp\n"       => nil,
      "#!ruby\na\n# coding: euc-jp\n"        => nil,
      "#!ruby coding=euc-jp\n# a\n"          => nil,
      "\xEF\xBB\xBF# coding: euc-jp\n"       => Encoding::UTF_8,
      ''                                     => nil
    }.each do |source, expected|
      context "with #{source.inspect}" do
        let(:source) { source }

        it "returns #{expected.inspect}" do
          expect(apply).to be(expected)
        end
      end
    end

    context 'with an encoding Ruby does not know' do
      let(:source) { "# vim: set fileencoding=bogus\n" }

      it 'raises like parser' do
        expect { apply }.to raise_error(Parser::UnknownEncodingInMagicComment, 'unknown encoding name - bogus')
      end
    end
  end

  describe '.parser' do
    let(:invalid_source_buffer) { described_class.buffer('a +') }

    def apply
      described_class.parser
    end

    context 'with invalid source' do
      def apply
        super.tap do |parser|
          parser.diagnostics.consumer = ->(_) {}
        end
      end

      it 'returns a parser that fails with syntax error' do
        expect { apply.parse(invalid_source_buffer) }
          .to raise_error(Parser::SyntaxError)
      end
    end
  end

  describe '.parse' do
    def apply
      described_class.parse(source)
    end

    context 'with present source' do
      let(:source) { 'self[1]=2' }

      it 'returns expected AST' do
        expect(apply).to eql(s(:indexasgn, s(:self), s(:int, 1), s(:int, 2)))
      end
    end

    context 'with empty source' do
      let(:source) { '' }

      it 'returns ni' do
        expect(apply).to be_nil
      end
    end

    context 'with a syntax error' do
      let(:source) { '[' }

      it 'raises error' do
        expect { apply }.to raise_error(Parser::SyntaxError)
      end
    end
  end

  describe '.parse_ast_either' do
    def apply
      described_class.parse_ast_either(source)
    end

    context 'with present source' do
      let(:source) { 'self[1]=2' }

      it 'returns right value with expected AST' do
        expect(apply.fmap(&:node)).to eql(right(s(:indexasgn, s(:self), s(:int, 1), s(:int, 2))))
      end
    end

    context 'with empty source' do
      let(:source) { '' }

      it 'returns right value with nil' do
        expect(apply.fmap(&:node)).to eql(right(nil))
      end
    end

    context 'with a syntax error' do
      let(:source) { '[' }

      it 'returns left value with syntax error' do
        result = apply

        # Syntax errors that compare nicely under #eql? are hard to construct
        expect(result).to be_instance_of(Unparser::Either::Left)
        expect(result.from_left).to be_instance_of(Parser::SyntaxError)
      end
    end
  end

  describe '.unparse_validate' do
    def apply
      Unparser.unparse_validate(Unparser.parse('true'))
    end

    context 'when successful with comments' do
      def apply
        node, comments = Unparser.parser.parse_with_comments(Unparser.buffer('true # foo'))
        Unparser.unparse_validate(node, comments:)
      end

      it 'returns right value with generated source' do
        expect(apply).to eql(right('true # foo'))
      end
    end

    context 'when successful without comments' do
      it 'returns right value with generated source' do
        expect(apply).to eql(right('true'))
      end
    end

    context 'when unsuccessful' do
      before do
        allow(Unparser::Validation).to receive_messages(from_string: validation)
      end

      let(:validation) do
        instance_double(Unparser::Validation, success?: false)
      end

      it 'returns left value with validation' do
        expect(apply).to eql(left(validation))
      end
    end
  end

  describe '.unparse_ast_either' do
    def apply
      described_class.unparse_ast_either(ast)
    end

    let(:ast) do
      described_class::AST.new(
        node:                   node,
        comments:               [],
        explicit_encoding:      nil,
        static_local_variables: Set.new
      )
    end

    context 'with a valid node' do
      let(:node) { described_class.parse('true') }

      it 'returns expected source' do
        expect(apply).to eql(right('true'))
      end
    end

    context 'with an invalid node' do
      let(:node) { s(:unsupported) }

      it 'returns expected error' do
        expect(apply.lmap { |value| [value.class, value.message] }).to eql(
          left(
            [
              described_class::UnknownNodeError,
              'Unknown node type: :unsupported'
            ]
          )
        )
      end
    end
  end

  # The parser gem reads a line of the heredoc as part of the regexp
  if Gem::Version.new(RUBY_VERSION) >= '3.4'
    describe 'regexps continued after the body of a heredoc' do
      def parse_regexp(source)
        described_class.parse(source).children.last
      end

      x = Parser::AST::Node.new(:begin, [Parser::AST::Node.new(:send, [nil, :x])])

      {
        "foo(<<~A, /b\\\na\nA\nb/)"       => [%w[bb], '/bb/'],
        "foo(<<~A, /\\\na\nA\nb/)"        => [%w[b], '/b/'],
        "foo(<<~A, /b\na\nA\nc\\\nd/)"    => [%W[b\n cd], "/b\ncd/"],
        "foo(<<~A, /b\\\na\nA\nc\nd/)"    => [%W[bc\n d], "/bc\nd/"],
        "foo(<<~A, /b\#{x}\\\na\nA\n/)"   => [['b', x], '/b#{x}/'],
        "foo(<<~A, /b\\\na\nA\nc\#{x}d/)" => [['bc', x, 'd'], '/bc#{x}d/'],
        "foo(<<~A, /b\#{x}c\\\na\nA\nd/)" => [['b', x, 'cd'], '/b#{x}cd/']
      }.each do |source, (parts, generated)|
        it "joins the parts of #{source.inspect}" do
          children = parts.map { |part| part.instance_of?(String) ? s(:str, part) : part }
          node     = described_class.parse(source)

          expect(node.children.last).to eql(s(:regexp, *children, s(:regopt)))
          expect(described_class.unparse(node)).to eql(%(foo("a\\n", #{generated})))
        end
      end

      it 'locates the joined parts' do
        location = parse_regexp("foo(<<~A, /b\\\na\nA\nc/)").children.first.location

        expect(location.expression.source).to eql("b\\\na\nA\nc")
        expect(location.begin).to be_nil
        expect(location.end).to be_nil
      end

      it 'keeps the location of other parts' do
        regexp = parse_regexp("foo(/b\nc/)")

        expect(regexp.children.first(2).map { |part| part.location.expression.source }).to eql(%W[b\n c])
        expect(regexp.location.expression.source).to eql("/b\nc/")
        expect(regexp.location.end.source).to eql('/')
      end
    end
  end

  describe 'nodes that parser does not build' do
    def kwsplat(name)
      s(:kwsplat, s(:send, nil, name))
    end

    {
      'a { |(b)| }'   => s(:begin, s(:arg, :b)),
      'a { |b| }'     => s(:arg, :b),
      'a { |((b))| }' => s(:mlhs, s(:arg, :b)),
      'a { |(*b)| }'  => s(:restarg, :b)
    }.each do |source, expected|
      it "parses the parameter of #{source}" do
        expect(described_class.parse(source).children.fetch(1)).to eql(s(:args, s(:procarg0, expected)))
      end
    end

    it 'parses several parameters in parentheses as parser does' do
      expect(described_class.parse('a { |(b, c)| }').children.fetch(1))
        .to eql(s(:args, s(:procarg0, s(:arg, :b), s(:arg, :c))))
    end

    it 'parses keyword splats in an array' do
      expect(described_class.parse('[**a]')).to eql(s(:array, s(:kwargs, kwsplat(:a))))
      expect(described_class.parse('[1, **a, **b]')).to eql(s(:array, s(:int, 1),
                                                              s(:kwargs, kwsplat(:a), kwsplat(:b))))
    end

    it 'parses other hashes in an array as parser does' do
      expect(described_class.parse('[{ **a }]')).to eql(s(:array, s(:hash, kwsplat(:a))))
      expect(described_class.parse('[{ **a }, 1]')).to eql(s(:array, s(:hash, kwsplat(:a)), s(:int, 1)))
      expect(described_class.parse('[**a, b: 1]'))
        .to eql(s(:array, s(:hash, kwsplat(:a), s(:pair, s(:sym, :b), s(:int, 1)))))
    end

    it 'builds an empty array from no elements' do
      buffer = described_class.buffer('[]')
      tokens = [0, 1].map do |index|
        [buffer.source[index], Parser::Source::Range.new(buffer, index, index + 1)]
      end

      expect(described_class.parser.builder.array(tokens.first, nil, tokens.last)).to eql(s(:array))
    end

    it 'locates them' do
      array      = described_class.parse('[1, **a]')
      parameters = described_class.parse('a { |(b)| }').children.fetch(1)

      expect(array.location.begin.source).to eql('[')
      expect(array.location.end.source).to eql(']')
      expect(array.location.expression.source).to eql('[1, **a]')
      expect(array.children.last.location.expression.source).to eql('**a')
      expect(parameters.children.first.location.expression.source).to eql('(b)')
    end
  end

  describe '.unparse' do
    context 'with an unknown node type' do
      def apply
        Unparser.unparse(node)
      end

      let(:node) { s(:example_node) }

      it 'raises UnknownNodeError' do
        expect { apply }.to raise_error(
          Unparser::UnknownNodeError,
          'Unknown node type: :example_node'
        )
      end
    end

    context 'with comments' do
      def apply
        node, comments = Unparser.parser.parse_with_comments(Unparser.buffer('true # foo'))
        Unparser.unparse(node, comments:)
      end

      it 'returns right value with generated source' do
        expect(apply).to eql('true # foo')
      end
    end

    def parser
      Unparser.parser
    end

    def buffer(input)
      Unparser.buffer(input)
    end

    def parse_with_comments(string)
      parser.parse_with_comments(buffer(string))
    end

    def assert_generates_from_string(string, expected)
      node, comments = parse_with_comments(string)
      assert_generates_from_ast(node, comments, expected.chomp)
    end

    def assert_generates_from_ast(node, comments, expected)
      generated = Unparser.unparse(node, comments:).chomp
      expect(generated).to eql(expected)

      generated_node, generated_comments = parse_with_comments(generated)
      expect(generated_node).to eql(node)
      expect(Unparser.unparse(generated_node, comments: generated_comments).chomp).to eql(expected)
    end

    def self.assert_generates(input, expected)
      it "generates #{input} as #{expected}" do
        assert_generates_from_string(input, expected)
      end
    end

    def self.assert_source(string)
      it 'round trips' do
        ast, comments = parse_with_comments(string)
        generated = described_class.unparse(ast, comments:).chomp
        expect(generated).to eql(string.chomp)
        generated_ast, _comments = parse_with_comments(generated)
        expect(ast == generated_ast).to be(true)
      end
    end

    context 'with empty source' do
      assert_source ''
    end

    describe 'send with a selector that is not ASCII' do
      let(:node) { s(:send, nil, :fé) }

      it 'unparses it without changing the string of its selector' do
        expect { expect(described_class.unparse(node)).to eql('fé') }.not_to output.to_stderr
      end
    end

    describe 'method that accepts no block' do
      let(:node) { s(:def, :foo, s(:args, s(:arg, :bar), s(:blocknilarg)), nil) }

      # Only Ruby 4.1 and later can parse it
      it 'generates expected source' do
        expect(described_class.unparse(node)).to eql("def foo(bar, &nil)\nend")
      end
    end

    describe 'method definition without a child for the body' do
      it 'generates expected source' do
        expect(described_class.unparse(s(:def, :foo, s(:args)))).to eql("def foo\nend")
        expect(described_class.unparse(s(:defs, s(:self), :foo, s(:args)))).to eql("def self.foo\nend")
      end
    end

    context 'with a comment naming an encoding off the lines Ruby reads it from' do
      assert_generates "#!/usr/bin/env ruby\n\n# encoding: binary\nfoo\n",
                       "#!/usr/bin/env ruby\n\n# encoding: binary\nfoo"
      assert_generates "#!/usr/bin/env ruby\n\n\n# encoding: bogus\nfoo\n",
                       "#!/usr/bin/env ruby\n\n# encoding: bogus\nfoo"
      assert_generates "\n# -*- coding: binary -*-\nfoo\n", "\n# -*- coding: binary -*-\nfoo"
      assert_generates "\n#!/usr/bin/env ruby\n# encoding: binary\nfoo\n",
                       "#!/usr/bin/env ruby\n\n# encoding: binary\nfoo"
      assert_generates "\n  # encoding: binary\nfoo\n", "\n# encoding: binary\nfoo"
      assert_generates "#!/usr/bin/env ruby\n\n# Encoding: binary\nfoo\n",
                       "#!/usr/bin/env ruby\n\n# Encoding: binary\nfoo"
      assert_generates "\n# vim: set fileencoding=binary :\nfoo\n", "\n# vim: set fileencoding=binary :\nfoo"
      assert_generates "# a\n\n# encoding: binary\nfoo\n", "# a\n# encoding: binary\nfoo"
      assert_generates "#!/usr/bin/env ruby\n\n# a\nfoo\n", "#!/usr/bin/env ruby\n# a\nfoo"
      assert_source "# encoding: binary\nfoo"
      assert_source "#!/usr/bin/env ruby\n# encoding: binary\nfoo"
      assert_source "# encoding: binary
foo"
      assert_source "#!/usr/bin/env ruby\n\t# encoding: binary\nfoo"
    end

    it 'writes a comment after a statement on the next line' do
      ast = described_class.parse_ast("a = 1..; # b\nc\n")

      expect(described_class.unparse_ast(ast)).to eql("a = 1..;\n# b\nc\n")
    end

    it 'writes no empty line after a statement that ends its own line' do
      node = s(:begin, s(:xstr, s(:str, "a\n"), s(:str, '')), s(:self))

      expect(described_class.unparse(node)).to eql("<<~`HEREDOC`\n  a\n  HEREDOC\nself\n")
    end

    # A byte order mark is written escaped in these names, as mutant cannot
    # report a name that holds one
    context 'with unicode escapes' do
      {
        ':a'                    => ':a',
        ':"\u00e9a\u3042"'      => ':"\u{e9}a\u{3042}"',
        '`\u00e9 \u3042`'       => '`\u{e9} \u{3042}`',
        '"\u00e9\u3042#{a}"'    => '"\u{e9}\u{3042}#{a}"',
        ':"\u00e9\n#{a}\u00e9"' => ":\"\\u{e9}\n\#{a}\\u{e9}\""
      }.each do |source, expected|
        it "keeps those of #{source} when the source has another encoding" do
          ast = described_class.parse_ast("# encoding: us-ascii\n#{source}\n")

          expect(described_class.unparse_ast(ast)).to eql("# encoding: us-ascii\n#{expected}")
        end
      end

      it 'writes the characters when the source is in UTF-8' do
        ast = described_class.parse_ast("# encoding: utf-8\n[:\"\\u00e9\", \"\\u00e9\#{a}\"]\n")

        expect(described_class.unparse_ast(ast)).to eql("# encoding: utf-8\n[:é, \"é\#{a}\"]")
      end

      it 'writes the characters when the source names no encoding' do
        expect(described_class.unparse(s(:sym, :é))).to eql(':é')
      end
    end

    context 'with a byte order mark before a comment naming an encoding' do
      [
        ["\uFEFF# encoding: binary\n\"é\"\n", "\uFEFF# encoding: binary\n\"é\""],
        ["\uFEFF#!/usr/bin/env ruby\n# encoding: binary\nfoo\n",
         "#!/usr/bin/env ruby\n\n# encoding: binary\nfoo"],
        ["\uFEFF  # encoding: binary\nfoo\n", "\uFEFF  # encoding: binary\nfoo"],
        ["\uFEFF\n# encoding: binary\nfoo\n", "\n# encoding: binary\nfoo"],
        ["\uFEFF# a\nfoo\n", "# a\nfoo"]
      ].each do |input, expected|
        it "generates #{input.dump} as #{expected.dump}" do
          assert_generates_from_string(input, expected)
        end
      end
    end

    context 'with a comment naming an encoding after code outside the node' do
      def unparse_last(source)
        ast, comments = parse_with_comments(source)
        Unparser.unparse(ast.children.last, comments:)
      end

      it 'writes neither the code nor the comment where Ruby reads an encoding from' do
        expect(unparse_last("foo # encoding: binary\nbar\n")).to eql("\n# encoding: binary\nbar")
        expect(unparse_last("#!x\nfoo # coding: binary\nbar\n")).to eql("#!x\n\n# coding: binary\nbar")
      end
    end

    describe 'invalid send selector' do
      let(:node) { s(:send, nil, :module) }

      it 'raises InvalidNode error' do
        expect { described_class.unparse(node) }.to raise_error do |error|
          expect(error).to be_a(Unparser::InvalidNodeError)
          expect(error.message).to eql('Invalid selector for send node: :module')
          expect(error.node).to be(node)
        end
      end
    end

    describe 'regexp without a round tripping delimiter' do
      let(:node) { s(:regexp, s(:str, '\\/{'), s(:regopt)) }

      it 'raises UnsupportedNodeError' do
        expect { described_class.unparse(node) }.to raise_error(
          Unparser::UnsupportedNodeError,
          "Unparser cannot round trip this node: #{node.inspect}"
        )
      end
    end

    %w[next return break].each do |keyword|
      context keyword do
        assert_source "#{keyword} 1"
        assert_source "#{keyword} 2, 3"
        assert_source "#{keyword} *nil"
        assert_source "#{keyword} *foo, bar"

        assert_source <<~RUBY
          foo { |bar|
            bar =~ // or #{keyword}
            baz
          }
        RUBY
      end
    end

    describe 'dynamic symbol with interpolated variables' do
      assert_source ':"a#@b#@@c#$d#$1"'
      assert_generates '%I[a#{b}c #@d]', '[:"a#{b}c", :"#@d"]'
    end

    describe 'negation of an expression with a lower precedence' do
      assert_source 'foo(not(a && b))'
      assert_source 'foo(not(a || b))'
      assert_source 'a || not(b in c)'
      assert_source "case not(1 in 2)\nin false then\n  3\nend"
      assert_generates 'not a and b', '!a && b'
      assert_generates '!(a in b)', '!(a in b)'
    end

    describe 'sign that is not a part of the number after it' do
      assert_source '2.-@'
      assert_source '0.5.-@'
      assert_source '2r.-@'
      assert_source '2i.-@'
      assert_source '1..2.-@'
      assert_source '0.5.+@'
      assert_source '++2'
      assert_source '-2.-@'
      assert_source '!2'
      assert_source '-(2)'
    end

    describe 'and / or with an operand only their keyword can have' do
      [
        'a = 1',
        'A = 1',
        '@a = 1',
        '@@a = 1',
        '$a = 1',
        'a ||= 1',
        'a &&= 1',
        'a += 1',
        'a[1] = 2',
        'a.b=1',
        'a&.b=1',
        'a = 1 and b',
        'a and return',
        'a or next',
        'a in b',
        '1..2',
        '1...2'
      ].each do |left|
        assert_source "#{left} and c"
        assert_source "#{left} or c"
      end

      %w[return break next].each do |right|
        assert_source "a and #{right}"
        assert_source "a or #{right}"
      end

      # Prism rejects these, as they have no value
      %i[return break next].each do |type|
        it "unparses #{type} on the left of and" do
          expect(described_class.unparse(s(:and, s(type), s(:self)))).to eql("#{type} and self")
        end
      end

      assert_source 'a and b in c'
      assert_source 'a || b and c'
      assert_source "if a..b and c\nend"
      assert_source "if a...b or c\nend"
    end

    describe 'and / or with operands their operator can have' do
      assert_source 'a && b'
      assert_source 'a || b'
      assert_source 'a && b && c'
      assert_source 'a || b || c'
      assert_source 'a && b || c'
      assert_source 'a.b == 1 && c'
      assert_source 'a && (b = 1)'
      assert_source "def self.a=(b)\nend && c"
    end

    describe 'rescue modifier that takes a statement, as it follows a command' do
      ['a = ', 'A = ', 'a::A = ', '@a = ', 'a ||= ', 'a &&= ', 'a += ', 'a[1] = ', 'a.b=',
       'a = b = '].each do |target|
        assert_source "#{target}foo 1 rescue c => d"
      end

      [
        'foo 1, 2',
        'foo a: 1',
        'foo(1).bar 2',
        'foo&.bar 1',
        'super 1, 2',
        'yield 1, 2',
        "foo 1 do\nend",
        "foo 1 do |b, c|\n  b\nend",
        "foo 1 do\n  b\nrescue\n  c\nend",
        "super 1 do\nend",
        "foo 1 do\nend.bar",
        "foo {\n}.bar 1"
      ].each do |command|
        assert_source "a = #{command} rescue c => d"
      end

      ['a in b', 'return 1', 'break 1', 'next 1', 'b and return', 'b or c in d', 'b = c => d'].each do |handler|
        assert_source "a = foo 1 rescue #{handler}"
      end

      assert_source <<~RUBY
        a = foo 1 do # first
          b # second
        end rescue c => d # third
      RUBY

      ['b', 'return', 'b && c', 'b = 1'].each do |handler|
        assert_source "a = foo(1) rescue #{handler}"
      end
    end

    describe 'rescue modifier after an assignment' do
      assert_source 'a = b = c ||= foo(1) rescue d rescue e'
      assert_source 'a = [1, 2]'
      assert_source 'a = 1, 2 rescue 3'
      assert_source 'a = [1] rescue 2'
    end

    # Prism 1 cannot parse these, or parses them as something else
    describe 'rescue modifier that only some parsers read correctly' do
      def assert_unparses(node, expected)
        expect(Unparser.unparse(node)).to eql(expected)
      end

      def rescued(body, handler)
        s(:rescue, body, s(:resbody, nil, nil, handler), nil)
      end

      def masgn(*source)
        s(:masgn, s(:mlhs, s(:lvasgn, :b), s(:lvasgn, :c)), *source)
      end

      let(:command) { s(:send, nil, :foo, s(:int, 1)) }
      let(:foo)     { s(:send, nil, :foo) }

      it 'writes a multiple assignment in the modifier' do
        assert_unparses(s(:lvasgn, :a, rescued(command, masgn(s(:self)))), 'a = foo 1 rescue (b, c) = self')
      end

      it 'writes a command before a modifier with a modifier in it' do
        handler = s(:lvasgn, :d, rescued(command, masgn(s(:self))))

        assert_unparses(s(:lvasgn, :a, rescued(command, handler)),
                        'a = foo 1 rescue d = foo 1 rescue (b, c) = self')
      end

      it 'writes a command in an assignment before the modifier' do
        {
          s(:lvasgn, :a)                  => 'a = ',
          s(:casgn, nil, :A)              => 'A = ',
          s(:indexasgn, foo, s(:int, 1))  => 'foo[1] = ',
          s(:send, foo, :a=)              => 'foo.a=',
          s(:csend, foo, :a=)             => 'foo&.a=',
          s(:or_asgn, s(:lvasgn, :a))     => 'a ||= ',
          s(:op_asgn, s(:lvasgn, :a), :+) => 'a += ',
          masgn                           => '(b, c) = '
        }.each do |target, expected|
          inner = s(:lvasgn, :d, rescued(command, foo))

          assert_unparses(rescued(target << command, s(:self)), "#{expected}foo 1 rescue self")
          assert_unparses(rescued(target << inner, s(:self)), "#{expected}d = foo 1 rescue foo rescue self")
        end
      end

      it 'keeps what cannot be a command' do
        assert_unparses(rescued(masgn(foo), s(:self)), '(b, c) = foo rescue self')
        assert_unparses(rescued(masgn(s(:send, command, :bar)), s(:self)), '(b, c) = foo(1).bar rescue self')
        assert_unparses(rescued(masgn(s(:send, foo, :+, foo)), s(:self)), '(b, c) = foo + foo rescue self')
        assert_unparses(rescued(masgn(s(:array, foo)), s(:self)), '(b, c) = [foo] rescue self')
        assert_unparses(rescued(masgn(s(:super)), s(:self)), '(b, c) = super() rescue self')
        assert_unparses(rescued(masgn(s(:yield)), s(:self)), '(b, c) = yield rescue self')
        assert_unparses(rescued(masgn(s(:block, s(:lambda), s(:args), nil)), s(:self)),
                        "(b, c) = ->() {\n} rescue self")
      end

      it 'writes an endless method for a negated modifier' do
        negated = s(:send, rescued(foo, s(:self)), :!)

        assert_unparses(s(:def, :a, s(:args), negated), 'def a = not foo rescue self')
        assert_unparses(s(:def, :a, s(:args), s(:send, negated, :!)), 'def a = not not foo rescue self')
        assert_unparses(s(:defs, s(:self), :a, s(:args, s(:arg, :b)), negated),
                        'def self.a(b) = not foo rescue self')
      end
    end

    # A line that ends in `..` reads as an endless range that goes on
    describe 'lines that end like an endless range' do
      assert_source "# wait..\nbar"
      assert_source "a = 1..\n# eof"
      assert_source "if (a..;)\n  b\nend"
    end

    describe 'empty begin' do
      assert_source "begin\n\nend"
    end

    describe 'op assign' do
      ['|=', '||=', '&=', '&&=', '+=', '-=', '*=', '/=', '**=', '%='].each do |op|
        assert_source "self.foo #{op} bar"
        assert_source "foo[key] #{op} bar"
        assert_source "a #{op} (true; false)"
      end
    end

    describe 'element assignment' do
      %w[+ - * / % & | || &&].each do |operator|
        assert_source "foo[index] #{operator}= 2"
        assert_source "foo[] #{operator}= 2"
      end
    end

    describe 'binary operator methods' do
      %w[+ - * / & | << >> == === != <= < <=> > >= =~ !~ ^ **].each do |operator|
        assert_source "(-1) #{operator} 2"
        assert_source "(-1.2) #{operator} 2"
        assert_source "left.#{operator}(*foo)"
        assert_source "left.#{operator}(a, b)"
        assert_source "self #{operator} b"
        assert_source "a #{operator} b"
        assert_source "(a #{operator} b).foo"
      end

      assert_source 'left / right'
    end

    assert_source <<~RUBY
      # comment before
      a_line_of_code
    RUBY

    assert_source <<~RUBY
      a_line_of_code # comment after
    RUBY

    assert_source <<~RUBY
      nested {
        # first
        # second
        something # comment
      } # another
      # last
    RUBY

    assert_generates <<~RUBY, <<~RUBY
      foo if bar
      # comment
    RUBY
      if bar
        foo
      end
      # comment
    RUBY

    assert_source <<~RUBY
      def noop
        # do nothing
      end
    RUBY

    assert_source <<~RUBY
      =begin
        block comment
      =end
      nested {
      =begin
      another block comment
      =end
        something
      }
      =begin
      last block comment
      =end
    RUBY

    assert_generates(<<~RUBY, <<~RUBY)
      1 + # first
        2 # second
    RUBY
      1 + 2 # first # second
    RUBY

    assert_generates(<<~RUBY, <<~RUBY)
      1 +
        # first
        2 # second
    RUBY
      1 + 2 # first # second
    RUBY

    assert_generates(<<~RUBY, <<~RUBY)
      1 +
      =begin
        block comment
      =end
        2
    RUBY
      1 + 2
      =begin
        block comment
      =end
    RUBY

    assert_generates(<<~RUBY, <<~RUBY)
      true ? "true" : ()
    RUBY
      if true
        "true"
      else
        ()
      end
    RUBY

    assert_generates(<<~RUBY, <<~RUBY)
      true ? () : "false"
    RUBY
      if true
        ()
      else
        "false"
      end
    RUBY

    assert_source(<<~RUBY)
      if true
        "true"
      else
        ()
      end
    RUBY

    assert_source(<<~RUBY)
      if true
        ()
      else
        "false"
      end
    RUBY

    assert_source(<<~RUBY)
      def foo(bar)
        bar()
      end
    RUBY

    assert_source(<<~RUBY)
      foo { |bar|
        bar()
      }
    RUBY

    # Test Symbol#inspect Ruby bug: https://bugs.ruby-lang.org/issues/18905
    assert_source(':"@="')
    assert_source(':"$$$$="')
    assert_source(':"8 >="')
  end

  describe 'corpus' do
    let(:version_excludes) do
      excludes = []

      if RUBY_VERSION >= '3.4.'
        excludes.push('test/corpus/literal/before/34.rb')
      end

      if RUBY_VERSION < '4.0.'
        excludes.push('test/corpus/semantic/since/40.rb')
      end

      # Only Ruby 4.1 and later can parse it
      if RUBY_VERSION < '4.1.'
        excludes.push('test/corpus/semantic/since/41.rb')
      end

      excludes.flat_map { |file| ['--ignore', file] }
    end

    # The corpus has binary strings, so the report of a failure is kept
    # ASCII: mutant cannot report a killed mutation whose output is not.
    def expect_corpus_passes(arguments)
      output   = StringIO.new
      original = $stdout
      $stdout  = output
      status   = Unparser::CLI.run(arguments + version_excludes)
    ensure
      $stdout = original
      expect(status).to be(0), output.string.lines.grep_v(/\ASuccess: /).join.dump
    end

    it 'passes the literal corpus' do
      expect_corpus_passes(%w[test/corpus/literal --literal])
    end

    it 'passes the semantic corpus' do
      expect_corpus_passes(%w[test/corpus/semantic])
    end
  end
end
