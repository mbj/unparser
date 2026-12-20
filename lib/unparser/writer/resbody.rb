# frozen_string_literal: true

module Unparser
  module Writer
    # Writer for rescue bodies
    class Resbody
      include Writer

      OPERATORS = {
        csend: '&.',
        send:  '.'
      }.freeze

      children :exception, :assignment, :body

      def emit_postcontrol
        if body
          buffer.write(' ')
          write('rescue ')
          visit(body)
        else
          nl
          write('rescue')
        end
      end

      def emit_regular
        write('rescue')
        emit_exception
        emit_assignment
        emit_optional_body(body)
      end

    private

      def emit_exception
        return unless exception

        ws
        buffer.record_node(exception) do
          delimited(exception.children) { |node| emit_exception_class(node) }
        end
      end

      # An `if` right after `rescue` is a modifier
      def emit_exception_class(node)
        if n_if?(node)
          emitter(node).emit_ternary
        else
          visit(node)
        end
      end

      def emit_assignment
        return unless assignment

        write(' => ')

        buffer.record_node(assignment) { emit_assignment_target }
      end

      def emit_assignment_target
        case assignment.type
        when :send, :csend
          write_send_assignment
        when :indexasgn
          write_index_assignment
        else
          visit(assignment)
        end
      end

      def write_send_assignment
        details = NodeDetails::Send.new(assignment)

        visit(details.receiver)
        write(OPERATORS.fetch(assignment.type))
        write(details.non_assignment_selector)
      end

      def write_index_assignment
        receiver, *indexes = assignment.children
        visit(receiver)
        write('[')
        delimited(indexes)
        write(']')
      end
    end # Resbody
  end # Writer
end # Unparser
