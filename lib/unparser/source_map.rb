# frozen_string_literal: true

module Unparser
  # Maps AST nodes to the ranges of generated source they were written to
  #
  # Ranges are exclusive and count characters, not bytes, so
  # `source[entry.generated_range]` is the text written for a node.
  # A range runs from the first to the last character of the node's
  # own output: indentation, comments and newlines around it are left
  # out.
  #
  # Most nodes have one entry. A heredoc has two: its opening
  # (`<<-HEREDOC`) and its body, which ends with the terminator.
  #
  # A heredoc body is written after the line its opening is on, so it
  # can land inside the range of a node that spans that line break,
  # even one that is not the heredoc's parent.
  class SourceMap
    include Adamantium, Anima.new(:entries)

    # Mapping from one AST node to a range in the generated source
    class Entry
      include Adamantium, Anima.new(:node, :generated_range)
    end # Entry

    # Return the entries for a node
    #
    # Nodes are matched by identity, not by structural equality, so
    # two equal nodes at different places in the AST keep their own
    # entries.
    #
    # @param [Parser::AST::Node] node
    #
    # @return [Array<Entry>]
    #
    # @api public
    def for_node(node)
      index.fetch(node, EMPTY_ARRAY)
    end

  private

    def index
      index = entries.each_with_object({}.compare_by_identity) do |entry, entries_by_node|
        (entries_by_node[entry.node] ||= []) << entry
      end

      # The arrays are returned by #for_node, so they must not change
      index.each_value(&:freeze)
    end
    memoize :index
  end # SourceMap
end # Unparser
