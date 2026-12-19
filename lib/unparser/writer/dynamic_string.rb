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
        # Try predictable patterns first before exhaustive search

        # Pattern 1: HEREDOC for large dstr (>= 8 children, preserve readability)
        return write_heredoc if children.length >= HEREDOC_THRESHOLD && round_trips_heredoc?

        # Pattern 2: Limited search (prevent exponential blowup)
        segmented = limited_search_segmented_buffer
        return buffer.append_buffer(segmented) if segmented

        # Pattern 3: HEREDOC fallback (last resort if segmentation fails)
        return write_heredoc if round_trips_heredoc?

        fail UnsupportedNodeError, "Unparser cannot round trip this node: #{node.inspect}"
      end

    private

      def write_heredoc
        write(HEREDOC_HEADER)
        buffer.push_heredoc(node, heredoc_body)
      end

      def round_trips_heredoc?
        round_trips?(source: heredoc_source)
      end
      memoize :round_trips_heredoc?

      def limited_search_segmented_buffer
        each_segments(children) do |segments|
          segmented = segmented_buffer(segments: segments)
          source    = segmented.content
          next if buffer.heredoc_pending? && source.include?("\n")
          return segmented if round_trips?(source: source)
        end

        nil
      end

      def each_segments(array)
        yield [array]

        1.upto(array.length) do |take|
          prefix = [array.take(take)]
          suffix = array.drop(take)
          each_segments(suffix) do |items|
            yield(prefix + items)
          end
        end
      end

      def segmented_buffer(segments:)
        buffer = buffer().sub_buffer

        Segmented.new(
          buffer:,
          comments:,
          explicit_encoding:    nil,
          local_variable_scope:,
          node:,
          segments:
        ).dispatch

        buffer
      end

      def heredoc_body
        buffer.sub_buffer.tap do |body|
          Heredoc.new(
            buffer:               body,
            comments:,
            explicit_encoding:    nil,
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
            write(escape_dynamic(child.children.first))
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
            write(string.gsub('"', '\\"'))
          else
            write(child.children.first.inspect[1..-2])
          end
        end
      end
    end # DynamicString
  end # Writer
end # Unparser
