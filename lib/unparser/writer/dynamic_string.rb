# frozen_string_literal: true

module Unparser
  module Writer
    class DynamicString
      include Writer, Adamantium

      # Amount of dstr children at which heredoc emitting is
      # preferred, but not guaranteed.
      HEREDOC_THRESHOLD = 8
      HEREDOC_DELIMITER = 'HEREDOC'
      HEREDOC_HEADER    = "<<-#{HEREDOC_DELIMITER}".freeze

      private_constant(*constants(false))

      # The raise below is not reachable if unparser is correctly implemented
      # but has to exist as I have to assume unparser still has bugs.
      #
      # But unless I had such a bug in my test corpus: I cannot enable mutant, and if I
      # knew about such a bug: I'd fix it so would be back at the start.
      #
      # TLDR: Good case for a mutant disable.
      #
      # mutant:disable
      def dispatch
        # Pattern 1: HEREDOC for large dstr (>= 8 children, preserve readability)
        return write_heredoc if children.length >= HEREDOC_THRESHOLD && heredoc?

        # Pattern 2: Double quoted strings
        segmented = round_trip_segmented_buffer(Segmented)
        return buffer.append_buffer(segmented) if segmented

        # Pattern 3: HEREDOC fallback (if segmentation fails)
        return write_heredoc if heredoc?

        # Pattern 4: Double quoted strings with escapes (last resort, hardest to read)
        escaped = round_trip_segmented_buffer(Escaped)
        return buffer.append_buffer(escaped) if escaped

        fail UnsupportedNodeError, "Unparser cannot round trip this node: #{node.inspect}"
      end

    private

      def write_heredoc
        write(HEREDOC_HEADER)
        buffer.push_heredoc(node, heredoc_body)
      end

      def heredoc?
        buffer.allow_heredocs? && round_trips_heredoc?
      end

      def round_trips_heredoc?
        round_trips?(source: heredoc_source)
      end
      memoize :round_trips_heredoc?

      # All children in one string, or each child in a string of its own
      #
      # No other way to split them can round trip: the parser nests a
      # string of several children that is next to another string in a
      # dstr of its own, which is a single child here.
      def round_trip_segmented_buffer(writer)
        round_trip_segments([children], writer) || round_trip_segments(children.each_slice(1), writer)
      end

      def round_trip_segments(segments, writer)
        segmented = segmented_buffer(segments, writer)
        source    = segmented.content
        return if buffer.heredoc_pending? && source.include?("\n")

        segmented if round_trips?(source:)
      end

      # Write into a buffer of its own
      #
      # The body of a heredoc goes on the line after it, which is not
      # written for one that is interpolated into a string, as in
      # `"#{<<~A}"`. So write again without heredocs if one is left.
      def write_sub_buffer(&)
        written = buffer.sub_buffer.tap(&)
        return written unless written.heredoc_pending?

        buffer.sub_buffer(heredocs: false).tap(&)
      end

      def segmented_buffer(segments, writer)
        write_sub_buffer { |buffer| write_segments(buffer, segments, writer) }
      end

      def write_segments(buffer, segments, writer)
        writer.new(
          buffer:,
          comments:,
          explicit_encoding:,
          local_variable_scope:,
          node:,
          segments:
        ).dispatch
      end

      def heredoc_body
        write_sub_buffer do |body|
          Heredoc.new(
            buffer:               body,
            comments:,
            explicit_encoding:,
            local_variable_scope:,
            node:
          ).emit
        end
      end
      memoize :heredoc_body

      def heredoc_source
        "#{HEREDOC_HEADER}\n#{heredoc_body.content}"
      end
      memoize :heredoc_source

      class Heredoc
        include Writer, Adamantium

        ESCAPES = {
          '\\' => '\\\\',
          '#'  => '\#',
          "\n" => '\n'
        }.freeze

        def emit
          emit_heredoc_body
          buffer.heredoc_terminator(HEREDOC_DELIMITER)
        end

      private

        def emit_heredoc_body
          children.each do |child|
            buffer.record_node(child) { emit_heredoc_component(child) }
          end
        end

        def emit_heredoc_component(child)
          case child.type
          when :str
            write(escape_unicode(escape_dynamic(child.children.first)))
          when FLAT_INTERPOLATION
            write_interpolated_variable(child)
          else
            emit_dynamic(child)
          end
        end

        def escape_dynamic(string)
          string.gsub(/[\\#]|\n(?!\z)/, ESCAPES)
        end

        def emit_dynamic(child)
          write('#{')
          emit_dynamic_component(child.children.first)
          write('}')
        end

        def emit_dynamic_component(node)
          visit(node) if node
        end
      end # Heredoc

      class Segmented
        include Writer, Adamantium

        include anima.add(:segments)

        def dispatch
          if children.empty?
            write('%()')
          else
            segments.each_with_index { |segment, index| emit_segment(segment, index) }
          end
        end

      private

        def emit_segment(children, index)
          write(' ') unless index.zero?

          write('"')
          emit_segment_body(children)
          write('"')
        end

        def emit_segment_body(children)
          children.each_with_index do |child, index|
            buffer.record_node(child) { emit_segment_component(children, child, index) }
          end
        end

        def emit_segment_component(children, child, index)
          case child.type
          when :begin
            write('#{')
            visit(child.children.first) if child.children.first
            write('}')
          when FLAT_INTERPOLATION
            write('#')
            visit(child)
          when :str
            visit_str(children, child, index)
          when :dstr
            emit_segment_body(child.children)
          end
        end

        def visit_str(children, child, index)
          string = child.children.first

          next_child = children.at(index.succ)

          if next_child && next_child.type.equal?(:str)
            write(escape_unicode(escape(string)))
          else
            write(escape_unicode(string.inspect[1..-2]))
          end
        end

        def escape(string)
          string.gsub('"', '\\"')
        end
      end # Segmented

      # Also escapes what reads back as something else. The newline at the
      # end stays as it is, as the parser starts another string after it.
      class Escaped < Segmented
        ESCAPES = {
          '"'  => '\"',
          '\\' => '\\\\',
          '#'  => '\#',
          "\n" => '\n',
          "\r" => '\r'
        }.freeze

        ESCAPED = /["\\\r]|#(?=[{$@])|\n(?!\z)/

        private_constant(*constants(false))

      private

        def escape(string)
          string.gsub(ESCAPED, ESCAPES)
        end
      end # Escaped
    end # DynamicString
  end # Writer
end # Unparser
