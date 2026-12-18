# frozen_string_literal: true

module Unparser
  # Maps AST nodes to the locations of their tokens in generated source
  #
  # The generated source is parsed again, and each node is paired with
  # the node at the same place in the parsed AST. Its location is the
  # one the parser computed for that node: a `Parser::Source::Map`
  # with the node's expression and its tokens, such as the selector
  # and dot of a call or the keyword and end of a `def`. The ranges
  # point into a source buffer holding the generated source.
  #
  # The static local variables passed to unparse are declared when the
  # source is parsed again, so a local variable that is one only through
  # them is parsed as one.
  #
  # A node object used at more than one place in the AST has a location
  # for each of them, in the order they were written.
  #
  # Pairing stops where the two ASTs differ, so a node of such a
  # subtree has no location. Unparser generates source that parses back
  # to the same AST, so they differ only for an AST the parser would
  # not build. Source that does not parse on its own, like `foo(...)`
  # outside of a method that takes `...` or a string that is not valid
  # in its encoding, has no locations at all.
  class Locations
    include Adamantium, Anima.new(:index)

    # Build the locations of an AST from its generated source
    #
    # @param [AST] ast
    # @param [String] source
    #   the source generated for the AST
    #
    # @return [Locations]
    #
    # @api private
    def self.build(ast, source)
      index  = {}.compare_by_identity
      parsed = parse(ast, source)
      pair(ast.node, parsed, index) if parsed

      index.each_value do |locations|
        # A node used at more than one place is visited in the order of
        # the AST, which is not always the order it was written in. Ranges
        # compare by where they begin. Every location of a node is for the
        # same node object, so either all of them have an expression or
        # none do, and nil compares equal to nil.
        locations.sort_by!(&:expression)

        # The arrays are returned by #for_node, so they must not change
        locations.freeze
      end

      new(index: index.freeze)
    end

    # Return the locations of a node
    #
    # Nodes are matched by identity, not by structural equality, so
    # two equal nodes at different places in the AST keep their own
    # locations. Most nodes have one location. A node object used at
    # more than one place has one for each, in the order they were
    # written.
    #
    # @param [Parser::AST::Node] node
    #
    # @return [Array<Parser::Source::Map>]
    #
    # @api public
    def for_node(node)
      index.fetch(node, EMPTY_ARRAY)
    end

    # Pair a node's tokens in the source it was parsed from with the same
    # tokens in the generated source
    #
    # Tokens are paired by their role, such as `selector` or `begin`,
    # so their text can differ: unparser may write `do` and `end` as `{`
    # and `}`. A token on only one side, like the `=` of an endless def
    # that is written with `end`, is left out. A node without a location
    # on either side, such as one built by hand, has no pairs.
    #
    # The pairs come in one hash for each location #for_node returns.
    #
    # @param [Parser::AST::Node] node
    #
    # @return [Array<Hash{Symbol => Array(Parser::Source::Range, Parser::Source::Range)}>]
    #   the original and the generated range of each token, by name
    #
    # @api public
    def token_pairs(node)
      original = node.location
      return EMPTY_ARRAY unless original

      original_ranges = original.to_hash

      for_node(node).map do |generated|
        generated.to_hash.each_with_object({}) do |(name, range), pairs|
          original_range = original_ranges[name]
          pairs[name] = [original_range, range].freeze if original_range && range
        end.freeze
      end.freeze
    end

    def self.parse(ast, source)
      parser = Unparser.parser
      ast.static_local_variables.each do |local_variable|
        parser.declare_local_variable(local_variable)
      end

      parser.parse(Unparser.buffer(source))
    rescue Parser::SyntaxError, EncodingError
      nil
    end
    private_class_method :parse

    def self.pair(node, parsed, index)
      return unless shape(node).eql?(shape(parsed))

      (index[node] ||= []) << parsed.location

      node.children.zip(parsed.children) do |child, parsed_child|
        pair(child, parsed_child, index) if child.is_a?(Parser::AST::Node)
      end
    end
    private_class_method :pair

    # A node's type and the values of its children, with each child
    # node standing in as Parser::AST::Node, whatever its subclass. Two
    # nodes of the same shape have their child nodes at the same places,
    # so those can be paired.
    def self.shape(node)
      children = node.children.map do |child|
        child.is_a?(Parser::AST::Node) ? Parser::AST::Node : child
      end

      [node.type, children]
    end
    private_class_method :shape
  end # Locations
end # Unparser
