# frozen_string_literal: true

module Unparser
  class Emitter
    # Emitter for flip flops
    class FlipFlop < self
      MAP = {
        iflipflop: '..',
        eflipflop: '...'
      }.freeze

      handle(*MAP.keys)

      children :left, :right

    private

      def dispatch
        visit(left) if left
        write(MAP.fetch(node.type))

        if right
          visit(right)
        else
          write(';')
        end
      end
    end # FlipFLop
  end # Emitter
end # Unparser
