# frozen_string_literal: true

require 'diff/lcs'
require 'diff/lcs/hunk'
require 'optparse'

require 'unparser/equalizer'
require 'unparser/adamantium'
require 'unparser/adamantium/method_builder'
require 'unparser/abstract_type'

require 'unparser/either'
require 'unparser/anima'
require 'unparser/anima/attribute'
require 'unparser/anima/error'

# Library namespace
module Unparser # rubocop:disable Metrics/ModuleLength
  # Builds an AST for what the parser gives the same one as another program
  #
  # These nodes are ones that parser never builds, so its AST still unparses
  # the way it did.
  module DistinctNodes
    KWSPLATS = %i[forwarded_kwrestarg kwsplat].to_set.freeze

    private_constant(*constants(false))

    # Keep the parentheses of `|(a)|`, which takes the first element of an
    # array and is not `|a|`
    #
    # @return [Parser::AST::Node]
    #
    # @api private
    def procarg0(argument)
      return super unless argument.type.equal?(:mlhs) && argument.children.map(&:type).eql?(%i[arg])

      argument.updated(:procarg0, [argument.updated(:begin)])
    end

    # Keep `[**a]` apart from `[{ **a }]`, as only the former is empty when
    # `a` is
    #
    # @return [Parser::AST::Node]
    #
    # @api private
    def array(begin_token, elements, end_token)
      # The parser gem has nil for the elements of an empty array
      last = elements&.last

      if last && only_kwsplats?(last)
        super(begin_token, [*elements[...-1], last.updated(:kwargs)], end_token)
      else
        super
      end
    end

  private

    def only_kwsplats?(node)
      node.type.equal?(:hash) &&
        node.location.begin.nil? &&
        node.children.all? { |child| KWSPLATS.include?(child.type) }
    end
  end

  # Unparser specific AST builder defaulting to modern AST format
  if Gem::Version.new(RUBY_VERSION) < '3.4'
    require 'parser/current'
    class Builder < Parser::Builders::Default
      include DistinctNodes

      modernize

      # mutant:disable
      def initialize
        super

        self.emit_file_line_as_literals = false
      end
    end
  else
    require 'prism'
    class Builder < Prism::Translation::Parser::Builder
      include DistinctNodes

      modernize

      # mutant:disable
      def initialize
        super

        self.emit_file_line_as_literals = false
      end

      # Join the parts of a regexp that an escaped newline continues after
      # the body of a heredoc. Prism splits it there, which it does nowhere
      # else, so without the heredoc no source parses to the same parts.
      #
      # @return [Parser::AST::Node]
      #
      # @api private
      #
      # rubocop:disable-next Metrics/ParameterLists
      def regexp_compose(begin_token, parts, end_token, options)
        # In place, as most regexps have nothing to join and need no copy
        parts.reject! { |part| part.type.equal?(:str) && part.children.first.empty? }
        join_continued(parts)

        super
      end

    private

      def join_continued(parts)
        (parts.length - 1).downto(1) do |index|
          left  = parts.fetch(index - 1)
          right = parts.fetch(index)

          parts[index - 1, 2] = join_strings(left, right) if continued?(left, right)
        end
      end

      def continued?(left, right)
        left.type.equal?(:str) && right.type.equal?(:str) && !left.children.first.end_with?("\n")
      end

      def join_strings(left, right)
        left.updated(
          nil,
          [left.children.first + right.children.first],
          location: Parser::Source::Map::Collection.new(nil, nil, join_exprs(left, right))
        )
      end
    end
  end

  PARSER_CLASS =
    if Gem::Version.new(RUBY_VERSION) < '3.4'
      Class.new(Parser::CurrentRuby) do
        def declare_local_variable(local_variable)
          static_env.declare(local_variable)
        end
      end
    else
      prism_translation_parser =
        # Prereleases of Ruby 4.1 already have its syntax, and report their
        # RUBY_VERSION as 4.1.0. Prism before 1.7 has no parser for it.
        if Gem::Version.new(RUBY_VERSION) >= '4.1' && Prism::Translation.const_defined?(:Parser41)
          Prism::Translation::Parser41
        elsif Gem::Version.new(RUBY_VERSION) >= '4.0'
          Prism::Translation::Parser40
        else
          Prism::Translation::Parser34
        end

      Class.new(prism_translation_parser) do
        def declare_local_variable(local_variable)
          (@local_variables ||= Set.new) << local_variable
        end

        def prism_options
          super.merge(scopes: [@local_variables.to_a])
        end
      end
    end

  EMPTY_STRING = ''.freeze
  EMPTY_ARRAY  = [].freeze

  private_constant(*constants(false) - %i[Adamantium AbstractType Anima Either Equalizer Memoizable])

  # Error raised when unparser encounters an invalid AST
  class InvalidNodeError < RuntimeError
    attr_reader :node

    def initialize(message, node)
      super(message)
      @node = node
      freeze
    end
  end

  # Error raised when unparser encounters AST it cannot generate source for that would parse to the same AST.
  class UnsupportedNodeError < RuntimeError
  end

  # Unparse an AST (and, optionally, comments) into a string
  #
  # @param [Parser::AST::Node, nil] node
  # @param [Array] comments
  # @param [Encoding, nil] explicit_encoding
  # @param [Set<Symbol>] static_local_variables
  #
  # @return [String]
  #
  # @raise InvalidNodeError
  #   if the node passed is invalid
  #
  # @api public
  #
  # rubocop:disable-next Metrics/ParameterLists
  def self.unparse(
    node,
    comments:               EMPTY_ARRAY,
    explicit_encoding:      nil,
    static_local_variables: Set.new
  )
    unparse_ast(
      AST.new(
        comments:               comments,
        explicit_encoding:      explicit_encoding,
        node:                   node,
        static_local_variables: static_local_variables
      )
    )
  end

  # Unparse an AST node into a string with a source map
  #
  # The source map maps each AST node to the range of the returned
  # string it was written to. See SourceMap for what a range covers.
  #
  # @param [Parser::AST::Node, nil] node
  # @param [Array] comments
  # @param [Encoding, nil] explicit_encoding
  # @param [Set<Symbol>] static_local_variables
  #
  # @return [Array(String, SourceMap)]
  #
  # @raise InvalidNodeError
  #   if the node passed is invalid
  #
  # @api public
  #
  # rubocop:disable-next Metrics/ParameterLists
  def self.unparse_with_source_map(
    node,
    comments:               EMPTY_ARRAY,
    explicit_encoding:      nil,
    static_local_variables: Set.new
  )
    unparse_ast_with_source_map(
      AST.new(
        comments:               comments,
        explicit_encoding:      explicit_encoding,
        node:                   node,
        static_local_variables: static_local_variables
      )
    )
  end

  # Unparse an AST node into a string with the locations of its tokens
  #
  # This parses the generated string again to find, for each AST node,
  # the location of its expression and tokens in it, so it takes about
  # twice as long as .unparse. Use .unparse_with_source_map if the range
  # of each node is enough. See Locations for which nodes get a location.
  #
  # @param [Parser::AST::Node, nil] node
  # @param [Array] comments
  # @param [Encoding, nil] explicit_encoding
  # @param [Set<Symbol>] static_local_variables
  #
  # @return [Array(String, Locations)]
  #
  # @raise InvalidNodeError
  #   if the node passed is invalid
  #
  # @api public
  #
  # rubocop:disable-next Metrics/ParameterLists
  def self.unparse_with_locations(
    node,
    comments:               EMPTY_ARRAY,
    explicit_encoding:      nil,
    static_local_variables: Set.new
  )
    unparse_ast_with_locations(
      AST.new(
        comments:               comments,
        explicit_encoding:      explicit_encoding,
        node:                   node,
        static_local_variables: static_local_variables
      )
    )
  end

  # Unparse an AST
  #
  # @param [AST] ast
  #
  # @return [String]
  #
  # @raise InvalidNodeError
  #   if the node passed is invalid
  #
  # @raise UnsupportedNodeError
  #   if the node passed is valid but unparser cannot unparse it
  #
  # @api public
  def self.unparse_ast(ast)
    emit_ast(ast, Buffer.new).content
  end

  # Unparse an AST with source map
  #
  # @param [AST] ast
  #
  # @return [Array(String, SourceMap)]
  #
  # @raise InvalidNodeError
  #   if the node passed is invalid
  #
  # @api public
  #
  def self.unparse_ast_with_source_map(ast)
    buffer = emit_ast(ast, Buffer.new(track_nodes: true))

    [buffer.content, SourceMap.new(entries: buffer.entries)]
  end

  # Unparse an AST with the locations of its tokens
  #
  # This parses the generated string again, see .unparse_with_locations.
  #
  # @param [AST] ast
  #
  # @return [Array(String, Locations)]
  #
  # @raise InvalidNodeError
  #   if the node passed is invalid
  #
  # @api public
  #
  def self.unparse_ast_with_locations(ast)
    source = unparse_ast(ast)

    [source, Locations.build(ast, source)]
  end

  # Emit AST into a buffer
  #
  # @param [AST] ast
  # @param [Buffer] buffer
  #
  # @return [Buffer]
  #
  # @api private
  #
  def self.emit_ast(ast, buffer)
    return buffer if ast.node.nil?

    Emitter::Root.new(
      buffer:               buffer,
      comments:             Comments.new(ast.comments),
      explicit_encoding:    ast.explicit_encoding,
      local_variable_scope: local_variable_scope(ast),
      node:                 ast.node
    ).write_to_buffer

    buffer
  end
  private_class_method :emit_ast

  def self.local_variable_scope(ast)
    AST::LocalVariableScope.new(node: ast.node, static_local_variables: ast.static_local_variables)
  end
  private_class_method :local_variable_scope

  # Unparse AST either
  #
  # @param [AST] ast
  #
  # @return [Either<Exception,String>]
  def self.unparse_ast_either(ast)
    Either.wrap_error(Exception) { unparse_ast(ast) }
  end

  # Unparse AST either
  #
  # @param [AST] ast
  #
  # @return [Either<Exception,String>]
  #
  # mutant:disable
  def self.unparse_validate_ast_either(ast:)
    validation = Validation.from_ast(ast:)

    if validation.success?
      Either::Right.new(validation.generated_source.from_right)
    else
      Either::Left.new(validation)
    end
  end

  # Unparse with validation
  #
  # @param [Parser::AST::Node, nil] node
  # @param [Array] comments
  #
  # @return [Either<Validation,String>]
  def self.unparse_validate(node, comments: EMPTY_ARRAY)
    generated = unparse(node, comments:)
    validation = Validation.from_string(generated)

    if validation.success?
      Either::Right.new(generated)
    else
      Either::Left.new(validation)
    end
  end

  # Parse string into AST
  #
  # @param [String] source
  #
  # @return [Parser::AST::Node, nil]
  def self.parse(source)
    parse_ast(source).node
  end

  # Parse string into either syntax error or AST
  #
  # @param [String] source
  #
  # @return [Either<Exception, (Parser::ASTNode, nil)>]
  def self.parse_ast_either(source)
    Either.wrap_error(Exception) do
      parse_ast(source)
    end
  end

  # Parse source with ast details
  #
  # @param [String] source
  #
  # @return [AST]
  def self.parse_ast(source, static_local_variables: Set.new)
    binary            = source.b
    explicit_encoding = recognize_encoding(binary)
    node, comments    = parser.parse_with_comments(buffer(source_as_read(source, binary, explicit_encoding)))

    AST.new(
      comments:               comments,
      explicit_encoding:      explicit_encoding,
      node:                   node,
      static_local_variables: static_local_variables
    )
  end

  # Parser instance that produces AST unparser understands
  #
  # @return [Parser::Base]
  #
  # @api private
  def self.parser
    PARSER_CLASS.new(Builder.new).tap do |parser|
      parser.diagnostics.tap do |diagnostics|
        diagnostics.all_errors_are_fatal = true
      end
    end
  end

  # Construct a parser buffer from string
  #
  # @param [String] source
  #
  # @return [Parser::Source::Buffer]
  def self.buffer(source, identification = '(string)')
    Parser::Source::Buffer.new(identification, source: source)
  end

  # Ruby reads the encoding of source from a comment on its first line, or
  # on its second after a shebang, with `coding` after any prefix, as in
  # vim's `fileencoding=`. Parser reads it only after none or `en`. The
  # name is read as parser reads it.
  ENCODING_COMMENT = /
    \A(?:\#!.*\n\#|\#(?!!)).*?coding\s*[:=]\s*
    (?:(utf8-mac)|([A-Za-z0-9_-]+?)(?:-unix|-dos|-mac)|([A-Za-z0-9_-]+))
  /ix
  private_constant(:ENCODING_COMMENT)

  # Encoding named in a comment of binary source
  #
  # @param [String] source
  #
  # @return [Encoding, nil]
  #
  # @api private
  def self.recognize_encoding(source)
    Parser::Source::Buffer.recognize_encoding(source) || recognize_comment_encoding(source)
  end

  def self.recognize_comment_encoding(source)
    # Without the MatchData that a failed match allocates too
    return unless ENCODING_COMMENT.match?(source)

    Encoding.find(ENCODING_COMMENT.match(source).captures.compact.first)
  rescue ArgumentError => e
    raise Parser::UnknownEncodingInMagicComment, e
  end
  private_class_method :recognize_comment_encoding

  # Source in the encoding of a comment that only Ruby reads, converted as
  # parser converts source in the encoding of a comment it reads
  def self.source_as_read(source, binary, encoding)
    return source if encoding.nil? || Parser::Source::Buffer.recognize_encoding(binary)

    encoding.equal?(Encoding::BINARY) ? binary : binary.force_encoding(encoding).encode(Encoding::UTF_8)
  end
  private_class_method :source_as_read
end

require 'unparser/node_helpers'
require 'unparser/ast'
require 'unparser/ast/local_variable_scope'
require 'unparser/source_map'
require 'unparser/locations'
require 'unparser/buffer'
require 'unparser/generation'
require 'unparser/color'
require 'unparser/comments'
require 'unparser/constants'
require 'unparser/diff'
require 'unparser/dsl'
require 'unparser/emitter'
require 'unparser/emitter/alias'
require 'unparser/emitter/args'
require 'unparser/emitter/argument'
require 'unparser/emitter/array'
require 'unparser/emitter/array_pattern'
require 'unparser/emitter/assignment'
require 'unparser/emitter/begin'
require 'unparser/emitter/binary'
require 'unparser/emitter/block'
require 'unparser/emitter/case'
require 'unparser/emitter/case_guard'
require 'unparser/emitter/case_match'
require 'unparser/emitter/cbase'
require 'unparser/emitter/class'
require 'unparser/emitter/const_pattern'
require 'unparser/emitter/def'
require 'unparser/emitter/defined'
require 'unparser/emitter/dstr'
require 'unparser/emitter/dsym'
require 'unparser/emitter/ensure'
require 'unparser/emitter/flipflop'
require 'unparser/emitter/float'
require 'unparser/emitter/flow_modifier'
require 'unparser/emitter/for'
require 'unparser/emitter/hash'
require 'unparser/emitter/hash_pattern'
require 'unparser/emitter/hookexe'
require 'unparser/emitter/if'
require 'unparser/emitter/in_pattern'
require 'unparser/emitter/index'
require 'unparser/emitter/kwbegin'
require 'unparser/emitter/lambda'
require 'unparser/emitter/masgn'
require 'unparser/emitter/match'
require 'unparser/emitter/match_alt'
require 'unparser/emitter/match_as'
require 'unparser/emitter/match_rest'
require 'unparser/emitter/match_var'
require 'unparser/emitter/mlhs'
require 'unparser/emitter/module'
require 'unparser/emitter/op_assign'
require 'unparser/emitter/pin'
require 'unparser/emitter/primitive'
require 'unparser/emitter/range'
require 'unparser/emitter/regexp'
require 'unparser/emitter/repetition'
require 'unparser/emitter/rescue'
require 'unparser/emitter/root'
require 'unparser/emitter/send'
require 'unparser/emitter/simple'
require 'unparser/emitter/string'
require 'unparser/emitter/splat'
require 'unparser/emitter/super'
require 'unparser/emitter/undef'
require 'unparser/emitter/variable'
require 'unparser/emitter/xstr'
require 'unparser/emitter/yield'
require 'unparser/emitter/kwargs'
require 'unparser/emitter/pair'
require 'unparser/emitter/find_pattern'
require 'unparser/emitter/match_pattern'
require 'unparser/emitter/match_pattern_p'
require 'unparser/writer'
require 'unparser/writer/array'
require 'unparser/writer/binary'
require 'unparser/writer/dynamic_string'
require 'unparser/writer/regexp'
require 'unparser/writer/resbody'
require 'unparser/writer/rescue'
require 'unparser/writer/send'
require 'unparser/writer/send/attribute_assignment'
require 'unparser/writer/send/binary'
require 'unparser/writer/send/regular'
require 'unparser/writer/send/unary'
require 'unparser/node_details'
require 'unparser/node_details/send'
require 'unparser/cli'
require 'unparser/util'

require 'unparser/validation'
# make it easy for zombie
require 'unparser/finalize'
