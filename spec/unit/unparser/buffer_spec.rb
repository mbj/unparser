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
    subject { object.append(string) }

    let(:object) { described_class.new }
    let(:string) { 'foo' }

    specify do
      expect { subject }.to change { object.content }.from('').to('foo')
    end

    it 'should prefix with indentation if line is empty' do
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
    subject { object.append_without_prefix(string) }

    let(:object) { described_class.new }
    let(:string) { 'foo' }

    specify do
      expect { subject }.to change { object.content }.from('').to('foo')
    end

    it 'should not prefix with indentation' do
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
        is_expected.to eql(expected_content)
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

    it 'should return true while buffer is empty' do
      expect(object.fresh_line?).to eql(true)
    end

    it 'should return false after content has been appended' do
      object.append('foo')
      expect(object.fresh_line?).to eql(false)
    end

    it 'should return true after a nl has been appended' do
      object.append('foo')
      object.nl
      expect(object.fresh_line?).to eql(true)
    end
  end

  describe '#indent' do
    let(:object) { described_class.new }

    subject { object.indent }

    it 'should indent with two spaces' do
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
    let(:object) { described_class.new }

    subject { object.nl }

    it 'writes a newline' do
      object.append('foo')
      subject
      object.append('bar')
      expect(object.content).to eql("foo\nbar")
    end

    it 'keeps track to allow to write final' do
      object.append('foo')
      subject
      object.append('bar')
      object.final_newline
      expect(object.content).to eql("foo\nbar\n")
    end

    it 'flushes heredocs' do
      object.push_heredoc(s(:dstr), heredoc_body)
      subject
      object.nl
      expect(object.content).to eql("\nHEREDOC\n")
    end

    it_behaves_like 'a command method'
  end

  describe '#unindent' do
    let(:object) { described_class.new }

    subject { object.unindent }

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
    let(:object) { described_class.new }

    subject { object.write_encoding(Encoding::ASCII) }

    it 'unindents two chars' do
      subject
      expect(object.content).to eql("# -*- encoding: US-ASCII -*-\n")
    end

    it_behaves_like 'a command method'
  end

  describe '#nl_flush_heredocs' do
    let(:object) { described_class.new }

    subject { object.nl_flush_heredocs }

    context 'on unbuffered heredoc' do
      context 'on fresh line' do
        it 'does nothing' do
          subject
          expect(object.content).to eql('')
        end
      end

      context 'outside fresh line' do
        it 'does nothing' do
          object.write('foo')
          subject
          expect(object.content).to eql('foo')
        end
      end
    end

    context 'on buffered heredocs' do
      context 'on fresh line' do
        it 'flushes heredoc' do
          object.push_heredoc(s(:dstr), heredoc_body)
          subject
          expect(object.content).to eql('HEREDOC')
        end
      end

      context 'outside fresh line' do
        it 'flushes heredoc, with new line' do
          object.write('foo')
          object.push_heredoc(s(:dstr), heredoc_body)
          subject
          expect(object.content).to eql("foo\nHEREDOC")
        end
      end
    end
  end

  describe '#heredoc_pending?' do
    let(:object) { described_class.new }

    subject { object.heredoc_pending? }

    context 'without heredocs' do
      it { should be(false) }
    end

    context 'with buffered heredoc' do
      before { object.push_heredoc(s(:dstr), heredoc_body) }

      it { should be(true) }
    end

    context 'after heredocs were flushed' do
      before do
        object.push_heredoc(s(:dstr), heredoc_body)
        object.nl
      end

      it { should be(false) }
    end
  end

  describe '#final_newline' do
    let(:object) { described_class.new }

    subject { object.final_newline }

    context 'when empty' do
      it 'does nothing' do
        subject
        expect(object.content).to eql('')
      end
    end

    context 'on one line without newline' do
      it 'does not create a new line' do
        object.write('foo')
        subject
        expect(object.content).to eql('foo')
      end
    end

    context 'on one line with newline' do
      it 'does not create a new line' do
        object.write('foo')
        object.nl
        subject
        expect(object.content).to eql("foo\n")
      end
    end

    context 'more than one line, without terminating newline' do
      it 'does terminate with newline' do
        object.write('foo')
        object.nl
        object.write('bar')
        subject
        expect(object.content).to eql("foo\nbar\n")
      end
    end
  end

  describe '#ensure_nl' do
    let(:object) { described_class.new }

    subject { object.ensure_nl }

    context 'when on a new line' do
      it 'crates a new line' do
        subject
        expect(object.content).to eql('')
      end
    end

    context 'when not on a new line' do
      it 'crates a new line' do
        object.write('foo')
        subject
        expect(object.content).to eql("foo\n")
      end
    end
  end
end
