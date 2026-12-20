# frozen_string_literal: true

module Unparser
  module Writer
    class Binary
      include Writer, Adamantium

      children :left, :right

      OPERATOR_TOKENS =
        {
          and: '&&',
          or:  '||'
        }.freeze

      KEYWORD_TOKENS =
        {
          and: 'and',
          or:  'or'
        }.freeze

      private_constant(*constants(false))

      # Write with `&&` / `||`, also in the operands, where `and` / `or`
      # are no valid syntax or take in less
      def emit_operator
        visit_value(left)
        emit_right(OPERATOR_TOKENS)
      end

      def dispatch
        visit(left)
        emit_right(keyword_operator?(node) ? KEYWORD_TOKENS : OPERATOR_TOKENS)
      end

    private

      def emit_right(tokens)
        write(' ', tokens.fetch(node.type), ' ')
        visit_value(right)
      end
    end # Binary
  end # Writer
end # Unparser
