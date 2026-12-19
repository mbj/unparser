# frozen_string_literal: true

module Unparser
  class Emitter

    # Emitter for super nodes
    class Super < self
      handle :super

      def emit_command
        return dispatch if children.empty?

        write('super ')
        delimited(children)
      end

    private

      def dispatch
        write('super')
        parentheses do
          delimited(children)
        end
      end

    end # Super

  end # Emitter
end # Unparser
