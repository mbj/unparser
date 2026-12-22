# frozen_string_literal: true

module Unparser
  # rubocop:disable-next Metrics/ModuleLength
  module Generation
    EXTRA_NL = %i[kwbegin def defs module class sclass].freeze

    private_constant(*constants(false))

    def write_to_buffer
      with_comments { dispatch }
    end

    # Write the node as a command where it can be one
    #
    # A command is a call without parentheses around its arguments, or an
    # assignment of one.
    #
    # @return [undefined]
    def emit_command
      dispatch
    end

  private

    def delimited(nodes, delimiter = ', ')
      nodes.each_with_index do |node, index|
        write(delimiter) unless index.zero?
        block_given? ? yield(node) : visit_value(node)
      end
    end

    def emit_join(nodes, emit_node, emit_delimiter)
      return if nodes.empty?

      head, *tail = nodes
      emit_node.call(head)

      tail.each do |node|
        emit_delimiter.call
        emit_node.call(node)
      end
    end

    # End the line, and what is on it
    def nl
      terminate_endless_range
      end_line
    end

    def end_line
      emit_eol_comments
      buffer.nl
    end

    # An endless range takes in the next line, also at the end of a statement
    # like `a = 1..`
    def terminate_endless_range
      write(';') if buffer.endless_range?
    end

    def with_comments
      emit_comments_before if buffer.fresh_line?
      yield
      comments.consume(node)
    end

    def ws
      write(' ')
    end

    def emit_eol_comments
      comments.take_eol_comments.each do |comment|
        buffer.append_comment(' ')
        buffer.append_comment(comment.text)
      end
    end

    def emit_eof_comments
      emit_eol_comments
      comments_left = comments.take_all
      return if comments_left.empty?

      buffer.nl
      emit_comments(comments_left)
    end

    def emit_comments_before
      emit_comments_on_lines_of_their_own(comments.take_before(node))
    end

    def emit_comments_on_lines_of_their_own(comments_before)
      return if comments_before.empty?

      emit_comments(comments_before)
      buffer.nl
    end

    def emit_comments(comments)
      buffer.append_comments(comments)
    end

    def write(*strings)
      strings.each { |string| buffer.append(string) }
    end

    def k_end
      buffer.indent
      emit_comments_on_lines_of_their_own(comments.take_before_end(node))
      buffer.unindent
      write('end')
    end

    def parentheses(open = '(', close = ')')
      write(open)
      yield
      write(close)
    end

    def indented
      buffer = buffer()
      buffer.indent
      nl
      yield
      nl
      buffer.unindent
    end

    def emit_optional_body(node)
      if node
        emit_body(node)
      else
        nl
      end
    end

    def emit_body(node, indent: true)
      with_indent(indent: indent) do
        if n_begin?(node) && !node.children.one?
          buffer.record_node(node) { emit_begin_body(node) }
        else
          visit_deep(node)
        end
      end
    end

    def emit_begin_body(node)
      if node.children.empty?
        write('()')
      else
        emit_body_inner(node)
      end
    end

    def with_indent(indent:)
      return yield unless indent

      buffer.indent
      nl
      yield
      buffer.unindent
      end_line
    end

    def emit_body_inner(node)
      head, *tail = node.children
      emit_body_member(head)

      tail.each do |child|
        terminate_endless_range
        buffer.nl unless buffer.fresh_line?

        nl if EXTRA_NL.include?(child.type)

        emit_body_member(child)
      end
    end

    # A rescue modifier is written directly, which writes the same as
    # visit_deep without building an emitter for it. Mutant cannot tell
    # the two apart, but the Duel benchmarks count the allocations.
    #
    # mutant:disable
    def emit_body_member(node)
      if n_rescue?(node)
        emit_rescue_postcontrol(node)
      else
        visit_deep(node)
      end
    end

    def emit_ensure(node)
      body, ensure_body = node.children

      if body
        emit_body_rescue(body)
      else
        nl
      end

      write('ensure')

      emit_optional_body(ensure_body)
    end

    def emit_body_rescue(node)
      if n_rescue?(node)
        emit_rescue_regular(node)
      else
        emit_body(node)
      end
    end

    def emit_optional_body_ensure_rescue(node)
      if node
        emit_body_ensure_rescue(node)
      else
        nl
      end
    end

    def emit_body_ensure_rescue(node)
      if n_ensure?(node)
        buffer.record_node(node) { emit_ensure(node) }
      elsif n_rescue?(node)
        emit_rescue_regular(node)
      else
        emit_body(node)
      end
    end

    def emit_rescue_postcontrol(node)
      writer = writer_with(Writer::Rescue, node:)
      writer.emit_postcontrol
    end

    def emit_rescue_regular(node)
      writer_with(Writer::Rescue, node:).emit_regular
    end

    def emitter(node)
      buffer.record_nodes(
        Emitter.emitter(buffer:, comments:, explicit_encoding:, local_variable_scope:, node:)
      )
    end

    def writer_with(klass, node:, **attributes)
      buffer.record_nodes(
        klass.new(buffer:, comments:, explicit_encoding:, local_variable_scope:, node:, **attributes)
      )
    end

    def visit(node)
      emitter(node).write_to_buffer
    end

    def visit_command(node)
      if n_array?(node) && node.children.size > 1
        buffer.record_node(node) { delimited(node.children) }
      else
        emitter(node).emit_command
      end
    end

    # Visit a node where `and` / `or` can not be written, such as an argument
    def visit_value(node)
      if n_and?(node) || n_or?(node)
        writer_with(Writer::Binary, node:).emit_operator
      else
        visit(node)
      end
    end

    # Visit the value of an assignment
    #
    # The rescue modifier in `a = b(c) rescue d` only takes an argument, but
    # the one in `a = b c rescue d` takes any statement.
    def visit_assigned(node)
      if !n_rescue?(node)
        visit_value(node)
      elsif statement?(node)
        visit_command(node)
      else
        writer_with(Writer::Rescue, node:).emit_argument
      end
    end

    def visit_deep(node)
      emitter(node).tap(&:write_to_buffer)
    end

    # Visit a pattern, where only an array of words is an array
    #
    # As in `a => %w[b c]`. Brackets are an array pattern there.
    def visit_pattern(node)
      case node.type
      when :array
        writer_with(Writer::Array, node:).emit_compact
      when :begin
        buffer.record_node(node) { parentheses { visit_pattern(node.children.first) } }
      when :irange, :erange
        emitter(node).emit_pattern
      else
        visit(node)
      end
    end

    # Visit a node built by the emitter, which is not part of the AST
    # being unparsed and so gets no source map entry
    def visit_synthetic(node)
      buffer.without_entry(node) { visit(node) }
    end

    def first_child
      children.first
    end

    def conditional_parentheses(flag, &)
      if flag
        parentheses(&)
      else
        yield
      end
    end

    # Write an interpolation, which can have any number of statements
    def write_interpolation(statements)
      write('#{')
      statements.each_index do |index|
        write('; ') unless index.zero?
        visit(statements.fetch(index))
      end
      write('}')
    end

    # Write a variable into a string, without braces
    def write_interpolated_variable(node)
      write('#', variable_name(node))
    end

    # Escape characters that source in the explicit encoding can not hold
    #
    # Only a unicode escape gives a string in UTF-8 there.
    def escape_unicode(string)
      return string unless escape_unicode?(string)

      string.gsub(/[^\x00-\x7F]/) { |character| format('\u{%x}', character.ord) }
    end

    def escape_unicode?(string)
      explicit_encoding && !explicit_encoding.equal?(Encoding::UTF_8) &&
        string.encoding.equal?(Encoding::UTF_8) && string.valid_encoding?
    end

    def variable_name(node)
      name = node.children.first

      n_nth_ref?(node) ? "$#{name}" : name.to_s
    end

    def children
      node.children
    end
  end
end
