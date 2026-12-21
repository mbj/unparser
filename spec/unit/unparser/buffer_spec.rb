# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Unparser::Buffer do
  def heredoc_body
    described_class.new.write('HEREDOC')
  end

  describe '#allow_heredocs?' do
    it 'is true by default' do
      expect(described_class.new.allow_heredocs?).to be(true)
    end

    it 'is false when created without heredocs' do
      expect(described_class.new(heredocs: false).allow_heredocs?).to be(false)
    end
  end

  describe '#sub_buffer' do
    it 'allows heredocs when the buffer does' do
      expect(described_class.new.sub_buffer.allow_heredocs?).to be(true)
      expect(described_class.new(heredocs: false).sub_buffer.allow_heredocs?).to be(false)
    end

    it 'allows no heredocs when told so' do
      expect(described_class.new.sub_buffer(heredocs: false).allow_heredocs?).to be(false)
    end

    it 'is empty and tracks nodes when the buffer does' do
      buffer = described_class.new(track_nodes: true).write('foo')

      expect(buffer.sub_buffer.content).to eql('')
      expect(buffer.sub_buffer.track_nodes?).to be(true)
      expect(described_class.new.sub_buffer.track_nodes?).to be(false)
    end
  end

  describe '#append' do
    subject(:append) { object.append(string) }

    let(:object) { described_class.new }
    let(:string) { 'foo' }

    specify do
      expect { append }.to change(object, :content).from('').to('foo')
    end

    it 'prefixes with indentation if line is empty' do
      object.append('foo')
      object.nl
      object.indent
      object.append('bar')
      object.append('baz')
      expect(object.content).to eql("foo\n  barbaz")
    end

    it_behaves_like 'a command method'
  end

  describe '#append_without_prefix' do
    subject(:append_without_prefix) { object.append_without_prefix(string) }

    let(:object) { described_class.new }
    let(:string) { 'foo' }

    specify do
      expect { append_without_prefix }.to change(object, :content).from('').to('foo')
    end

    it 'does not prefix with indentation' do
      object.append_without_prefix('foo')
      object.nl
      object.indent
      object.append_without_prefix('bar')
      object.append_without_prefix('baz')
      expect(object.content).to eql("foo\nbarbaz")
    end

    it_behaves_like 'a command method'
  end

  describe '#content' do
    subject { object.content }

    let(:object) { described_class.new }

    shared_examples_for 'buffer content' do
      it 'contains expected content' do
        expect(subject).to eql(expected_content)
      end

      it { is_expected.to be_frozen }

      it 'returns fresh string copies' do
        first  = object.content
        second = object.content
        expect(first).to eql(second)
        expect(first).not_to be(second)
      end
    end

    context 'with empty buffer' do
      let(:expected_content) { '' }

      it_behaves_like 'buffer content'
    end

    context 'with filled buffer' do
      before do
        object.append('foo')
      end

      let(:expected_content) { 'foo' }

      it_behaves_like 'buffer content'
    end
  end

  describe '#fresh_line?' do
    let(:object) { described_class.new }

    it 'returns true while buffer is empty' do
      expect(object.fresh_line?).to be(true)
    end

    it 'returns false after content has been appended' do
      object.append('foo')
      expect(object.fresh_line?).to be(false)
    end

    it 'returns true after a nl has been appended' do
      object.append('foo')
      object.nl
      expect(object.fresh_line?).to be(true)
    end
  end

  describe '#endless_range?' do
    {
      ''      => false,
      'a'     => false,
      'a.'    => false,
      'a..'   => true,
      'a...'  => true,
      'a..b'  => false,
      "a..\n" => false
    }.each do |content, expected|
      it "is #{expected} for #{content.inspect}" do
        expect(described_class.new.write(content).endless_range?).to be(expected)
      end
    end
  end

  describe '#indent' do
    subject { object.indent }

    let(:object) { described_class.new }

    it 'indents with two spaces' do
      object.append('foo')
      object.nl
      object.indent
      object.append('bar')
      object.nl
      object.indent
      object.append('baz')
      expect(object.content).to eql("foo\n  bar\n    baz")
    end

    it_behaves_like 'a command method'
  end

  describe '#nl' do
    subject(:newline) { object.nl }

    let(:object) { described_class.new }

    it 'writes a newline' do
      object.append('foo')
      newline
      object.append('bar')
      expect(object.content).to eql("foo\nbar")
    end

    it 'flushes heredocs' do
      object.push_heredoc(s(:dstr), heredoc_body)
      newline
      object.nl
      expect(object.content).to eql("\nHEREDOC\n")
    end

    it_behaves_like 'a command method'
  end

  describe '#root_indent' do
    let(:object) { described_class.new.indent }

    it 'writes the lines of the block without indentation' do
      object.root_indent do
        object.nl
        object.append('foo')
      end

      expect(object.content).to eql("\nfoo")
    end

    it 'restores the indentation after the block' do
      object.root_indent { object.append('foo') }
      object.nl
      object.append('bar')

      expect(object.content).to eql("foo\n  bar")
    end
  end

  describe '#unindent' do
    subject { object.unindent }

    let(:object) { described_class.new }

    it 'unindents two chars' do
      object.append('foo')
      object.nl
      object.indent
      object.append('bar')
      object.nl
      object.unindent
      object.append('baz')
      expect(object.content).to eql("foo\n  bar\nbaz")
    end

    it_behaves_like 'a command method'
  end

  describe '#append_comments' do
    def comments(source)
      Unparser.parser.parse_with_comments(Unparser.buffer(source)).last
    end

    def append(before, comments)
      described_class.new.write(before).append_comments(comments).content
    end

    it 'writes each comment on a line of its own' do
      expect(append('', comments("# a\n\n# b\nfoo\n"))).to eql("# a\n# b")
    end

    it 'keeps a blank line after a shebang before a comment naming an encoding' do
      expect(append('', comments("#!/usr/bin/env ruby\n\n# encoding: binary\nfoo\n")))
        .to eql("#!/usr/bin/env ruby\n\n# encoding: binary")
    end

    [
      ['',      "\n# encoding: binary\nfoo\n"],
      ['',      "\n  # encoding: binary\nfoo\n"],
      ['',      "# a\n# encoding: binary\nfoo\n"],
      ['',      "#!x\n# a\n# encoding: binary\nfoo\n"],
      ['',      "\uFEFF\n# encoding: binary\nfoo\n"],
      ["#!x\n", "#!x\n\n# -*- coding: binary -*-\nfoo\n"],
      ["#!x\n", "#!x\n\n# Encoding: binary\nfoo\n"],
      ["#!x\n", "#!x\n\n# vim: set fileencoding=binary :\nfoo\n"],
      ["#!x\n", "#!x\n\n# coding=binary\nfoo\n"],
      ["#!x\n", "\uFEFF#!x\n# encoding: binary\nfoo\n"],
      ['',      "foo # encoding: binary\nbar\n"],
      ["#!x\n", "#!x\nfoo # coding: binary\nbar\n"]
    ].each do |before, source|
      it "keeps the last comment of #{source.dump} off the line after #{before.dump}" do
        comment = comments(source).last

        expect(append(before, [comment])).to eql("#{before}\n#{comment.text}")
      end
    end

    it 'reads binary source that is not ASCII before a comment naming an encoding' do
      source = "#!/usr/bin/caf\xC3\xA9 ruby\n# encoding: binary\nfoo\n".b

      expect(append('', comments(source))).to eql("#!/usr/bin/caf\xC3\xA9 ruby\n# encoding: binary".b)
    end

    it 'keeps the indentation of a comment naming an encoding where it was read from' do
      expect(append('', comments("  # encoding: binary\nfoo\n"))).to eql('  # encoding: binary')
      expect(append('', comments("#!x\n\t# encoding: binary\nfoo\n"))).to eql("#!x\n\t# encoding: binary")
    end

    it 'keeps a byte order mark before a comment naming an encoding' do
      expect(append('', comments("\uFEFF# encoding: binary\nfoo\n"))).to eql("\uFEFF# encoding: binary")
      expect(append('', comments("\uFEFF  # encoding: binary\nfoo\n"))).to eql("\uFEFF  # encoding: binary")
    end

    [
      ['',           "# encoding: binary\nfoo\n"],
      ["#!x\n",      "#!x\n# encoding: binary\nfoo\n"],
      ['',           "\n# encoding binary\nfoo\n"],
      ['',           "\n# a\nfoo\n"],
      ["# a\n",      "\n# encoding: binary\nfoo\n"],
      ["#!x\n# a\n", "\n# encoding: binary\nfoo\n"]
    ].each do |before, source|
      it "writes the last comment of #{source.dump} right after #{before.dump}" do
        comment = comments(source).last

        expect(append(before, [comment])).to eql(before + comment.text)
      end
    end
  end

  describe '#write_encoding' do
    subject(:write_encoding) { object.write_encoding(Encoding::ASCII) }

    let(:object) { described_class.new }

    it 'writes a magic comment' do
      write_encoding
      expect(object.content).to eql("# -*- encoding: US-ASCII -*-\n")
    end

    it_behaves_like 'a command method'
  end

  describe '#nl_flush_heredocs' do
    subject(:flush) { object.nl_flush_heredocs }

    let(:object) { described_class.new }

    context 'without heredocs' do
      it 'does nothing on a fresh line' do
        flush
        expect(object.content).to eql('')
      end

      it 'does nothing outside of a fresh line' do
        object.write('foo')
        flush
        expect(object.content).to eql('foo')
      end
    end

    context 'with heredocs' do
      it 'flushes them on a fresh line' do
        object.push_heredoc(s(:dstr), heredoc_body)
        flush
        expect(object.content).to eql('HEREDOC')
      end

      it 'flushes them after a new line outside of a fresh line' do
        object.write('foo')
        object.push_heredoc(s(:dstr), heredoc_body)
        flush
        expect(object.content).to eql("foo\nHEREDOC")
      end
    end
  end

  describe '#heredoc_pending?' do
    subject { object.heredoc_pending? }

    let(:object) { described_class.new }

    context 'without heredocs' do
      it { is_expected.to be(false) }
    end

    context 'with buffered heredoc' do
      before { object.push_heredoc(s(:dstr), heredoc_body) }

      it { is_expected.to be(true) }
    end

    context 'when heredocs were flushed' do
      before do
        object.push_heredoc(s(:dstr), heredoc_body)
        object.nl
      end

      it { is_expected.to be(false) }
    end
  end
end
