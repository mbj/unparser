# frozen_string_literal: true

module Unparser
  class Emitter
    # Emitter for multiple assignment nodes
    class MASGN < self
      handle :masgn

      children :target, :source

      def emit_command
        visit(target)
        write(' = ')
        visit_command(source)
      end

    private

      def dispatch
        visit(target)
        write(' = ')
        visit_value(source)
      end
    end # MLHS
  end # Emitter
end # Unaprser
