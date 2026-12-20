# frozen_string_literal: true

module Unparser
  class Emitter
    # Range emitters
    class Range < self
      TOKENS = {
        irange: '..',
        erange: '...'
      }.freeze

      STRINGS = %i[str dstr].to_set.freeze
      SYMBOLS = %i[sym dsym].to_set.freeze

      WORD = /\A[^\s\\\[\]]+\z/

      private_constant(*constants(false))

      handle(*TOKENS.keys)

      children :begin_node, :end_node

    private

      def dispatch
        visit_bound(begin_node) if begin_node
        write(TOKENS.fetch(node.type))
        visit_end_node(end_node) if end_node
      end

      def visit_end_node(node)
        write(' ') if n_range?(node)
        visit_bound(node)
      end

      # In a pattern, only an array of words is an array
      def visit_bound(node)
        if n_array?(node) && (words?(node, STRINGS) || words?(node, SYMBOLS))
          writer_with(Writer::Array, node:).emit_compact
        else
          visit(node)
        end
      end

      def words?(array, types)
        array.children.all? { |child| types.include?(child.type) && word?(child.children) }
      end

      # A word is a string or a single interpolation
      def word?(parts)
        return false unless parts.one?

        part = parts.first
        part.instance_of?(Parser::AST::Node) ? n_begin?(part) : WORD.match?(part)
      end

    end # Range
  end # Emitter
end # Unparser
