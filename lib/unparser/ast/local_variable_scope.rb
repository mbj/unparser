# frozen_string_literal: true

module Unparser
  class AST
    # Calculated local variable scope for a given node
    class LocalVariableScope
      include Adamantium, Anima.new(:static_local_variables, :node)

      # Initialize object
      #
      # @param [Parser::AST::Node] node
      #
      # @return [undefined]
      #
      # mutant:disable
      def initialize(*arguments)
        super

        items = []

        LocalVariableScopeEnumerator.each(
          node:  node,
          stack: static_local_variables.dup
        ) { |*scope| items << scope }

        @items = items
      end

      # Test if local variable was first at given assignment
      #
      # @param [Parser::AST::Node] node
      #
      # @return [Boolean]
      #
      # @api private
      #
      def first_assignment?(node)
        name = node.children.first
        match(node) do |current, before|
          current.include?(name) && !before.include?(name)
        end
      end

      # Test if local variable is defined for given node
      #
      # @param [Parser::AST::Node] node
      # @param [Symbol] name
      #
      # @return [Boolean]
      #
      # @api private
      #
      def local_variable_defined_for_node?(node, name)
        match(node) do |current|
          current.include?(name)
        end
      end

      # mutant:disable
      def local_variables_for_node(needle)
        @items.each do |node, current|
          return current if node.equal?(needle)
        end

        Set.new
      end

      # Test if local variables where first assigned in body and read by conditional
      #
      # @param [Parser::AST::Node] body
      # @param [Parser::AST::Node] condition
      #
      # @api private
      #
      def first_assignment_in?(left, right)
        condition_reads = AST.local_variable_reads(right)

        candidates = AST.local_variable_assignments(left).select do |node|
          condition_reads.include?(node.children.first)
        end

        candidates.any?(&public_method(:first_assignment?))
      end

    private

      def match(needle)
        @items.each do |node, current, before|
          return yield(current, before) if node.equal?(needle)
        end
      end

    end # LocalVariableScope

    # Local variable scope enumerator
    class LocalVariableScopeEnumerator
      include Enumerable

      NAMED_CAPTURE = /\(\?<([[:word:]]+)>/

      private_constant(*constants(false))

      # Initialize object
      #
      # @return [undefined]
      #
      # @api private
      #
      def initialize(stack:)
        @stack = [stack]
      end

      # Enumerate each node with its local variable scope
      def self.each(node:, stack:, &)
        new(stack: stack).each(node: node, &)
      end

      # Enumerate local variable scope scope
      #
      # @return [self]
      #   if block given
      #
      # @return [Enumerator<Array<Symbol>>>]
      #   otherwise
      #
      # @api private
      #
      def each(node:, &)
        visit(node, &)
      end

    private

      def current
        @stack.last
      end

      def visit(node, &block)
        return visit_block(node, &block) if INHERIT_NODES.include?(node.type)

        before = current.dup
        enter(node)
        yield node, current.dup, before
        node.children.each do |child|
          visit(child, &block) if child.instance_of?(Parser::AST::Node)
        end
        leave(node)
      end

      # The call a block is passed to is not in the scope of the block
      def visit_block(node, &)
        call, parameters, body = node.children

        visit(call, &)
        before = current.dup
        push_inherit
        define_block_parameters(node)
        yield node, current.dup, before
        visit(parameters, &) if node.type.equal?(:block)
        visit(body, &) if body
        pop
      end

      def enter(node)
        case node.type
        when RESET_NODES
          push_reset
        when ASSIGN_NODES
          value = node.children.first and define(value)
        when :match_with_lvasgn
          define_named_captures(node.children.first)
        end
      end

      # Define the parameters of a block that does not declare them
      def define_block_parameters(node)
        _send, parameters = node.children

        case node.type
        when :itblock
          define(parameters)
        when :numblock
          1.upto(parameters) { |number| define(:"_#{number}") }
        end
      end

      def define_named_captures(regexp)
        *strings, _options = regexp.children

        strings.each do |str|
          str.children.first.scrub.scan(NAMED_CAPTURE) { |name,| define(name.to_sym) }
        end
      end

      def leave(node)
        pop if RESET_NODES.include?(node.type)
      end

      def define(name)
        current << name
      end

      def push_reset
        @stack << Set.new
      end

      def push_inherit
        @stack << current.dup
      end

      def pop
        @stack.pop
      end

    end # LocalVariableScopeEnumerator
  end # AST
end # Unparser
