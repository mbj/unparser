# frozen_string_literal: true

module Unparser
  module Writer
    # Writer for send
    class Send
      include Writer, Adamantium, Constants, Generation

      INDEX_ASSIGN    = :[]=
      INDEX_REFERENCE = :[]

      OPERATORS = {
        csend: '&.',
        send:  '.'
      }.freeze

      # Whether each selector parses as a constant. Parsing one costs more
      # than the rest of writing the call, and the answer depends on the
      # selector alone. It holds at most CONSTANT_SELECTORS_LIMIT selectors,
      # and starts again when full, as a selector can be a dynamic symbol
      # that only this would keep.
      CONSTANT_SELECTORS       = {} # rubocop:disable Style/MutableConstant
      CONSTANT_SELECTORS_LIMIT = 10_000

      private_constant(*constants(false))

      children :receiver, :selector

      def dispatch
        effective_writer.dispatch
      end

      def emit_mlhs
        effective_writer.emit_send_mlhs
      end

      def emit_command
        effective_writer.emit_send_command
      end

      def emit_send_command
        dispatch
      end

      def emit_selector
        write(details.string_selector)
      end

    private

      def effective_writer
        writer_with(effective_writer_class, node:)
      end
      memoize :effective_writer

      def effective_writer_class
        if details.binary_syntax_allowed?
          Binary
        elsif details.selector_unary_operator? && n_send?(node) && arguments.empty?
          Unary
        elsif write_as_attribute_assignment?
          AttributeAssignment
        else
          Regular
        end
      end

      def write_as_attribute_assignment?
        details.assignment_operator?
      end

      def emit_operator
        write(OPERATORS.fetch(node.type))
      end

      def emit_arguments
        if arguments.empty?
          write('()') if receiver.nil? && avoid_clash?
        else
          emit_normal_arguments
        end
      end

      def arguments
        details.arguments
      end

      def emit_normal_arguments
        parentheses { delimited(arguments) }
      end

      def avoid_clash?
        local_variable_clash? || parses_as_constant?
      end

      def local_variable_clash?
        local_variable_scope.local_variable_defined_for_node?(node, selector)
      end

      def parses_as_constant?
        CONSTANT_SELECTORS.fetch(selector) do
          constant = n_const?(parse_selector)

          CONSTANT_SELECTORS.clear if CONSTANT_SELECTORS.size >= CONSTANT_SELECTORS_LIMIT
          CONSTANT_SELECTORS[selector] = constant
        end
      end

      def parse_selector
        Unparser
          .parse_ast_either(selector.name)
          .fmap(&:node)
          .from_right do
            fail InvalidNodeError.new("Invalid selector for send node: #{selector.inspect}", node)
          end
      end

      def details
        NodeDetails::Send.new(node)
      end
      memoize :details

      def emit_send_regular(node)
        if n_send?(node)
          writer_with(Regular, node:).dispatch
        else
          visit(node)
        end
      end
    end # Send
  end # Writer
end # Unparser
