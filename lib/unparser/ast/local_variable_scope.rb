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

        items = {}.compare_by_identity

        LocalVariableScopeEnumerator.each(
          node:  node,
          stack: static_local_variables.dup
        ) { |node, current, before| items[node] = [current, before] unless items.key?(node) }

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
        current, = @items.fetch(needle) { return Set.new }
        current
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
        current, before = @items.fetch(needle) { return false }
        yield(current, before)
      end

    end

    # Local variable scope enumerator
    class LocalVariableScopeEnumerator
      include Enumerable

      NAMED_CAPTURE = /\(\?<([[:word:]]+)>/
      METHOD_NODES  = %i[def defs].to_set.freeze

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

      # A frozen copy of the current scope, made again only after it changes
      def snapshot
        @snapshot ||= current.dup.freeze
      end

      def visit(node, &block)
        return visit_block(node, &block) if INHERIT_NODES.include?(node.type)

        before = snapshot
        enter(node)
        yield node, snapshot, before
        node.children.each do |child|
          visit(child, &block) if child.instance_of?(Parser::AST::Node)
        end
        leave(node)
      end

      # The call a block is passed to is not in the scope of the block
      def visit_block(node, &)
        call, parameters, body = node.children

        visit(call, &)
        before = snapshot
        push_inherit
        define_block_parameters(node)
        yield node, snapshot, before
        visit(parameters, &) if node.type.equal?(:block)
        visit(body, &) if body
        pop
      end

      def enter(node)
        case node.type
        when RESET_NODES
          push_reset
          define_anonymous_parameters(node) if METHOD_NODES.include?(node.type)
        when ASSIGN_NODES
          value = node.children.first and define(value)
        when :match_with_lvasgn
          define_named_captures(node.children.first)
        end
      end

      # Of def and defs, whose nodes can leave out the body when built by hand
      def define_anonymous_parameters(node)
        node.children.fetch(node.type.equal?(:def) ? 1 : 2).children.each do |parameter|
          name = ANONYMOUS_PARAMETERS[parameter.type]
          define(name) if name && parameter.children.first.nil?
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
        @snapshot = nil
        current << name
      end

      def push_reset
        @snapshot = nil
        @stack << Set.new
      end

      def push_inherit
        @stack << current.dup
      end

      def pop
        @snapshot = nil
        @stack.pop
      end

    end
  end
end
