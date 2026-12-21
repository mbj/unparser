# frozen_string_literal: true

module Unparser
  module Writer
    include Generation, NodeHelpers

    # Prism does not take numbered parameters as declared, only in a block
    # that uses them. The newlines are for a heredoc in the source.
    NUMBERED_BLOCK_OPEN  = "proc {\n_9\n"
    NUMBERED_BLOCK_CLOSE = "\n}"
    NUMBERED_PARAMETER   = /\A_[1-9]\z/

    # Neither parser takes anonymous parameters as declared, only in a
    # method that has them, where local variables have to be assigned
    FORWARDED = AST::ANONYMOUS_PARAMETERS.values.to_set.freeze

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
      forwarded, local_variables = scope_variables
      wrappers = scope_wrappers(forwarded:, local_variables:)

      wrapped = wrappers.reverse.reduce(source) { |inner, (open, close)| "#{open}#{inner}#{close}" }
      parsed  = parse_source(parser_declaring(local_variables), wrapped)

      # The source is last in the body of a method and of a block alike
      node.eql?(wrappers.reduce(parsed) { |outer, _wrapper| outer.children.last.children.last })
    rescue Parser::SyntaxError
      false
    end

    def scope_variables
      local_variable_scope.local_variables_for_node(node).partition { |name| FORWARDED.include?(name) }
    end

    # Outermost first
    def scope_wrappers(forwarded:, local_variables:)
      wrappers = []
      wrappers << forwarding_method(forwarded:, local_variables:) if forwarded.any?
      wrappers << [NUMBERED_BLOCK_OPEN, NUMBERED_BLOCK_CLOSE] if local_variables.include?(:_1)
      wrappers
    end

    def forwarding_method(forwarded:, local_variables:)
      assignments = local_variables.grep_v(NUMBERED_PARAMETER) { |name| "#{name} = " }.join

      ["def _(#{forwarded.join(', ')})\n#{assignments}nil\n", "\nend"]
    end

    def parser_declaring(local_variables)
      parser = Unparser.parser
      local_variables.each { |local_variable| parser.declare_local_variable(local_variable) }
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
