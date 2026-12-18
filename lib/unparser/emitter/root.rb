# frozen_string_literal: true

module Unparser
  class Emitter
    class Root < self
      END_NL = %i[class sclass module begin].freeze

      private_constant(*constants(false))

      def dispatch
        # The heredoc bodies flushed below are recorded on their own,
        # so they are left out of the root node's range.
        buffer.record_node(node) { emit_body(node, indent: false) }

        buffer.nl_flush_heredocs
        emit_eof_comments

        nl if END_NL.include?(node.type) && !buffer.fresh_line?
      end
    end # Root
  end # Emitter
end # Unparser
