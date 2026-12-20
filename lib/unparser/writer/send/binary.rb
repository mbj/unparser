# frozen_string_literal: true

module Unparser
  module Writer
    class Send
      # Writer for binary sends
      class Binary < self
        def dispatch
          visit(receiver)
          emit_operator
          emit_right
        end

      private

        def emit_operator
          write(' ', details.string_selector, ' ')
        end

        # Other calls are written with a dot, as `a - b - c` is not `a - b.-(c)`
        def emit_right
          right = children.fetch(2)

          if setter?(right) || unary_operation?(right)
            visit(right)
          else
            emit_send_regular(right)
          end
        end

      end # Binary
    end # Send
  end # Writer
end # Unparser
