# frozen_string_literal: true

require 'spec_helper'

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
      expect(buffer.entries).to be_nil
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
