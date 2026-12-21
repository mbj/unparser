# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Unparser, '.unparse_with_source_map' do
  def unparse(source, **options)
    node = Unparser.parse(source)
    generated, source_map = described_class.unparse_with_source_map(node, **options)
    [node, generated, source_map]
  end

  def texts(generated, source_map, node)
    source_map.for_node(node).map { |entry| generated[entry.generated_range] }
  end

  def find(node, type)
    return node if node.type.equal?(type)

    node.children.grep(Parser::AST::Node).each do |child|
      found = find(child, type)
      return found if found
    end

    nil
  end

  it 'returns an empty string and source map for nil' do
    generated, source_map = described_class.unparse_with_source_map(nil)

    expect(generated).to eql('')
    expect(source_map.entries).to eql([])
  end

  it 'maps the root and child nodes, each once' do
    node, generated, source_map = unparse('foo(1, bar)')

    expect(generated).to eql('foo(1, bar)')
    expect(texts(generated, source_map, node)).to eql(['foo(1, bar)'])
    expect(texts(generated, source_map, node.children.fetch(2))).to eql(['1'])
    expect(texts(generated, source_map, node.children.fetch(3))).to eql(['bar'])
  end

  it 'leaves out the indentation of a body' do
    node, generated, source_map = unparse("def foo\n  42\nend")

    expect(texts(generated, source_map, node.children.last)).to eql(['42'])
  end

  it 'maps an empty body' do
    ["def x\n  ()\nend", "if a\n  ()\nend", '-> { () }'].each do |source|
      node, generated, source_map = unparse(source)

      expect(texts(generated, source_map, find(node, :begin))).to eql(['()']), source
    end
  end

  it 'leaves out the final newline of a root begin' do
    node, generated, source_map = unparse("x = 1\ny = 2")

    expect(texts(generated, source_map, node)).to eql(["x = 1\ny = 2"])
  end

  it 'leaves out comments' do
    ast = described_class.parse_ast("# leading\nfoo # trailing\nbar")
    generated, source_map = described_class.unparse_ast_with_source_map(ast)

    expect(texts(generated, source_map, ast.node.children.first)).to eql(['foo'])
    expect(texts(generated, source_map, ast.node.children.last)).to eql(['bar'])
  end

  it 'maps the nodes inside an interpolation' do
    node, generated, source_map = unparse('"a#{b + 1}c"')
    interpolation = node.children.fetch(1)

    expect(texts(generated, source_map, node.children.first)).to eql(['a'])
    expect(texts(generated, source_map, interpolation)).to eql(['#{b + 1}'])
    expect(texts(generated, source_map, interpolation.children.first)).to eql(['b + 1'])
  end

  it 'maps a heredoc to its opening and its body' do
    node, generated, source_map = unparse("foo(<<~DOC, 1)\n  \#{x}\n  \\\\d\n  b\nDOC\nbar")
    dstr = node.children.first.children.fetch(2)

    expect(texts(generated, source_map, dstr)).to eql(['<<-HEREDOC', "\#{x}\n\\\\d\nb\nHEREDOC"])
    expect(texts(generated, source_map, find(dstr, :send))).to eql(['x'])
    expect(texts(generated, source_map, node.children.last)).to eql(['bar'])
  end

  it 'maps a root heredoc to its opening and its body' do
    node, generated, source_map = unparse("<<~DOC\n  \#{x}\n  \\\\d\n  b\nDOC\n")

    expect(texts(generated, source_map, node)).to eql(['<<-HEREDOC', "\#{x}\n\\\\d\nb\nHEREDOC"])
  end

  it 'leaves the heredoc bodies out of the root node' do
    node, generated, source_map = unparse("foo(<<~DOC, 1)\n  \#{x}\n  \\\\d\n  b\nDOC\n")

    expect(texts(generated, source_map, node)).to eql(['foo(<<-HEREDOC, 1)'])
  end

  it 'maps the call of a block to one entry' do
    node, generated, source_map = unparse('a.foo(1) { x }')

    expect(texts(generated, source_map, node.children.first)).to eql(['a.foo(1)'])
  end

  it 'maps the call of a block without arguments to one entry' do
    node, generated, source_map = unparse('foo { x }')

    expect(texts(generated, source_map, node.children.first)).to eql(['foo'])
  end

  it 'maps the left side of a binary operator to one entry' do
    node, generated, source_map = unparse('a && b')

    expect(texts(generated, source_map, node.children.first)).to eql(['a'])
  end

  it 'keeps the newline at the end of a string' do
    node, generated, source_map = unparse('foo("a\\nb\\n#{x}\\n")')
    dstr = node.children.fetch(2)

    expect(texts(generated, source_map, dstr.children.first)).to eql(['a\\nb\\n'])
    expect(texts(generated, source_map, dstr.children.last)).to eql(['\\n'])
  end

  it 'keeps the newline at the end of a string in a heredoc' do
    node, generated, source_map = unparse("foo(<<~DOC)\n  \#{x}\n  \\\\d\n  b\n\n  c\nDOC\n")
    strs = node.children.fetch(2).children.drop(1)

    expect(strs.map do |str|
 texts(generated, source_map, str)
    end).to eql([["\n"], ["\\\\d\n"], ["b\n"], ["\n"], ["c\n"]])
  end

  it 'puts a heredoc body inside a sibling that spans its line break' do
    node, generated, source_map = unparse("foo(<<~DOC, bar do\n  \#{x}\n  \\\\d\n  b\nDOC\n  baz\nend)")
    dstr, block = node.children.drop(2)

    expect(texts(generated, source_map, dstr)).to eql(['<<-HEREDOC', "\#{x}\n\\\\d\nb\nHEREDOC"])
    expect(texts(generated, source_map, block)).to eql(["bar {\n\#{x}\n\\\\d\nb\nHEREDOC\n  baz\n}"])
  end

  it 'maps the bodies of several heredocs' do
    node, generated, source_map = unparse(<<~'RUBY')
      foo(<<~A, <<~B)
        #{x}
        \\d
        a
      A
        #{y}
        \\d
        b
      B
      bar(<<~C)
        #{z}
        \\d
        c
      C
    RUBY

    dstrs = node.children.flat_map { |call| call.children.drop(2) }

    expect(dstrs.map { |dstr| texts(generated, source_map, dstr) }).to eql(
      [
        ['<<-HEREDOC', "\#{x}\n\\\\d\na\nHEREDOC"],
        ['<<-HEREDOC', "\#{y}\n\\\\d\nb\nHEREDOC"],
        ['<<-HEREDOC', "\#{z}\n\\\\d\nc\nHEREDOC"]
      ]
    )
  end

  it 'maps both the key and the implicit value of a shorthand pair' do
    node, generated, source_map = unparse('foo(a:)')
    key, value = find(node, :pair).children

    expect(texts(generated, source_map, key)).to eql(['a:'])
    expect(texts(generated, source_map, value)).to eql(['a:'])
  end

  it 'maps the key and value of a pair to their own text' do
    node, generated, source_map = unparse('foo(a: 1)')
    key, value = find(node, :pair).children

    expect(texts(generated, source_map, key)).to eql(['a:'])
    expect(texts(generated, source_map, value)).to eql(['1'])
  end

  it 'maps the implicit local variable of a shorthand pair' do
    node, generated, source_map = unparse("a = 1\nfoo(a:)")
    key, value = find(node, :pair).children

    expect(value.type).to be(:lvar)
    expect(texts(generated, source_map, key)).to eql(['a:'])
    expect(texts(generated, source_map, value)).to eql(['a:'])
  end

  it 'maps a heredoc command string' do
    node = s(:xstr, s(:str, "a\n"), s(:begin, s(:send, nil, :b)), s(:str, "\n"), s(:str, ''))
    generated, source_map = described_class.unparse_with_source_map(node)

    expect(generated).to eql("<<~`HEREDOC`\n  a\n  \#{b}\n  HEREDOC\n")
    expect(texts(generated, source_map, node)).to eql(["<<~`HEREDOC`\n  a\n  \#{b}\n  HEREDOC"])
    expect(texts(generated, source_map, node.children.first)).to eql(["a\n"])
    expect(texts(generated, source_map, node.children.fetch(1))).to eql(['#{b}'])
    expect(texts(generated, source_map, node.children.fetch(2))).to eql(["\n"])
  end

  it 'maps variables without braces in a heredoc command string' do
    node = s(:xstr, s(:str, ''), s(:ivar, :@a), s(:nth_ref, 1), s(:str, "\n"))
    generated, source_map = described_class.unparse_with_source_map(node)

    expect(generated).to eql("<<~`HEREDOC`\n  \#@a\#$1\nHEREDOC\n")
    expect(texts(generated, source_map, node.children.fetch(1))).to eql(['#@a'])
    expect(texts(generated, source_map, node.children.fetch(2))).to eql(['#$1'])
  end

  it 'writes the terminator of a heredoc command string unindented' do
    node = s(:xstr, s(:str, ''), s(:str, "a\n"))
    generated, source_map = described_class.unparse_with_source_map(node)

    expect(generated).to eql("<<~`HEREDOC`\n  a\nHEREDOC\n")
    expect(texts(generated, source_map, node.children.last)).to eql(["a\n"])
  end

  it 'maps a hash pattern key written as a string' do
    key  = s(:dsym, s(:str, 'a'), s(:begin, s(:send, nil, :b)))
    node = s(:hash_pattern, s(:pair, key, s(:int, 1)))
    generated, source_map = described_class.unparse_with_source_map(node)

    expect(generated).to eql('{"a#{b}": 1}')
    expect(texts(generated, source_map, key)).to eql(['"a#{b}":'])
    expect(texts(generated, source_map, key.children.fetch(1))).to eql(['#{b}'])
    expect(source_map.entries.map { |entry| entry.node.type }).not_to include(:dstr)
  end

  it 'maps a postfix rescue without the space before it' do
    node, generated, source_map = unparse('a rescue b')

    expect(texts(generated, source_map, find(node, :resbody))).to eql(['rescue b'])
  end

  it 'maps an empty else' do
    node, generated, source_map = unparse("case a\nin b\nelse\nend")

    expect(texts(generated, source_map, find(node, :empty_else))).to eql(['else'])
  end

  it 'does not map nodes the emitter builds itself' do
    node, _generated, source_map = unparse('1ri')

    expect(source_map.entries.map(&:node)).to eql([node])
  end

  it 'forwards comments' do
    ast = described_class.parse_ast("foo # comment\n")
    generated, = described_class.unparse_with_source_map(ast.node, comments: ast.comments)

    expect(generated).to eql('foo # comment')
  end

  it 'forwards the explicit encoding' do
    node = s(:str, 'a')
    generated, = described_class.unparse_with_source_map(node, explicit_encoding: Encoding::BINARY)

    expect(generated).to eql(described_class.unparse(node, explicit_encoding: Encoding::BINARY))
    expect(generated).not_to eql(described_class.unparse(node))
  end

  it 'forwards static local variables' do
    generated, = described_class.unparse_with_source_map(s(:send, nil, :a), static_local_variables: Set[:a])

    expect(generated).to eql('a()')
  end

  describe 'on the test corpus' do
    def nodes(node, parent = nil, &block)
      yield node, parent
      node.children.grep(Parser::AST::Node).each { |child| nodes(child, node, &block) }
    end

    excludes = []
    excludes << 'test/corpus/literal/before/34.rb' if RUBY_VERSION >= '3.4.'
    excludes << 'test/corpus/semantic/since/40.rb' if RUBY_VERSION < '4.0.'
    excludes << 'test/corpus/semantic/since/41.rb' if RUBY_VERSION < '4.1.'

    # The corpus has non-ASCII strings. Failure messages are kept ASCII,
    # as mutant cannot report a killed mutation whose output is not.
    (Dir.glob('test/corpus/**/*.rb') - excludes).each do |path|
      it "maps every node of #{path}" do
        ast = described_class.parse_ast(File.read(path))
        generated, source_map = described_class.unparse_ast_with_source_map(ast)
        next unless ast.node

        expect(generated.eql?(described_class.unparse_ast(ast))).to be(true), "output differs for #{path}"

        # The content of these nodes may start or end with whitespace
        whitespace_content = %i[str dstr xstr]

        known = {}.compare_by_identity
        nodes(ast.node) { |node, _parent| known[node] = true }

        expect(source_map.entries.all? { |entry| known.key?(entry.node) }).to be(true), "foreign node in #{path}"

        nodes(ast.node) do |node, parent|
          entries = source_map.for_node(node)

          # An empty argument list may write nothing at all
          next if n_args?(node) && node.children.empty?

          expect(entries).not_to be_empty, "no entry for #{node.type} in #{path}"
          expect(entries.uniq(&:generated_range).size).to eql(entries.size), "duplicate #{node.type} in #{path}"

          # Only a heredoc is split, into its opening and its body
          unless generated[entries.first.generated_range].eql?('<<-HEREDOC')
            expect(entries.size).to be(1), "#{entries.size} entries for #{node.type} in #{path}"
          end

          unless whitespace_content.include?(node.type)
            entries.each do |entry|
              text = generated[entry.generated_range]
              expect(text.eql?(text.strip)).to be(true), "#{node.type} range #{text.dump} in #{path}"
            end
          end

          next unless parent

          parent_ranges = source_map.for_node(parent).map(&:generated_range)
          expect(
            entries.any? do |entry|
              parent_ranges.any? { |range| within?(range, entry.generated_range) }
            end
          ).to be(true), "#{node.type} outside #{parent.type} in #{path}"
        end
      end
    end
  end

  def within?(outer, inner)
    outer.begin <= inner.begin && inner.end <= outer.end
  end

  def n_args?(node)
    node.type.equal?(:args)
  end
end
