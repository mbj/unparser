# frozen_string_literal: true

module Unparser
  class Emitter
    # Emitter for case matches
    class CaseMatch < self

      handle :case_match

      children :target

      define_group :patterns, 1..-2

    private

      def else_branch
        children.last
      end

      def dispatch
        write('case ')
        visit(target)
        nl
        patterns.each(&method(:visit))
        nl unless buffer.fresh_line?
        emit_else_branch
        k_end
      end

      def emit_else_branch
        return unless else_branch

        if n_empty_else?(else_branch)
          buffer.record_node(else_branch) { write('else') }
        else
          write('else')
          emit_body(else_branch)
        end
        nl unless buffer.fresh_line?
      end

    end # CaseMatch
  end # Emitter
end # Unparser
