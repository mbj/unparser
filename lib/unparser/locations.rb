# frozen_string_literal: true

module Unparser
  # Maps AST nodes to the locations of their tokens in generated source
  #
  # The generated source is parsed again, and each node is paired with
  # the node at the same place in the parsed AST. Its location is the
  # one the parser computed for that node: a `Parser::Source::Map`
  # with the node's expression and its tokens, such as the selector
  # and dot of a call or the keyword and end of a `def`.
  #
  # The static local variables passed to unparse are declared when the
  # source is parsed again, so a local variable that is one only through
  # them is parsed as one. A subtree whose local variables are assigned
  # outside of it needs them passed this way. An explicit encoding is
  # written as a magic comment in front of it, as Writer#round_trips?
  # does, so its strings parse as they were written. A numbered parameter
  # among the static local variables puts the source in a block, as Prism
  # does not take one as declared. Source that starts with a byte order
  # mark gets neither, as the parser reads the encoding from the mark.
  # The parser counts positions in the source as it reads it, after that
  # comment or the start of that block and in its encoding, so
  # each range is moved to count characters of the generated source and
  # to point into a buffer holding it, which reads each \r\n as \n.
  #
  # A node object used at more than one place in the AST has a location
  # for each of them, in the order they were written. A location without
  # an expression has no range to order it by, so those come last.
  #
  # Pairing stops where the two ASTs differ, so a node of such a
  # subtree has no location. Unparser generates source that parses back
  # to the same AST, so they differ only for an AST the parser would
  # not build. Source that does not parse on its own, like `foo(...)`
  # outside of a method that takes `...`, a string that is not valid in
  # its encoding, or source in an encoding that is not ASCII compatible,
  # which the parser reads as something else entirely, or that the
  # parsed source does not convert back to, like UTF8-MAC, has no
  # locations at all.
  class Locations
    include Adamantium, Anima.new(:index)

    BYTE_ORDER_MARK = "\uFEFF".b.freeze

    NUMBERED_PARAMETER = /\A_[1-9]\z/

    # The newline before the end is for a heredoc in the source
    BLOCK_OPEN  = "proc {\n"
    BLOCK_CLOSE = "\n}"

    private_constant(*constants(false))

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
      header, footer = surroundings(ast, source)
      # The parser changes the encoding of a string that is not frozen
      content        = (header + source + footer).freeze
      index          = {}.compare_by_identity
      parsed         = parse(ast, content, footer)
      positions      = positions(parsed, content, characters(header, source)) if parsed

      if positions
        pair(ast.node, parsed, index)
        relocate(index, positions, source)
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

    # What the parser is given before and after the source: the magic
    # comment for the AST's explicit encoding, if it has one, and a block
    # around the source if a static local variable is a numbered parameter,
    # as Prism takes it for a local variable only in a block.
    #
    # Source that starts with a byte order mark gets neither. The parser reads
    # the encoding from the mark, which is only valid at the very start.
    def self.surroundings(ast, source)
      return [EMPTY_STRING, EMPTY_STRING] if source.b.start_with?(BYTE_ORDER_MARK)

      buffer = Buffer.new
      buffer.write_encoding(ast.explicit_encoding) if ast.explicit_encoding
      header = buffer.content

      if ast.static_local_variables.any?(NUMBERED_PARAMETER)
        [header + BLOCK_OPEN, BLOCK_CLOSE]
      else
        [header, EMPTY_STRING]
      end
    end
    private_class_method :surroundings

    # The encoding the parser reads the source in: that of its magic
    # comment, if it has one. The parser looks for the comment in the
    # bytes of the source, as a line in another encoding could not be
    # matched.
    def self.source_encoding(source)
      Parser::Source::Buffer.recognize_encoding(source.b) || source.encoding
    end
    private_class_method :source_encoding

    # Move the locations out of the parsed source, which may start with
    # a magic comment, into a buffer of the generated source alone, and
    # order the locations of each node as written
    def self.relocate(index, positions, source)
      buffer = Parser::Source::Buffer.new('(string)')
      buffer.raw_source = source

      index.transform_values! do |locations|
        relocated = locations.map { |location| move(location, buffer, positions) }

        # A node used at more than one place is visited in the order of
        # the AST, which is not always the order it was written in. The
        # same node can be written with tokens at one place and without
        # them at another, as empty arguments are, so a location without
        # an expression has no range to order it by.
        with_expression, without_expression = relocated.partition(&:expression)

        # The arrays are returned by #for_node, so they must not change
        with_expression.sort_by(&:expression).concat(without_expression).freeze
      end
    end
    private_class_method :relocate

    # The parser counts positions in characters of the source it read,
    # which it converts from the encoding of a magic comment to UTF-8,
    # or reads as bytes when that encoding is binary, and in which it
    # reads each \r\n as \n, as every Parser::Source::Buffer does. So for
    # each position in the parsed source, this finds the bytes it stands
    # for in what the parser was given, then the character of the
    # generated source at those bytes, with \r\n read as \n too. A position
    # inside a character of the generated source, which only an encoding
    # that splits its characters differently could give, is moved to where
    # that character starts.
    #
    # Converting the parsed source back must give the bytes the parser
    # was given, or the positions would drift. An encoding like UTF8-MAC
    # does not convert back to the same bytes, and gives no positions.
    def self.positions(parsed, content, characters)
      parsed_source = parsed.location.expression.source_buffer.source
      encoding      = encoding_converting_back(parsed_source, content)

      return unless encoding

      bytes = 0

      parsed_source.each_char.map do |character|
        position = characters.at(bytes)
        bytes += character.encode(encoding).bytesize
        position
      end << characters.at(bytes)
    end
    private_class_method :positions

    # The encoding the parser read the content in, if the parsed source
    # converts back to the content's bytes in it
    def self.encoding_converting_back(parsed_source, content)
      encoding = source_encoding(content)
      encoding if parsed_source.encode(encoding).b.eql?(content.gsub("\r\n", "\n").b)
    end
    private_class_method :encoding_converting_back

    # The position of the character each byte of the source belongs to,
    # with \r\n read as \n, and the length of the source after its last
    # byte. The bytes of the header, which no node is in, come first.
    def self.characters(header, source)
      source = source.gsub("\r\n", "\n")

      characters = source.each_char.with_index.flat_map do |character, position|
        [position] * character.bytesize
      end

      [*([nil] * header.bytesize), *characters, source.length]
    end
    private_class_method :characters

    # Parser::Source::Map has no way to replace all of its ranges, so a
    # copy gets each of them moved to the buffer
    def self.move(location, buffer, positions)
      copy = location.dup

      location.to_hash.each do |name, range|
        next unless range

        copy.instance_variable_set(
          :"@#{name}",
          Parser::Source::Range.new(buffer, positions.fetch(range.begin_pos), positions.fetch(range.end_pos))
        )
      end

      copy.freeze
    end
    private_class_method :move

    # The locations point into a buffer of the generated source, which
    # cannot hold a string that is not valid in its encoding, even where
    # a magic comment would let it parse
    #
    # Returns the node in the block around the source, if it has one.
    def self.parse(ast, source, footer)
      return unless source.valid_encoding?

      parser = Unparser.parser
      ast.static_local_variables.each do |local_variable|
        parser.declare_local_variable(local_variable)
      end

      parsed = parser.parse(Unparser.buffer(source))
      footer.eql?(BLOCK_CLOSE) ? parsed.children.last : parsed
    rescue Parser::SyntaxError, Parser::UnknownEncodingInMagicComment, EncodingError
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
