# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Unparser::SourceMap do
  let(:node_a) { s(:int, 1) }
  let(:node_b) { s(:int, 1) }
  let(:entry_a) { described_class::Entry.new(node: node_a, generated_range: 0...1) }
  let(:entry_b) { described_class::Entry.new(node: node_a, generated_range: 2...3) }
  let(:object)  { described_class.new(entries: [entry_a, entry_b]) }

  it 'is frozen' do
    expect(object).to be_frozen
  end

  describe '#for_node' do
    it 'returns every entry of a node, in order' do
      expect(object.for_node(node_a)).to eql([entry_a, entry_b])
    end

    it 'matches nodes by identity, not by equality' do
      expect(object.for_node(node_b)).to eql([])
    end

    it 'returns entries that cannot be changed' do
      expect(object.for_node(node_a)).to be_frozen
      expect(object.for_node(node_b)).to be_frozen
    end
  end
end

RSpec.describe Unparser::Buffer do
  let(:object) { described_class.new(track_nodes: true) }
  let(:node)   { s(:int, 1) }

  def ranges(buffer = object)
    buffer.entries.map { |entry| [entry.node, entry.generated_range] }
  end

  describe '#append' do
    it 'records the content and returns self' do
      result = object.record_node(node) { object.append('1') }

      expect(result).to be(object)
      expect(ranges).to eql([[node, 0...1]])
    end
  end

  describe '#append_without_prefix' do
    it 'records the content and returns self' do
      object.indent
      object.append('a')
      object.nl
      result = object.record_node(node) { object.append_without_prefix('1') }

      expect(result).to be(object)
      expect(object.content).to eql("a\n1")
      expect(ranges).to eql([[node, 2...3]])
    end

    it 'writes the content when not tracking nodes' do
      buffer = described_class.new

      expect(buffer.append_without_prefix('1')).to be(buffer)
      expect(buffer.content).to eql('1')
    end
  end

  describe '#track_nodes?' do
    it 'is false by default' do
      expect(described_class.new.track_nodes?).to be(false)
    end

    it 'is true when tracking nodes' do
      expect(object.track_nodes?).to be(true)
    end
  end

  describe '#entries' do
    it 'returns a frozen copy' do
      entries = object.entries
      object.record_node(node) { object.append('1') }

      expect(entries).to be_frozen
      expect(entries).to eql([])
    end
  end

  describe '#sub_buffer' do
    it 'returns a new buffer that tracks nodes like this one' do
      expect(object.sub_buffer.track_nodes?).to be(true)
      expect(described_class.new.sub_buffer.track_nodes?).to be(false)
      expect(object.sub_buffer).not_to be(object)
    end
  end

  describe '#record_node' do
    it 'returns the value of the block' do
      expect(object.record_node(node) { :value }).to be(:value)
    end

    it 'returns the value of the block when not tracking nodes' do
      buffer = described_class.new

      expect(buffer.record_node(node) { buffer.append('1') && :value }).to be(:value)
      expect(buffer.entries).to be(nil)
    end

    it 'records the range of the content written in the block' do
      object.append('a = ')
      object.record_node(node) { object.append('1') }

      expect(ranges).to eql([[node, 4...5]])
    end

    it 'leaves out indentation, comments and newlines around the content' do
      object.indent
      object.append('def foo')
      object.nl
      object.record_node(node) do
        object.append_comment('# comment')
        object.nl
        object.append('1')
        object.append_comment(' # trailing')
        object.nl
      end

      expect(object.content[ranges.first.last]).to eql('1')
    end

    it 'keeps newlines between the content' do
      object.record_node(node) do
        object.append('a')
        object.nl
        object.append('b')
      end

      expect(ranges).to eql([[node, 0...3]])
    end

    it 'keeps a trailing newline written as content' do
      object.record_node(node) { object.append("a\n") }

      expect(ranges).to eql([[node, 0...2]])
    end

    it 'leaves out a trailing newline written as layout' do
      object.record_node(node) do
        object.append('a')
        object.nl
      end

      expect(ranges).to eql([[node, 0...1]])
    end

    it 'keeps a newline that is all the content written' do
      object.append('a')
      object.record_node(node) { object.append("\n") }

      expect(ranges).to eql([[node, 1...2]])
    end

    it 'records an empty range when nothing is written' do
      object.append('a')
      object.record_node(node) { object.append('') }

      expect(ranges).to eql([[node, 1...1]])
    end

    it 'records nested nodes' do
      inner = s(:int, 2)
      object.record_node(node) do
        object.append('[')
        object.record_node(inner) { object.append('2') }
        object.append(']')
      end

      expect(ranges).to eql([[inner, 1...2], [node, 0...3]])
    end

    it 'does not record the node being recorded again' do
      object.record_node(node) do
        object.record_node(node) { object.append('1') }
      end

      expect(ranges).to eql([[node, 0...1]])
    end

    it 'records a node again once its recording ended' do
      object.record_node(node) { object.append('1') }
      object.append(', ')
      object.record_node(node) { object.append('1') }

      expect(ranges).to eql([[node, 0...1], [node, 3...4]])
    end

    it 'does not start the range at an empty write' do
      object.record_node(node) do
        object.append('')
        object.append_comment('# comment')
        object.nl
        object.append('1')
      end

      expect(object.content[ranges.first.last]).to eql('1')
    end
  end

  describe '#without_entry' do
    it 'records no entry for the node, but does for nodes inside it' do
      inner  = s(:int, 2)
      result = object.without_entry(node) do
        object.record_node(node) { object.append('[') }
        object.record_node(inner) { object.append('2') }
        :value
      end
      object.record_node(node) { object.append(']') }

      expect(result).to be(:value)
      expect(ranges).to eql([[inner, 1...2], [node, 2...3]])
    end

    it 'yields when not tracking nodes' do
      buffer = described_class.new

      expect(buffer.without_entry(node) { buffer.append('1') && :value }).to be(:value)
      expect(buffer.content).to eql('1')
    end

    it 'keeps recording the enclosing node' do
      outer = s(:array)
      object.record_node(outer) do
        object.without_entry(node) { object.append('a') }
        object.append('b')
      end

      expect(ranges).to eql([[outer, 0...2]])
    end
  end

  describe '#append_comments' do
    let(:comments) do
      Unparser.parse_ast("=begin\ndoc\n=end\n# a\n# b\nfoo").comments
    end

    it 'writes each comment on a line of its own' do
      object.indent
      expect(object.append_comments(comments)).to be(object)

      expect(object.content).to eql("=begin\ndoc\n=end\n  # a\n  # b")
    end

    it 'does not count comments as content' do
      object.record_node(node) do
        object.append_comments(comments)
        object.nl
        object.append('1')
      end

      expect(object.content[ranges.first.last]).to eql('1')
    end
  end

  describe '#record_nodes' do
    let(:generator_class) do
      Class.new do
        attr_reader :node

        def initialize(node, buffer)
          @node   = node
          @buffer = buffer
        end

        def emit(prefix, suffix:)
          @buffer.append(prefix)
          @buffer.append(yield)
          @buffer.append(suffix)
          :emitted
        end

      private

        def secret; end
      end
    end

    let(:generator) { generator_class.new(node, object) }

    it 'returns the generator itself when not tracking nodes' do
      buffer = described_class.new

      expect(buffer.record_nodes(generator)).to be(generator)
    end

    it 'records the node around each call, forwarding arguments and block' do
      object.append('[')
      result = object.record_nodes(generator).emit('(', suffix: ')') { '1' }

      expect(result).to be(:emitted)
      expect(object.content).to eql('[(1)')
      expect(ranges).to eql([[node, 1...4]])
    end

    it 'responds to the public methods of the generator' do
      recorder = object.record_nodes(generator)

      expect(recorder.respond_to?(:emit)).to be(true)
      expect(recorder.respond_to?(:secret)).to be(false)
      expect(recorder.respond_to?(:secret, true)).to be(true)
      expect(recorder.respond_to?(:unknown, true)).to be(false)
    end
  end

  describe '#append_comment' do
    it 'indents on a fresh line' do
      object.indent
      object.append('ab')
      object.nl
      object.append_comment('# c')

      expect(object.content).to eql("ab\n  # c")
    end

    it 'does not indent within a line' do
      object.indent
      object.append('a')
      object.append_comment(' # b')

      expect(object.content).to eql('a # b')
    end

    it 'returns self' do
      expect(object.append_comment('# a')).to be(object)
    end
  end

  describe '#append_buffer' do
    it 'appends the content and shifts the entries of the other buffer' do
      other = object.sub_buffer
      other.append('"')
      other.record_node(node) { other.append('1') }
      other.append('"')

      object.indent
      object.append('a')
      object.nl
      object.record_node(s(:dstr)) { object.append_buffer(other) }

      expect(object.content).to eql("a\n  \"1\"")
      expect(ranges.first).to eql([node, 5...6])
      expect(ranges.last.last).to eql(4...7)
    end

    it 'indents on a fresh line' do
      other = object.sub_buffer
      other.append('1')
      object.indent
      object.append('ab')
      object.nl
      object.append_buffer(other)

      expect(object.content).to eql("ab\n  1")
    end

    it 'does not indent within a line' do
      other = object.sub_buffer
      other.append('1')
      object.indent
      object.append('a = ')
      object.append_buffer(other)

      expect(object.content).to eql('a = 1')
    end

    it 'returns self' do
      expect(object.append_buffer(object.sub_buffer)).to be(object)
    end

    it 'appends the content when not tracking nodes' do
      buffer = described_class.new
      other  = buffer.sub_buffer
      other.append('1')

      expect(buffer.append_buffer(other)).to be(buffer)
      expect(buffer.content).to eql('1')
    end
  end

  describe '#push_heredoc' do
    def body(text)
      object.sub_buffer.append(text).nl
    end

    it 'writes heredocs in the order they were pushed, once' do
      first  = s(:dstr, s(:str, 'a'))
      second = s(:dstr, s(:str, 'b'))
      object.push_heredoc(first, body('a'))
      object.push_heredoc(second, body('b'))
      object.nl
      object.nl

      expect(object.content).to eql("\na\nb\n\n")
      expect(ranges).to eql([[first, 1...2], [second, 3...4]])
    end

    it 'records heredocs flushed one after the other' do
      first  = s(:dstr, s(:str, 'a'))
      second = s(:dstr, s(:str, 'b'))
      object.push_heredoc(first, body('a'))
      object.nl
      object.push_heredoc(second, body('b'))
      object.nl

      expect(ranges).to eql([[first, 1...2], [second, 4...5]])
    end

    it 'writes heredocs when not tracking nodes' do
      buffer = described_class.new
      buffer.push_heredoc(s(:dstr), described_class.new.append("a\n"))
      buffer.nl

      expect(buffer.content).to eql("\na\n")
    end

    it 'records the heredoc body when flushed' do
      dstr  = s(:dstr)
      body  = object.sub_buffer
      body.record_node(node) { body.append('1') }
      body.nl
      body.heredoc_terminator('HEREDOC')

      object.record_node(dstr) { object.append('<<-HEREDOC') }
      expect(object.push_heredoc(dstr, body)).to be(object)
      object.nl

      expect(object.content).to eql("<<-HEREDOC\n1\nHEREDOC\n")
      expect(ranges).to eql([[dstr, 0...10], [node, 11...12], [dstr, 11...20]])
    end

    it 'records an empty range for a heredoc body without content' do
      dstr = s(:dstr)
      object.push_heredoc(dstr, object.sub_buffer.nl)
      object.nl

      expect(object.content).to eql("\n\n")
      expect(ranges).to eql([[dstr, 2...2]])
    end
  end

  describe '#heredoc_terminator' do
    it 'writes the delimiter and a newline left out of the range' do
      object.indent
      object.append('a')
      object.nl
      object.record_node(node) { expect(object.heredoc_terminator('HEREDOC')).to be(object) }

      expect(object.content).to eql("a\n  HEREDOC\n")
      expect(ranges).to eql([[node, 4...11]])
    end

    it 'does not flush pending heredocs' do
      object.push_heredoc(s(:dstr), object.sub_buffer.append('a').nl)
      object.heredoc_terminator('HEREDOC')

      expect(object.content).to eql("HEREDOC\n")
    end
  end
