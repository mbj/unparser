# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Unparser, '.unparse_with_locations' do
  def unparse(source)
    node = Unparser.parse(source)
    generated, locations = described_class.unparse_with_locations(node)
    [node, generated, locations]
  end

  # Most nodes have exactly one location, and one hash of token pairs
  def only(items)
    expect(items.length).to be(1)
    items.first
  end

  it 'returns an empty string and no locations for nil' do
    generated, locations = described_class.unparse_with_locations(nil)

    expect(generated).to eql('')
    expect(locations.index).to eql({})
  end

  it 'is frozen, index and locations included' do
    node, _generated, locations = unparse('foo')

    expect(locations).to be_frozen
    expect(locations.index).to be_frozen
    expect(locations.for_node(node)).to be_frozen
  end

  it 'orders the locations of a node used at more than one place as written' do
    node = s(:send, nil, :a)
    generated, locations = described_class.unparse_with_locations(s(:while_post, node, s(:kwbegin, node)))

    expect(generated).to eql("begin\n  a\nend while a")
    expect(locations.for_node(node).map { |location| location.expression.to_range }).to eql([8...9, 20...21])
  end

  it 'keeps the locations of a node without an expression used at more than one place' do
    args = s(:args)
    generated, locations = described_class.unparse_with_locations(s(:begin, s(:def, :f, args, nil),
                                                                    s(:def, :g, args, nil)))

    expect(generated).to eql("def f\nend\n\ndef g\nend\n")
    expect(locations.for_node(args).map(&:expression)).to eql([nil, nil])
  end

  it 'puts a location without an expression after those with one' do
    args = s(:args)
    generated, locations = described_class.unparse_with_locations(
      s(:begin, s(:def, :f, args, nil), s(:block, s(:lambda), args, nil))
    )

    expect(generated).to eql("def f\nend\n->() {\n}\n")
    expect(locations.for_node(args).map { |location| location.expression&.to_range }).to eql([12...14, nil])
  end

  it 'parses the source again in its explicit encoding' do
    ast = described_class.parse_ast(%(# encoding: binary\nfoo("\\xFF", 1)\n))
    generated, locations = described_class.unparse_with_locations(ast.node,
                                                                  explicit_encoding: ast.explicit_encoding)
    location = only(locations.for_node(ast.node))

    expect(generated).to eql('foo("\\xFF", 1)')
    expect(location.selector.to_range).to eql(0...3)
    expect(location.expression.source_buffer.source).to eql(generated)
    expect(only(locations.for_node(ast.node.children.fetch(2))).expression.source).to eql('"\\xFF"')
    expect(only(locations.for_node(ast.node.children.last)).expression.source).to eql('1')
  end

  it 'counts positions in the generated source when the parser reads it as bytes' do
    ast = described_class.parse_ast("# \u00E9\u00E9\nfoo(bar)\n")
    generated, locations = described_class.unparse_with_locations(
      ast.node,
      comments:          ast.comments,
      explicit_encoding: Encoding::BINARY
    )
    location = only(locations.for_node(ast.node.children.last))

    expect(generated).to eql("# \u00E9\u00E9\nfoo(bar)")
    expect(location.expression.to_range).to eql(9...12)
    expect(location.expression.source).to eql('bar')
    expect(location.expression.source_buffer.source).to eql(generated)
  end

  it 'counts positions in the generated source when the parser reads it in another encoding' do
    ast = described_class.parse_ast("# encoding: iso-8859-1\n# \xE9\xE9\nfoo(bar)\n".b)
    generated, locations = described_class.unparse_with_locations(
      ast.node,
      comments:          ast.comments,
      explicit_encoding: ast.explicit_encoding
    )

    expect(generated).to eql("# encoding: iso-8859-1\n# \u00E9\u00E9\nfoo(bar)")
    expect(only(locations.for_node(ast.node)).expression.to_range).to eql(28...36)
    expect(only(locations.for_node(ast.node.children.last)).expression.to_range).to eql(32...35)
  end

  it 'locates the nodes of source whose first line is not ASCII' do
    node, generated, locations = unparse("p 'é'")

    expect(generated).to eql('p("é")')
    expect(only(locations.for_node(node.children.last)).expression.to_range).to eql(2...5)
  end

  it 'counts positions in the generated source with each \r\n read as \n, as the parser does' do
    node = s(:begin, s(:xstr, s(:str, "a\r\n"), s(:str, "b\r\n"), s(:str, "c\r\n"), s(:str, 'd')),
             s(:send, nil, :fé), s(:send, nil, :foo))
    generated, locations = described_class.unparse_with_locations(node)
    location = only(locations.for_node(node.children.last))

    expect(generated).to eql("`a\r\nb\r\nc\r\nd`\nfé\nfoo\n")
    expect(location.expression.source_buffer.source).to eql("`a\nb\nc\nd`\nfé\nfoo\n")
    expect(location.expression.to_range).to eql(13...16)
    expect(location.expression.source).to eql('foo')
    expect(only(locations.for_node(node.children.fetch(1))).expression.to_range).to eql(10...12)
  end

  it 'counts positions in the generated source when only its comments give it an encoding' do
    ast = described_class.parse_ast("# encoding: iso-8859-1\n# \xE9\xE9\nfoo(bar)\n".b)
    generated, locations = described_class.unparse_with_locations(ast.node, comments: ast.comments)

    expect(generated).to eql("# encoding: iso-8859-1\n# \u00E9\u00E9\nfoo(bar)")
    expect(only(locations.for_node(ast.node.children.last)).expression.to_range).to eql(32...35)
  end

  it 'has no locations in an explicit encoding the parsed source does not convert back to' do
    ast = described_class.parse_ast("# \u00E9\nfoo(bar)\n")
    generated, locations = described_class.unparse_with_locations(
      ast.node,
      comments:          ast.comments,
      explicit_encoding: Encoding::UTF8_MAC
    )

    expect(generated).to eql("# \u00E9\nfoo(bar)")
    expect(locations.index).to eql({})
  end

  it 'has no locations for source whose magic comment names an unknown encoding' do
    buffer = Parser::Source::Buffer.new('(string)')
    buffer.raw_source = '# encoding: bogus'
    comment = Parser::Source::Comment.new(Parser::Source::Range.new(buffer, 0, 17))
    node    = described_class.parse("#{' ' * 17}\nfoo")
    generated, locations = described_class.unparse_with_locations(node, comments: [comment])

    expect(generated).to eql("# encoding: bogus\nfoo")
    expect(locations.index).to eql({})
  end

  it 'counts positions after a byte order mark, which gives the encoding instead of a comment' do
    ast = described_class.parse_ast("\uFEFF# encoding: binary\nfoo(\"\u00E9\", bar)\n")
    generated, locations = described_class.unparse_ast_with_locations(ast)

    expect(generated).to eql("\uFEFF# encoding: binary\nfoo(\"\u00E9\", bar)")

    location, = locations.for_node(ast.node.children.last)

    expect(location.selector.source).to eql('bar')
    expect(generated[location.selector.begin_pos...location.selector.end_pos]).to eql('bar')
  end

  it 'has no locations in an explicit encoding that is not ASCII compatible' do
    node = s(:send, nil, :a)
    generated, locations = described_class.unparse_with_locations(node, explicit_encoding: Encoding::UTF_16LE)

    expect(generated).to eql('a')
    expect(locations.index).to eql({})
  end

  it 'locates the nodes of a subclass of Parser::AST::Node' do
    node_class = Class.new(Parser::AST::Node)
    node = node_class.new(:send, [nil, :foo, node_class.new(:int, [1])])
    _generated, locations = described_class.unparse_with_locations(node)

    expect(only(locations.for_node(node)).selector.source).to eql('foo')
    expect(only(locations.for_node(node.children.last)).expression.source).to eql('1')
  end

  it 'locates a node used at more than one place at each of them' do
    node = described_class.parse('foo')
    generated, locations = described_class.unparse_with_locations(s(:begin, node, node))

    expect(generated).to eql("foo\nfoo\n")
    expect(locations.for_node(node).map { |location| location.expression.to_range }).to eql([0...3, 4...7])
    expect(locations.token_pairs(node).map do |pairs|
 pairs.fetch(:selector).last.to_range
    end).to eql([0...3, 4...7])
  end

  it 'maps the tokens of a call' do
    node, generated, locations = unparse('foo.bar(1)')
    location = only(locations.for_node(node))

    expect(location).to be_frozen
    expect(location.expression.source_buffer.name).to eql('(string)')
    expect(location.expression.source_buffer.source).to eql(generated)
    expect(location.expression.source).to eql('foo.bar(1)')
    expect(location.dot.source).to eql('.')
    expect(location.selector.source).to eql('bar')
    expect(location.begin.source).to eql('(')
    expect(location.end.source).to eql(')')
    expect(only(locations.for_node(node.children.first)).expression.source).to eql('foo')
    expect(only(locations.for_node(node.children.last)).expression.source).to eql('1')
  end

  it 'maps the tokens of a block' do
    node, _generated, locations = unparse('foo { |x| x }')
    location = only(locations.for_node(node))

    expect(location.begin.source).to eql('{')
    expect(location.end.source).to eql('}')
    expect(only(locations.for_node(node.children.fetch(1))).expression.source).to eql('|x|')
  end

  it 'maps the tokens of a def as it was generated' do
    node, generated, locations = unparse('def foo(a) = a + 1')
    location = only(locations.for_node(node))

    expect(generated).to eql("def foo(a)\n  a + 1\nend")
    expect(location.keyword.source).to eql('def')
    expect(location.name.source).to eql('foo')
    expect(location.end.source).to eql('end')
    expect(only(locations.for_node(node.children.last)).selector.source).to eql('+')
  end

  it 'matches nodes by identity, not by equality' do
    _node, _generated, locations = unparse('foo')

    expect(locations.for_node(s(:send, nil, :foo))).to eql([])
  end

  it 'forwards comments' do
    ast = described_class.parse_ast("foo # comment\n")
    generated, locations = described_class.unparse_with_locations(ast.node, comments: ast.comments)

    expect(generated).to eql('foo # comment')
    expect(only(locations.for_node(ast.node)).expression.source).to eql('foo')
  end

  it 'forwards the explicit encoding' do
    node = s(:str, 'a')
    generated, = described_class.unparse_with_locations(node, explicit_encoding: Encoding::BINARY)

    expect(generated).to eql(described_class.unparse(node, explicit_encoding: Encoding::BINARY))
    expect(generated).not_to eql(described_class.unparse(node))
  end

  it 'locates a static local variable' do
    node = s(:send, s(:lvar, :a), :-, s(:int, 1))
    generated, locations = described_class.unparse_with_locations(node, static_local_variables: Set[:a])

    expect(generated).to eql('a - 1')
    expect(only(locations.for_node(node)).selector.source).to eql('-')
    expect(only(locations.for_node(node.children.first)).expression.source).to eql('a')
  end

  it 'locates every static local variable' do
    node = s(:send, s(:lvar, :a), :+, s(:lvar, :b))
    generated, locations = described_class.unparse_with_locations(node, static_local_variables: Set[:a, :b])

    expect(generated).to eql('a + b')
    expect(only(locations.for_node(node.children.first)).expression.source).to eql('a')
    expect(only(locations.for_node(node.children.last)).expression.source).to eql('b')
  end

  it 'locates a numbered parameter passed as a static local variable' do
    %i[_1 _9].each do |name|
      node = s(:send, nil, :foo, s(:lvar, name))
      generated, locations = described_class.unparse_with_locations(node, static_local_variables: Set[:a, name])
      location = only(locations.for_node(node))

      expect(generated).to eql("foo(#{name})")
      expect(location.expression.to_range).to eql(0...7)
      expect(location.expression.source_buffer.source).to eql(generated)
      expect(only(locations.for_node(node.children.last)).expression.to_range).to eql(4...6)
    end
  end

  it 'locates every statement of a block body with a numbered parameter' do
    node = s(:begin, s(:lvar, :_1), s(:send, nil, :foo))
    generated, locations = described_class.unparse_with_locations(node, static_local_variables: Set[:_1])

    expect(generated).to eql("_1\nfoo\n")
    expect(only(locations.for_node(node)).expression.source).to eql("_1\nfoo")
    expect(only(locations.for_node(node.children.last)).expression.source).to eql('foo')
  end

  it 'locates a numbered parameter next to a heredoc' do
    node = described_class.parse("proc { foo(_1, <<~A) }\n  a\n  b\nA\n").children.last
    _generated, locations = described_class.unparse_with_locations(node, static_local_variables: Set[:_1])

    expect(only(locations.for_node(node.children.fetch(2))).expression.source).to eql('_1')
  end

  it 'locates a numbered parameter in source with an explicit encoding' do
    node = s(:send, nil, :foo, s(:str, "\xFF".b), s(:lvar, :_1))
    generated, locations = described_class.unparse_with_locations(
      node,
      explicit_encoding:      Encoding::BINARY,
      static_local_variables: Set[:_1]
    )

    expect(generated).to eql('foo("\\xFF", _1)')
    expect(only(locations.for_node(node.children.last)).expression.to_range).to eql(12...14)
  end

  it 'has no locations for nil with a numbered parameter as a static local variable' do
    _generated, locations = described_class.unparse_with_locations(nil, static_local_variables: Set[:_1])

    expect(locations.index).to eql({})
  end

  it 'has no locations for source that does not parse with a numbered parameter as a static local variable' do
    node = s(:send, nil, :foo, s(:forwarded_args))
    _generated, locations = described_class.unparse_with_locations(node, static_local_variables: Set[:_1])

    expect(locations.index).to eql({})
  end

  # BEGIN is only allowed outside of a block
  it 'parses the source again in a block only for a numbered parameter' do
    locate = lambda do |name|
      node = s(:preexe, s(:lvar, name))
      _generated, locations = described_class.unparse_with_locations(node, static_local_variables: Set[name])
      locations.for_node(node)
    end

    expect(locate.call(:_1)).to eql([])

    %i[a a_1 _10 _0].each do |name| # rubocop:disable Naming/VariableNumber
      expect(only(locate.call(name)).keyword.source).to eql('BEGIN')
    end
  end

  it 'locates the nodes after a byte order mark with a numbered parameter as a static local variable' do
    ast = described_class.parse_ast("\uFEFF# encoding: utf-8\nfoo(bar)\n", static_local_variables: Set[:_1])
    generated, locations = described_class.unparse_ast_with_locations(ast)

    expect(generated).to eql("\uFEFF# encoding: utf-8\nfoo(bar)")
    expect(only(locations.for_node(ast.node.children.last)).expression.source).to eql('bar')
  end

  it 'locates the parent of a node that differs' do
    node = s(:send, nil, :foo, s(:float, 1))
    generated, locations = described_class.unparse_with_locations(node)

    expect(generated).to eql('foo(1)')
    expect(only(locations.for_node(node)).selector.source).to eql('foo')
    expect(locations.for_node(node.children.last)).to eql([])
  end

  it 'has no locations for source that does not parse on its own' do
    [
      s(:str, "\xFF".b),
      s(:xstr, s(:str, (+"\xFF").force_encoding(Encoding::UTF_8))),
      s(:send, nil, :foo, s(:forwarded_args))
    ].each do |node|
      generated, locations = described_class.unparse_with_locations(node)

      expect(generated).to eql(described_class.unparse(node))
      expect(locations.index).to eql({})
    end
  end

  it 'has no locations for source invalid in its encoding, even where its explicit encoding parses it' do
    node = s(:xstr, s(:str, (+"\xFF").force_encoding(Encoding::UTF_8)))
    generated, locations = described_class.unparse_with_locations(node, explicit_encoding: Encoding::BINARY)

    expect(generated).to eql(described_class.unparse(node, explicit_encoding: Encoding::BINARY))
    expect(locations.index).to eql({})
  end

  it 'leaves out a node whose type differs' do
    node = s(:float, 1)
    generated, locations = described_class.unparse_with_locations(node)

    expect(generated).to eql('1')
    expect(locations.for_node(node)).to eql([])
  end

  it 'leaves out a node with a child node where the parsed one has nil' do
    node = s(:rescue, s(:send, nil, :bar), s(:resbody, nil, nil, s(:send, nil, :baz)), s(:nil))
    generated, locations = described_class.unparse_with_locations(node)

    expect(generated).to eql('bar rescue baz')
    expect(locations.for_node(node)).to eql([])
  end

  it 'leaves out a node whose children differ in number' do
    node = s(:str, 'a', 'b')
    generated, locations = described_class.unparse_with_locations(node)

    expect(generated).to eql('"a"')
    expect(locations.for_node(node)).to eql([])
  end

  it 'leaves out a node whose child values differ' do
    node = s(:ivar, '@a')
    generated, locations = described_class.unparse_with_locations(node)

    expect(generated).to eql('@a')
    expect(locations.for_node(node)).to eql([])
  end

  describe '#token_pairs' do
    def texts(pairs)
      pairs.transform_values { |original, generated| [original.source, generated.source] }
    end

    it 'pairs the tokens of a call written as it was parsed' do
      node, _generated, locations = unparse('a&.b(1)')

      expect(texts(only(locations.token_pairs(node)))).to eql(
        dot:        %w[&. &.],
        selector:   %w[b b],
        begin:      %w[( (],
        end:        %w[) )],
        expression: %w[a&.b(1) a&.b(1)]
      )
    end

    it 'pairs tokens by role when their text changes' do
      node, _generated, locations = unparse('foo do |x| x end')

      expect(texts(only(locations.token_pairs(node)))).to eql(
        begin:      %w[do {],
        end:        %w[end }],
        expression: ['foo do |x| x end', "foo { |x|\n  x\n}"]
      )
    end

    it 'leaves out a token on only one side' do
      node, _generated, locations = unparse('def foo(a) = a + 1')
      pairs = only(locations.token_pairs(node))

      expect(pairs.keys).to eql(%i[keyword name expression])
      expect(pairs.fetch(:name).map(&:source)).to eql(%w[foo foo])
    end

    it 'returns frozen pairs' do
      node, _generated, locations = unparse('foo')
      pairs = locations.token_pairs(node)

      expect(pairs).to be_frozen
      expect(only(pairs)).to be_frozen
      expect(only(pairs).fetch(:selector)).to be_frozen
    end

    it 'has no pairs for a node built by hand' do
      node = s(:send, nil, :foo)
      _generated, locations = described_class.unparse_with_locations(node)

      only(locations.for_node(node))
      expect(locations.token_pairs(node)).to be(described_class.const_get(:EMPTY_ARRAY))
    end

    it 'has no pairs for a node without a generated location' do
      node = described_class.parse('a')
      _generated, locations = described_class.unparse_with_locations(described_class.parse('b'))

      expect(locations.token_pairs(node)).to eql([])
    end
  end

  describe 'on the test corpus' do
    def nodes(node, &block)
      yield node
      node.children.grep(Parser::AST::Node).each { |child| nodes(child, &block) }
    end

    excludes = []
    excludes << 'test/corpus/literal/before/34.rb' if RUBY_VERSION >= '3.4.'
    excludes << 'test/corpus/semantic/since/40.rb' if RUBY_VERSION < '4.0.'
    excludes << 'test/corpus/semantic/since/41.rb' if RUBY_VERSION < '4.1.'

    (Dir.glob('test/corpus/**/*.rb') - excludes).each do |path|
      it "locates every node of #{path}" do
        source = File.read(path)
        ast = described_class.parse_ast(source)
        generated, locations = described_class.unparse_ast_with_locations(ast)
        next unless ast.node

        # As the parser read it, which converts it from the encoding of a comment
        parsed = ast.node.location.expression.source_buffer.source

        expect(generated.eql?(described_class.unparse_ast(ast))).to be(true), "output differs for #{path}"

        nodes(ast.node) do |node|
          location, *rest = locations.for_node(node)

          expect(location).not_to be_nil, "no location for #{node.type} in #{path}"
          expect(rest).to be_empty, "#{node.type} located more than once in #{path}"

          # A token the node does not have is nil
          location.to_hash.values.compact.each do |range|
            expect(range.source_buffer.source.eql?(generated)).to be(true),
                                                                  "#{node.type} outside output in #{path}"
          end

          only(locations.token_pairs(node)).each do |name, (original, generated_range)|
            expect(original.source_buffer.source.eql?(parsed)).to be(true), "#{node.type} #{name} not in #{path}"
            expect(generated_range.source_buffer.source.eql?(generated)).to be(true),
                                                                            "#{node.type} #{name} outside output"
          end
        end
      end
    end
  end
end
