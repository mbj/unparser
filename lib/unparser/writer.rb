# frozen_string_literal: true

module Unparser
  module Writer
    include Generation, NodeHelpers

    # Prism does not take numbered parameters as declared, only in a block
    # that uses them. The newlines are for a heredoc in the source.
    NUMBERED_BLOCK_OPEN  = "proc {\n_9\n"
    NUMBERED_BLOCK_CLOSE = "\n}"

    # Neither parser takes anonymous parameters as declared, only in a
    # method that has them, where local variables have to be assigned
    FORWARDED          = AST::ANONYMOUS_PARAMETERS.values.freeze
    NUMBERED_PARAMETER = /\A_[1-9]\z/

    private_constant(*constants(false))

    # mutant:disable
    def self.included(descendant)
      descendant.class_eval do
        include Adamantium, Anima.new(:buffer, :comments, :explicit_encoding, :node, :local_variable_scope)

        extend DSL
      end
    end

  private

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

      parsed = parse_source(parser_declaring(local_variables), wrap(source, local_variables))
      parsed = unwrap(parsed) if forwarding?(local_variables)
      parsed = unwrap(parsed) if local_variables.include?(:_1)

      node.eql?(parsed)
    rescue Parser::SyntaxError
      false
    end

    def wrap(source, local_variables)
      source = "#{NUMBERED_BLOCK_OPEN}#{source}#{NUMBERED_BLOCK_CLOSE}" if local_variables.include?(:_1)
      forwarding?(local_variables) ? forwarding_method(source, local_variables) : source
    end

    # Without the allocations of Set#intersect?, as most nodes have no forwarding
    def forwarding?(local_variables)
      FORWARDED.any? { |name| local_variables.include?(name) }
    end

    # The source is last in the body of a method and of a block alike
    def unwrap(node)
      node.children.last.children.last
    end

    def forwarding_method(source, local_variables)
      forwarded, others = local_variables.partition { |name| FORWARDED.include?(name) }
      assignments       = others.grep_v(NUMBERED_PARAMETER) { |name| "#{name} = " }.join

      "def _(#{forwarded.join(', ')})\n#{assignments}nil\n#{source}\nend"
    end

    def parser_declaring(local_variables)
      parser = Unparser.parser

      local_variables.each do |local_variable|
        parser.declare_local_variable(local_variable) unless FORWARDED.include?(local_variable)
      end

      parser
    end

    def parse_source(parser, source)
      buffer = Buffer.new
      buffer.write_encoding(explicit_encoding) if explicit_encoding
      buffer.write(source)

      parser.parse(Unparser.buffer(buffer.content))
    end
  end
end
