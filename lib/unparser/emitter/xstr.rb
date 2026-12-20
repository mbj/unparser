# frozen_string_literal: true

module Unparser
  class Emitter
    # Dynamic execute string literal emitter
    class XStr < self

      # The newline at the end stays as it is, as the parser starts another
      # string after it.
      ESCAPES = {
        '`'  => '\\`',
        '\\' => '\\\\',
        '#'  => '\#',
        "\n" => '\n'
      }.freeze

      ESCAPED = /[`\\]|#(?=[{$@])|\n(?!\z)/

      private_constant(*constants(false))

      handle :xstr

    private

      def dispatch
        if heredoc?
          emit_heredoc
        else
          emit_xstr
        end
      end

      def heredoc?
        children.any? { |node| node.eql?(s(:str, '')) }
      end

      def emit_heredoc
        write(%(<<~`HEREDOC`))
        buffer.indent
        nl
        children.each do |child|
          buffer.record_node(child) { emit_heredoc_child(child) }
        end
        buffer.unindent
        buffer.heredoc_terminator('HEREDOC')
      end

      def emit_heredoc_child(child)
        case child.type
        when :str
          emit_string(child)
        when FLAT_INTERPOLATION
          write_interpolated_variable(child)
        else
          emit_begin(child)
        end
      end

      def emit_xstr
        write('`')
        children.each do |child|
          buffer.record_node(child) { emit_xstr_child(child) }
        end
        write('`')
      end

      def emit_xstr_child(child)
        case child.type
        when :begin
          emit_begin(child)
        when FLAT_INTERPOLATION
          write_interpolated_variable(child)
        else
          emit_string(child)
        end
      end

      def emit_string(value)
        write(escape_unicode(escape_xstr(value.children.first)))
      end

      # As bytes, because a string that is not valid in its encoding raises
      def escape_xstr(input)
        input.b.gsub(ESCAPED, ESCAPES).force_encoding(input.encoding)
      end

      def emit_begin(component)
        write('#{')
        visit(Util.one(component.children)) if component.children.any?
        write('}')
      end
    end # XStr
  end # Emitter
end # Unparser
