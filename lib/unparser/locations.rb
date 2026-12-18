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
  # Pairing stops where the two ASTs differ, so a node of such a
  # subtree has no location. Unparser generates source that parses back
  # to the same AST, so they differ only for an AST the parser would
  # not build, or for a local variable that is one only through the
  # static local variables passed to unparse.
  class Locations
    include Adamantium, Anima.new(:index)

    # Build the locations of an AST from its generated source
    #
    # @param [Parser::AST::Node, nil] node
    # @param [String] source
    #   the source generated for the node
    #
    # @return [Locations]
    #
    # @api private
    def self.build(node, source)
      index = {}.compare_by_identity
      pair(node, Unparser.parse(source), index) if node

      new(index: index.freeze)
    end

    # Return the location of a node
    #
    # Nodes are matched by identity, not by structural equality, so
    # two equal nodes at different places in the AST keep their own
    # locations.
    #
    # @param [Parser::AST::Node] node
    #
    # @return [Parser::Source::Map, nil]
    #
    # @api public
    def for_node(node)
      index[node]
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
    # @param [Parser::AST::Node] node
    #
    # @return [Hash{Symbol => Array(Parser::Source::Range, Parser::Source::Range)}]
    #   the original and the generated range of each token, by name
    #
    # @api public
    def token_pairs(node)
      original  = node.location
      generated = for_node(node)
      return EMPTY_HASH unless original && generated

      original_ranges = original.to_hash

      generated.to_hash.each_with_object({}) do |(name, range), pairs|
        original_range = original_ranges[name]
        pairs[name] = [original_range, range].freeze if original_range && range
      end.freeze
    end

    def self.pair(node, parsed, index)
      return unless shape(node).eql?(shape(parsed))

      index[node] = parsed.location

      node.children.zip(parsed.children) do |child, parsed_child|
        pair(child, parsed_child, index) if child.instance_of?(Parser::AST::Node)
      end
    end
    private_class_method :pair

    # A node's type and the values of its children, with each child
    # node standing in as its class. Two nodes of the same shape have
    # their child nodes at the same places, so those can be paired.
    def self.shape(node)
      children = node.children.map do |child|
        child.instance_of?(Parser::AST::Node) ? Parser::AST::Node : child
      end

      [node.type, children]
    end
    private_class_method :shape
  end # Locations
end # Unparser
