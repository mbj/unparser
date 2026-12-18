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
    generated, locations = described_class.unparse_with_locations(s(:begin, s(:def, :f, args, nil), s(:def, :g, args, nil)))

    expect(generated).to eql("def f\nend\n\ndef g\nend\n")
    expect(locations.for_node(args).map(&:expression)).to eql([nil, nil])
  end

  it 'locates the nodes of a subclass of Parser::AST::Node' do
    node_class = Class.new(Parser::AST::Node)
    node = node_class.new(:send, [nil, :foo, node_class.new(:int, [1])])
    _generated, locations = described_class.unparse_with_locations(node)

    expect(only(locations.for_node(node)).selector.source).to eql('foo')
    expect(only(locations.for_node(node.children.last)).expression.source).to eql('1')
  end

  it 'locates a node used at more than one place at each of them' do
    node = Unparser.parse('foo')
    generated, locations = described_class.unparse_with_locations(s(:begin, node, node))

    expect(generated).to eql("foo\nfoo\n")
    expect(locations.for_node(node).map { |location| location.expression.to_range }).to eql([0...3, 4...7])
    expect(locations.token_pairs(node).map { |pairs| pairs.fetch(:selector).last.to_range }).to eql([0...3, 4...7])
  end

  it 'maps the tokens of a call' do
    node, generated, locations = unparse('foo.bar(1)')
    location = only(locations.for_node(node))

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
    ast = Unparser.parse_ast("foo # comment\n")
    generated, locations = described_class.unparse_with_locations(ast.node, comments: ast.comments)

    expect(generated).to eql('foo # comment')
    expect(only(locations.for_node(ast.node)).expression.source).to eql('foo')
  end

  it 'forwards the explicit encoding' do
    node = s(:str, 'a')
    generated, = described_class.unparse_with_locations(node, explicit_encoding: Encoding::BINARY)

    expect(generated).to eql(Unparser.unparse(node, explicit_encoding: Encoding::BINARY))
    expect(generated).not_to eql(Unparser.unparse(node))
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

      expect(generated).to eql(Unparser.unparse(node))
      expect(locations.index).to eql({})
    end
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
    node = s(:send, nil, 'a')
    generated, locations = described_class.unparse_with_locations(node)

    expect(generated).to eql('a')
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
      expect(locations.token_pairs(node)).to be(Unparser.const_get(:EMPTY_ARRAY))
    end

    it 'has no pairs for a node without a generated location' do
      node = Unparser.parse('a')
      _generated, locations = described_class.unparse_with_locations(Unparser.parse('b'))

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

    (Dir.glob('test/corpus/**/*.rb') - excludes).each do |path|
      it "locates every node of #{path}" do
        source = File.read(path)
        ast = Unparser.parse_ast(source)
        generated, locations = described_class.unparse_ast_with_locations(ast)
        next unless ast.node

        expect(generated.eql?(Unparser.unparse_ast(ast))).to be(true), "output differs for #{path}"

        nodes(ast.node) do |node|
          location, *rest = locations.for_node(node)

          expect(location).not_to be(nil), "no location for #{node.type} in #{path}"
          expect(rest).to be_empty, "#{node.type} located more than once in #{path}"

          # A token the node does not have is nil
          location.to_hash.values.compact.each do |range|
            expect(range.source_buffer.source.eql?(generated)).to be(true), "#{node.type} outside output in #{path}"
          end

          only(locations.token_pairs(node)).each do |name, (original, generated_range)|
            expect(original.source_buffer.source.eql?(source)).to be(true), "#{node.type} #{name} not in #{path}"
            expect(generated_range.source_buffer.source.eql?(generated)).to be(true), "#{node.type} #{name} outside output"
          end
        end
      end
    end
  end
end
