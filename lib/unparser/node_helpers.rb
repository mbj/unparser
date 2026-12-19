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

    KEYWORD_OPERANDS = %i[
      break
      match_pattern_p
      next
      return
    ].to_set.freeze

    RANGES = %i[
      eflipflop
      erange
      iflipflop
      irange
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

    # Test if the node is written with `and` / `or`, not with `&&` / `||`
    def keyword_operator?(node)
      left, right = node.children

      KEYWORD_OPERANDS.include?(right.type) || keyword_left_operand?(node, left)
    end

    def keyword_left_operand?(node, left)
      case left.type
      when :or
        n_and?(node) || keyword_operator?(left)
      when :and
        keyword_operator?(left)
      when KEYWORD_OPERANDS, RANGES
        true
      else
        n_assignment?(left)
      end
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
      gvar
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
      match_pattern_p
      match_rest
      mlhs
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
