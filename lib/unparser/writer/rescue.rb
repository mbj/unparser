# frozen_string_literal: true

module Unparser
  module Writer
    class Rescue
      include Writer, Adamantium

      children :body, :rescue_body

      define_group :rescue_bodies, 1..-2

      def emit_regular
        emit_optional_body(body)

        rescue_bodies.each { |body| emit_rescue_body(body) }

        if else_node
          write('else')
          emit_body(else_node)
        end
      end

      def emit_postcontrol
        return emit_command if body && (n_masgn?(body) || n_assignment?(body))

        emit_argument
      end

      def emit_argument
        visit(body) if body
        emit_modifier
      end

      def emit_command
        visit_command(body)
        emit_modifier
      end

    private

      def emit_modifier
        writer_with(Resbody, node: rescue_body).emit_postcontrol
      end

      def else_node
        children.last
      end

      def emit_rescue_body(node)
        writer_with(Resbody, node:).emit_regular
      end
    end # Rescue
  end # Writer
end # Unparser
