# frozen_string_literal: true

module Unparser
  class Emitter
    # Emitter for in pattern nodes
    class MatchAlt < self

      handle :match_alt

      children :left, :right

    private

      def dispatch
        visit_pattern(left)
        ws
        write('|')
        ws
        visit_pattern(right)
      end
    end # MatchAlt
  end # Emitter
end # Unparser
