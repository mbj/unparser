# frozen_string_literal: true

module Unparser
  class Emitter
    # Dynamic symbol literal emitter
    class DSym < self
      handle :dsym

    private

      # A line after a newline is part of the symbol, so it gets no indent
      def dispatch
        write(':"')
        buffer.root_indent do
          children.each do |child|
            buffer.record_node(child) { emit_child(child) }
          end
          write('"')
        end
      end

      def emit_child(child)
        case child.type
        when :str
          emit_str_child(child)
        when :begin
          write_interpolation(child.children)
        else
          write('#')
          visit(child)
        end
      end

      def emit_str_child(value)
        string = value.children.first
        if string.end_with?("\n")
          write(escape_unicode(string.inspect[1..-4]))
          end_line
        else
          write(escape_unicode(string.inspect[1..-2]))
        end
      end
    end
  end
end
