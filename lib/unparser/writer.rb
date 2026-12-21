# frozen_string_literal: true

module Unparser
  module Writer
    include Generation, NodeHelpers

    # Prism does not take numbered parameters as declared, only in a block
    # that uses them. The newlines are for a heredoc in the source.
    NUMBERED_BLOCK_OPEN  = "proc {\n_9\n"
    NUMBERED_BLOCK_CLOSE = "\n}"

    private_constant(*constants(false))

    # mutant:disable
    def self.included(descendant)
      descendant.class_eval do
        include Adamantium, Anima.new(:buffer, :comments, :explicit_encoding, :node, :local_variable_scope)

        extend DSL
      end
    end

  private

    # mutant:disable
    def emitter(node)
      buffer.record_nodes(
        Emitter.emitter(
          buffer:               buffer,
          comments:             comments,
          explicit_encoding:    explicit_encoding,
          local_variable_scope: local_variable_scope,
          node:                 node
        )
      )
    end

    # mutant:disable
    def round_trips?(source:)
      local_variables = local_variable_scope.local_variables_for_node(node)
      parser          = parser_declaring(local_variables)

      if local_variables.include?(:_1)
        block = parse_source(parser, "#{NUMBERED_BLOCK_OPEN}#{source}#{NUMBERED_BLOCK_CLOSE}")
        node.eql?(block.children.last.children.last)
      else
        node.eql?(parse_source(parser, source))
      end
    rescue Parser::SyntaxError
      false
    end

    # mutant:disable
    def parser_declaring(local_variables)
      parser = Unparser.parser
      local_variables.each { |local_variable| parser.declare_local_variable(local_variable) }
      parser
    end

    # mutant:disable
    def parse_source(parser, source)
      buffer = Buffer.new
      buffer.write_encoding(explicit_encoding) if explicit_encoding
      buffer.write(source)

      parser.parse(Unparser.buffer(buffer.content))
    end
  end # Writer
end # Unparser
