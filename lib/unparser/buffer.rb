# frozen_string_literal: true

module Unparser

  # Buffer used to emit into
  class Buffer

    NL = "\n".freeze

    # A node whose output is being written
    Frame = Struct.new(:node, :start, :stop)
    private_constant(:Frame)

    # Initialize object
    #
    # @param [Boolean] track_nodes
    #   whether to record the output range of each node
    # @param [Boolean] heredocs
    #   whether strings can be written as heredocs
    #
    # @return [undefined]
    #
    # @api private
    #
    def initialize(track_nodes: false, heredocs: true)
      @content        = +''
      @heredocs       = []
      @allow_heredocs = heredocs
      @indent         = 0
      @no_nl          = true
      return unless track_nodes

      @entries       = []
      @frames        = []
      @heredoc_nodes = []
    end

    # Test if node output ranges are recorded
    #
    # @return [Boolean]
    #
    # @api private
    def track_nodes?
      !@entries.nil?
    end

    # Return the recorded source map entries
    #
    # @return [Array<SourceMap::Entry>, nil]
    #   nil unless this buffer tracks nodes
    #
    # @api private
    def entries
      @entries.dup.freeze
    end

    # Test if strings can be written as heredocs
    #
    # @return [Boolean]
    #
    # @api private
    def allow_heredocs?
      @allow_heredocs
    end

    # Return a new buffer that tracks nodes when this one does
    #
    # @param [Boolean] heredocs
    #   whether strings can be written as heredocs, if they can in this one
    #
    # @return [Buffer]
    #
    # @api private
    def sub_buffer(heredocs: true)
      self.class.new(track_nodes: track_nodes?, heredocs: heredocs && allow_heredocs?)
    end

    # Append string
    #
    # @param [String] string
    #
    # @return [self]
    #
    # @api private
    #
    def append(string)
      prefix if @content[-1].eql?(NL)
      return write(string) unless @frames

      write_content(string)
    end

    # Append a comment
    #
    # Unlike #append the comment does not count as output of the
    # nodes being written.
    #
    # @param [String] string
    #
    # @return [self]
    #
    # @api private
    #
    def append_comment(string)
      prefix if @content[-1].eql?(NL)
      write(string)
    end

    # Append comments, on lines of their own
    #
    # Like #append_comment the comments do not count as output of the
    # nodes being written.
    #
    # @param [Array<Parser::Source::Comment>] comments
    #
    # @return [self]
    #
    # @api private
    #
    def append_comments(comments)
      comments.each_with_index do |comment, index|
        nl unless index.zero?
        keep_encoding_as_read(comment) if ENCODING_COMMENT.match?(comment.text) && encoding_line_start?(@content)
        if comment.document?
          write(comment.text.chomp)
        else
          append_comment(comment.text)
        end
      end
      self
    end

    # Return a generator that records its node around each call to it
    #
    # Returns the generator itself unless this buffer tracks nodes.
    #
    # @param [Emitter, Writer] generator
    #
    # @return [Object]
    #
    # @api private
    #
    def record_nodes(generator)
      @entries ? NodeRecorder.new(self, generator) : generator
    end

    # Append the content of another buffer, adopting its entries
    #
    # @param [Buffer] other
    #
    # @return [self]
    #
    # @api private
    #
    def append_buffer(other)
      prefix if @content[-1].eql?(NL)
      write_buffer(other)
    end

    # Push to heredoc stack
    #
    # @param [Parser::AST::Node] node
    # @param [Buffer] body
    #
    # @return [self]
    def push_heredoc(node, body)
      @heredocs << body
      @heredoc_nodes&.push(node)
      self
    end

    # Test for heredocs whose body is not written yet
    #
    # @return [Boolean]
    def heredoc_pending?
      !@heredocs.empty?
    end

    # Append a string without an indentation prefix
    #
    # @param [String] string
    #
    # @return [self]
    #
    # @api private
    #
    def append_without_prefix(string)
      return write(string) unless @frames

      write_content(string)
    end

    # Increase indent
    #
    # @return [self]
    #
    # @api private
    #
    def indent
      @indent += 1
      self
    end

    # Decrease indent
    #
    # @return [self]
    #
    # @api private
    #
    def unindent
      @indent -= 1
      self
    end

    # Write newline
    #
    # @return [self]
    #
    # @api private
    #
    def nl
      @no_nl = false
      write(NL)
      flush_heredocs
      self
    end

    # Write the terminator of a heredoc
    #
    # The newline that ends the terminator line is layout, so it is
    # left out of the range of the heredoc. It does not flush pending
    # heredocs.
    #
    # @param [String] delimiter
    #
    # @return [self]
    #
    # @api private
    #
    def heredoc_terminator(delimiter)
      append(delimiter)
      write(NL)
    end

    # Write final newline
    def final_newline
      return if fresh_line? || @no_nl

      write(NL)
    end

    def nl_flush_heredocs
      return if @heredocs.empty?

      if fresh_line?
        flush_heredocs
      else
        nl
      end
    end

    def root_indent
      before = @indent
      @indent = 0
      yield
      @indent = before
    end

    # Test for a fresh line
    #
    # @return [Boolean]
    #
    # @api private
    #
    def fresh_line?
      @content.empty? || @content[-1].eql?(NL)
    end

    # Test if the content ends in an endless range
    #
    # @return [Boolean]
    #
    # @api private
    #
    def endless_range?
      @content.end_with?('..')
    end

    # Return content of buffer
    #
    # @return [String]
    #
    # @api private
    #
    def content
      @content.dup.freeze
    end

    # Write raw fragment to buffer
    #
    # Does not do indentation logic.
    #
    # @param [String] fragment
    #
    # @return [self]
    def write(fragment)
      @content << fragment
      self
    end

    def write_encoding(encoding)
      write("# -*- encoding: #{encoding} -*-\n")
    end

    # Record the output range of a node written in the block
    #
    # The range runs from the first to the last character of content
    # written for the node. Indentation, comments and newlines around
    # it are left out. A node that is already the innermost one being
    # recorded is not recorded again.
    #
    # @param [Parser::AST::Node] node
    #
    # @return [Object]
    #   the value of the block
    #
    # @api private
    def record_node(node)
      return yield unless @entries
      return yield if @frames.last&.node.equal?(node)

      frame = Frame.new(node)
      @frames << frame
      result = yield
      @frames.pop
      add_entry(frame)
      result
    end

    # Write a node that is not part of the AST being unparsed
    #
    # The node gets no entry, but nodes of the AST written in the block
    # still do.
    #
    # @param [Parser::AST::Node] node
    #
    # @return [Object]
    #   the value of the block
    #
    # @api private
    def without_entry(node)
      return yield unless @frames

      @frames << Frame.new(node)
      result = yield
      @frames.pop
      result
    end

  protected

    # Return content without copying it
    #
    # @return [String]
    def raw_content
      @content
    end

    # Return where the last content written ends
    #
    # @return [Integer, nil]
    attr_reader :content_end

  private

    INDENT_SPACE = '  '.freeze

    # Ruby finds the encoding of source in a magic comment on its first
    # line, or on its second after a shebang, even an indented one, and
    # reads `coding` in any case and with any prefix, as in `Encoding:`
    # or vim's `fileencoding=`. This matches every such comment, and more
    # costs only a blank line.
    ENCODING_COMMENT = /coding\s*[:=]/i

    # What can come before such a comment on its line: a byte order mark,
    # and whitespace
    ENCODING_INDENT = /\A(?:\xEF\xBB\xBF)?\s*\z/n

    # Blank lines and indentation before comments are not written, so a
    # comment naming an encoding can come to stand where Ruby reads it
    # from. One that was read from there in source keeps its indentation,
    # so Ruby and parser read it as they did, though parser does not read
    # an indented one. Ruby reads it only with nothing but whitespace
    # before it on its line, and code before it, which is there when only
    # part of the source is written, is not written. Any other gets a
    # blank line before it, which keeps it off.
    #
    # A byte order mark is written only before a comment on its line. Ruby
    # reads the encoding from that comment, but parser from the mark, so
    # without it parser would read the output in another encoding. After a
    # mark, Ruby's parse.y and parser do not take a first line starting
    # with #! as a shebang, though prism does, so a comment after such a
    # line is kept off.
    #
    # The source is compared as bytes, as parser keeps a binary one in
    # binary.
    def keep_encoding_as_read(comment)
      range  = comment.location.expression
      before = range.source_buffer.source[0, range.begin_pos].b
      line   = before[/[^\n]*\z/]
      lines  = before.delete_suffix(line)

      if line.match?(ENCODING_INDENT) && encoding_line_start?(lines)
        write(line.force_encoding(Encoding::UTF_8))
      else
        nl
      end
    end

    # Whether the text that comes before is where Ruby reads the encoding
    # from
    def encoding_line_start?(before)
      before.empty? || (before.start_with?('#!') && before.count(NL).eql?(1))
    end

    def prefix
      write(INDENT_SPACE * @indent)
    end

    def write_content(string)
      start = @content.length
      write(string)
      mark_content(start, @content.length) unless string.empty?
      self
    end

    def write_buffer(other)
      offset = @content.length
      return write(other.raw_content) unless @frames

      write(other.raw_content)
      mark_content(offset, offset + other.content_end) if other.content_end
      other.entries.each { |entry| @entries << shift_entry(entry, offset) }
      self
    end

    # Newlines written by #nl and #heredoc_terminator are layout, not
    # content, so a range ends at the last content written.
    def mark_content(start, stop)
      @content_end = stop
      @frames.each do |frame|
        frame.start ||= start
        frame.stop = stop
      end
    end

    def add_entry(frame)
      start = frame.start || @content.length
      @entries << SourceMap::Entry.new(node: frame.node, generated_range: start...(frame.stop || start))
    end

    def shift_entry(entry, offset)
      range = entry.generated_range
      SourceMap::Entry.new(node: entry.node, generated_range: (range.begin + offset)...(range.end + offset))
    end

    def flush_heredocs
      if @heredoc_nodes
        flush_tracked_heredocs
      else
        @heredocs.each { |heredoc| write_buffer(heredoc) }
        @heredocs = []
      end
    end

    def flush_tracked_heredocs
      heredocs = @heredocs
      nodes    = @heredoc_nodes
      @heredocs      = []
      @heredoc_nodes = []
      heredocs.zip(nodes) do |body, node|
        record_node(node) { write_buffer(body) }
      end
    end

    # Records the node of an emitter or writer around each call to it
    #
    # Used only when the buffer tracks nodes, so every child node gets
    # a source map entry however its emitter or writer is called.
    class NodeRecorder
      # Initialize object
      #
      # @param [Buffer] buffer
      # @param [Emitter, Writer] generator
      #
      # @return [undefined]
      def initialize(buffer, generator)
        @buffer    = buffer
        @generator = generator
      end

    private

      def respond_to_missing?(name, include_private)
        @generator.respond_to?(name, include_private)
      end

      def method_missing(name, ...)
        @buffer.record_node(@generator.node) { @generator.public_send(name, ...) }
      end
    end # NodeRecorder
  end # Buffer
end # Unparser
