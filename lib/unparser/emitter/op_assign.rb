# frozen_string_literal: true

module Unparser
  class Emitter

    # Base class for and and or op-assign
    class BinaryAssign < self
      children :target, :expression

      MAP = {
        and_asgn: '&&=',
        or_asgn:  '||='
      }.freeze

      handle(*MAP.keys)

      def emit_command
        emit_target
        visit_command(expression)
      end

    private

      def dispatch
        emit_target
        visit_assigned(expression)
      end

      def emit_target
        emitter(target).emit_mlhs
        write(' ', MAP.fetch(node.type), ' ')
      end

    end # BinaryAssign

    # Emitter for op assign
    class OpAssign < self
      handle :op_asgn

      children :target, :operator, :value

      def emit_command
        emit_target
        visit_command(value)
      end

    private

      def dispatch
        emit_target
        visit_assigned(value)
      end

      def emit_target
        emitter(first_child).emit_mlhs
        emit_operator
      end

      def emit_operator
        write(' ', operator.to_s, '= ')
      end

    end # OpAssign
  end # Emitte
end # Unparser
