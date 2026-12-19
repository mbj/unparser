# frozen_string_literal: true

module Unparser
  class Emitter
    # Array literal emitter
    class Array < self
      handle :array

    private

      def dispatch
        parentheses('[', ']') do
          delimited(children)
        end
      end
    end # Array
  end # Emitter
end # Unparser
