# frozen_string_literal: true

module Unparser
  # rubocop:disable-next Metrics/ModuleLength
  module NodeHelpers
    ASSIGNMENTS = %i[
      and_asgn
      casgn
      cvasgn
      gvasgn
      indexasgn
      ivasgn
      lvasgn
      op_asgn
      or_asgn
    ].to_set.freeze

    # Nodes a string can interpolate without braces, as in `"#@a"`
    FLAT_INTERPOLATION = %i[
      back_ref
      cvar
      gvar
      ivar
      nth_ref
    ].to_set.freeze

    # Nodes that bind weaker than `&&` / `||`
    KEYWORD_OPERANDS = %i[
      break
      eflipflop
      erange
      iflipflop
      irange
      match_pattern
      match_pattern_p
      next
      return
    ].to_set.freeze

    private_constant(*constants(false))

    # Helper for building nodes
    #
    # @param [Symbol] type
    # @param [Parser::AST::Node] children
    #
    # @return [Parser::AST::Node]
    #
    # @api private
    def s(type, *children)
      Parser::AST::Node.new(type, children)
    end

    # Helper for building nodes
    #
    # @param [Symbol] type
    #
    # @return [Parser::AST::Node]
    # @param [Array] children
    #
    # @api private
    def n(type, children = [])
      Parser::AST::Node.new(type, children)
    end

    def n?(type, node)
      node.type.equal?(type)
    end

    def n_flipflop?(node)
      n_iflipflop?(node) || n_eflipflop?(node)
    end

    def n_assignment?(node)
      ASSIGNMENTS.include?(node.type) || setter?(node)
    end

    def setter?(node)
      return false unless n_send?(node) || n_csend?(node)

      selector = node.children.fetch(1)

      selector.end_with?('=') && !Constants::BINARY_OPERATORS.include?(selector)
    end

    # Test if node negates a rescue modifier
    #
    # Only the body of an endless method parses to one, as in
    # `def a = not b rescue c`.
    def negated_rescue?(node)
      receiver, selector = node.children

      selector.equal?(:!) && (n_rescue?(receiver) || negated_rescue?(receiver))
    end

    # Test if the node is written as a statement, which is no valid argument
    def statement?(node)
      case node.type
      when :masgn, :match_pattern, :match_pattern_p
        true
      when :return, :break, :next
        node.children.any?
      when :and, :or
        keyword_operator?(node)
      when :rescue
        statement?(node.children.fetch(1).children.last)
      else
        n_assignment?(node) && statement?(node.children.last)
      end
    end

    # Test if the node is written with `and` / `or`, not with `&&` / `||`
    def keyword_operator?(node)
      left, right = node.children

      KEYWORD_OPERANDS.include?(right.type) ||
        grouped_right_operand?(node, right) ||
        keyword_left_operand?(node, left)
    end

    # Test if the right operand would not stay one after `&&` / `||`
    #
    # As in `a and b || c`, where `&&` takes only `b`.
    def grouped_right_operand?(node, right)
      n_or?(right) || (n_and?(right) && n_and?(node))
    end

    def keyword_left_operand?(node, left)
      case left.type
      when :or
        n_and?(node) || keyword_operator?(left) || ends_with_assignment?(left)
      when :and
        keyword_operator?(left) || ends_with_assignment?(left)
      when KEYWORD_OPERANDS
        true
      else
        ends_with_assignment?(left)
      end
    end

    # Test if what follows the node would be read as part of a value
    #
    # As in `a && b = c`, `!b = c`, and `a + b = c`.
    def ends_with_assignment?(node)
      case node.type
      when :and, :or
        ends_with_assignment?(node.children.last)
      when :send
        setter?(node) || operand_ends_with_assignment?(node)
      else
        n_assignment?(node)
      end
    end

    def operand_ends_with_assignment?(node)
      if unary_operation?(node)
        ends_with_assignment?(node.children.first)
      else
        binary_operation?(node) && ends_with_assignment?(node.children.last)
      end
    end

    # Test if the call is one of an operator with one argument, as in `a + b`
    def binary_operation?(node)
      children = node.children

      children.length.equal?(3) && Constants::BINARY_OPERATORS.include?(children.fetch(1))
    end

    # Test if the call is one of an operator without arguments, as in `-a`
    def unary_operation?(node)
      children = node.children

      children.length.equal?(2) && Constants::UNARY_OPERATORS.include?(children.fetch(1))
    end

    def n_range?(node)
      n_irange?(node) || n_erange?(node)
    end

    %i[
      and
      arg
      args
      array
      array_pattern
      begin
      block
      cbase
      const
      csend
      dstr
      eflipflop
      empty_else
      erange
      ensure
      hash
      hash_pattern
      if
      iflipflop
      in_pattern
      int
      irange
      kwarg
      kwargs
      kwsplat
      lambda
      lvar
      masgn
      match_pattern_p
      match_rest
      match_with_lvasgn
      mlhs
      nth_ref
      or
      pair
      rescue
      send
      shadowarg
      splat
      str
      sym
      xstr
    ].to_set.each do |type|
      name = "n_#{type}?"
      define_method(name) do |node|
        n?(type, node)
      end
      private(name)
    end
  end # NodeHelpers
end # Unparser