end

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
    ast = Unparser.parse_ast("# leading\nfoo # trailing\nbar")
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

    expect(strs.map { |str| texts(generated, source_map, str) }).to eql([["\n"], ["\\\\d\n"], ["b\n"], ["\n"], ["c\n"]])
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
    ast = Unparser.parse_ast("foo # comment\n")
    generated, = described_class.unparse_with_source_map(ast.node, comments: ast.comments)

    expect(generated).to eql('foo # comment')
  end

  it 'forwards the explicit encoding' do
    node = s(:str, 'a')
    generated, = described_class.unparse_with_source_map(node, explicit_encoding: Encoding::BINARY)

    expect(generated).to eql(Unparser.unparse(node, explicit_encoding: Encoding::BINARY))
    expect(generated).not_to eql(Unparser.unparse(node))
  end

  it 'forwards static local variables' do
    generated, = described_class.unparse_with_source_map(s(:send, nil, :a), static_local_variables: Set[:a])

    expect(generated).to eql('a()')
  end

  describe 'on the test corpus' do
    WHITESPACE_CONTENT = %i[str dstr xstr].freeze
    HEREDOC_OPENING    = '<<-HEREDOC'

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
        ast = Unparser.parse_ast(File.read(path))
        generated, source_map = described_class.unparse_ast_with_source_map(ast)
        next unless ast.node

        expect(generated.eql?(Unparser.unparse_ast(ast))).to be(true), "output differs for #{path}"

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
          unless generated[entries.first.generated_range].eql?(HEREDOC_OPENING)
            expect(entries.size).to be(1), "#{entries.size} entries for #{node.type} in #{path}"
          end

          unless WHITESPACE_CONTENT.include?(node.type)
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
