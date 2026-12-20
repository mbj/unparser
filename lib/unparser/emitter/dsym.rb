# frozen_string_literal: true

module Unparser
  class Emitter
    # Dynamic symbol literal emitter
    class DSym < self
      handle :dsym

    private

      def dispatch
        write(':"')
        children.each do |child|
          buffer.record_node(child) { emit_child(child) }
        end
        write('"')
      end

      def emit_child(child)
        case child.type
        when :str
          emit_str_child(child)
        when :begin
          emit_begin_child(child)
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

      def emit_begin_child(component)
        write('#{')
        visit(Util.one(component.children)) if component.children.any?
        write('}')
      end
    end # DSym
  end # Emitter
end # Unparser
