# frozen_string_literal: true

module Unparser
  class Emitter
    # Dynamic execute string literal emitter
    class XStr < self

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
          write(child.children.first)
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

      def escape_xstr(input)
        input.chars.map do |char|
          if char.eql?('`')
            '\\`'
          else
            char
          end
        end.join
      end

      def emit_begin(component)
        write('#{')
        visit(Util.one(component.children)) if component.children.any?
        write('}')
      end
    end # XStr
  end # Emitter
end # Unparser
