# frozen_string_literal: true

module Unparser
  module Writer
    # Writer for regexp literals
    class Regexp
      include Writer, Adamantium

      define_group(:body, 0..-2)

      def dispatch
        effective_writer.write_to_buffer
      end

    private

      # mutant:disable
      def effective_writer
        CANDIDATES.each do |writer, token_open, token_close|
          source = render_with_delimiter(token_close:, token_open:, writer:)

          next unless round_trips?(source:)

          return writer_with(writer, node:, token_close:, token_open:)
        end

        fail 'Could not find a round tripping solution for regexp'
      end

      class Effective
        include Writer, Adamantium

        include anima.add(:token_close, :token_open)

        define_group(:body, 0..-2)

        def dispatch
          buffer.root_indent do
            write(token_open)
            body.each { |child| buffer.record_node(child) { emit_body(child) } }
            write(token_close)
            buffer.record_node(children.last) { emit_options }
          end
        end

      private

        def emit_body(node)
          case node.type
          when :begin
            write('#{')
            node.children.each { |child| visit(child) }
            write('}')
          when FLAT_INTERPOLATION
            write('#')
            write_regular(variable_name(node))
          else
            write_regular(node.children.first)
          end
        end

        def write_regular(string)
          if string.length > 1 && string.start_with?("\n")
            string.each_char do |char|
              buffer.append_without_prefix(char.eql?("\n") ? '\c*' : char)
            end
          else
            buffer.append_without_prefix(string)
          end
        end

        def emit_options
          write(children.last.children.join)
        end
      end

      # Also escapes the characters the parser gem reads as the end of the file
      class Escaped < Effective
        ESCAPES = {
          "\0"   => '\c@',
          "\x04" => '\cD',
          "\x1A" => '\cZ'
        }.freeze

        ESCAPED = ::Regexp.union(ESCAPES.keys)

        private_constant(*constants(false))

      private

        def write_regular(string)
          super(string.gsub(ESCAPED, ESCAPES))
        end
      end # Escaped

      # Escape last, as Prism reads an escape as something else than the character
      CANDIDATES = [
        [Effective, '/', '/'].freeze,
        [Effective, '%r{', '}'].freeze,
        [Escaped, '/', '/'].freeze,
        [Escaped, '%r{', '}'].freeze
      ].freeze

      # mutant:disable
      def render_with_delimiter(token_close:, token_open:, writer:)
        buffer = Buffer.new

        writer = writer.new(
          buffer:,
          comments:,
          explicit_encoding:,
          local_variable_scope:,
          node:,
          token_close:,
          token_open:
        )

        writer.dispatch
        buffer.nl_flush_heredocs
        buffer.content
      end
    end # Regexp
  end # Emitter
end # Unparser
