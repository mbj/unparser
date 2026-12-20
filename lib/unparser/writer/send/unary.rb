# frozen_string_literal: true

module Unparser
  module Writer
    class Send
      # Writer for unary sends
      class Unary < self
        MAP = {
          '-@': '-',
          '+@': '+'
        }.freeze

        NUMERIC = %i[int float rational complex].to_set.freeze

        private_constant(*constants(false))

        def dispatch
          if parenthesized?
            write('not')
            parentheses { visit(receiver) }
          elsif literal_sign?
            writer_with(Regular, node:).dispatch
          else
            write(operator)
            visit(receiver)
          end
        end

      private

        def operator
          if n_flipflop?(receiver) || negated_rescue?(node)
            'not '
          elsif positive_integer?
            '++'
          else
            MAP.fetch(selector, selector).to_s
          end
        end

        def parenthesized?
          n_and?(receiver) || n_or?(receiver) || n_match_pattern_p?(receiver) || negated_operator?
        end

        # Test if `!` would only negate the left operand
        def negated_operator?
          return false unless selector.equal?(:!)

          n_match_with_lvasgn?(receiver) ||
            (n_send?(receiver) && BINARY_OPERATORS.include?(receiver.children.fetch(1)))
        end

        # Test if the operator would be read as the sign of the number
        def literal_sign?
          MAP.key?(selector) && NUMERIC.include?(receiver.type) && !positive_integer?
        end

        # `+1` is an integer, but `++1` calls +@ on one
        def positive_integer?
          n_int?(receiver) && selector.equal?(:+@)
        end
      end # Unary
    end # Send
  end # Writer
end # Unparser
