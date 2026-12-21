# frozen_string_literal: true

module Unparser

  # Holds the comments that remain to be emitted
  class Comments

    # Initialize object
    #
    # @param [Array] comments
    #
    # @return [undefined]
    #
    # @api private
    #
    def initialize(comments)
      @comments = comments.dup
    end

    # Consume the node
    #
    # @param [Parser::AST::Node] node
    #
    # @return [undefined]
    #
    # @api private
    #
    def consume(node)
      range = expression(node)
      @last_range_consumed = range if range
    end

    # Take end-of-line comments
    #
    # @return [Array]
    #
    # @api private
    #
    def take_eol_comments
      return EMPTY_ARRAY unless @last_range_consumed

      comments = take_up_to_line(@last_range_consumed.end.line)
      unshift_documents(comments)
    end

    # Take all remaining comments
    #
    # @return [Array]
    #
    # @api private
    #
    def take_all
      take_while { true }
    end

    # Take the comments that appear in the source before the node
    #
    # @param [Parser::AST::Node] node
    #
    # @return [Array]
    #
    # @api private
    #
    def take_before(node)
      take_before_range(expression(node))
    end

    # Take the comments that appear in the source before the end keyword of the node
    #
    # @param [Parser::AST::Node] node
    #
    # @return [Array]
    #
    # @api private
    #
    def take_before_end(node)
      take_before_range(end_keyword(node))
    end

  private

    # A node built without the parser has no location
    def expression(node)
      node.location&.expression
    end

    # Only the source maps of nodes that can have an end keyword know of it
    def end_keyword(node)
      location = node.location
      location.end if location.respond_to?(:end)
    end

    def take_before_range(range)
      return EMPTY_ARRAY unless range

      take_while { |comment| comment.location.expression.end_pos <= range.begin_pos }
    end

    def take_while
      number_to_take = @comments.index { |comment| !yield(comment) } || @comments.size
      @comments.shift(number_to_take)
    end

    def take_up_to_line(line)
      take_while { |comment| comment.location.line <= line }
    end

    def unshift_documents(comments)
      doc_comments, other_comments = comments.partition(&:document?)
      doc_comments.reverse_each { |comment| @comments.unshift(comment) }
      other_comments
    end

  end # Comments
end # Unparser
