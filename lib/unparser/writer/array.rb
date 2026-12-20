# frozen_string_literal: true

module Unparser
  module Writer
    class Array
      include Writer, Adamantium

      MAP = {
        dsym: '%I',
        sym:  '%i',
        dstr: '%W',
        str:  '%w'
      }.freeze

      ESCAPED_MAP = {
        dsym: '%I',
        sym:  '%I',
        dstr: '%W',
        str:  '%W'
      }.freeze

      # Matches a string that is a word as it is, without escapes
      WORD = /\A[[:graph:]&&[^\\\[\]]]+\z/

      # Matches what ends a word or the array
      DELIMITER = /[ \[\]]/

      private_constant(*constants(false))

      def emit_compact
        type = array_elements_generic_type

        if children.all? { |child| plain_word?(child) }
          write(MAP.fetch(type))
          emit_words { |child| write(child.children.first.to_s) }
        else
          write(ESCAPED_MAP.fetch(type))
          emit_words { |child| emit_escaped(child) }
        end
      end

      private

      def plain_word?(node)
        (n_str?(node) || n_sym?(node)) && WORD.match?(node.children.first)
      end

      def emit_words
        parentheses('[', ']') do
          delimited(children, ' ') do |child|
            buffer.record_node(child) { yield child }
          end
        end
      end

      def emit_escaped(node)
        case node.type
        when :str, :sym
          write_escaped_word(node.children.first.to_s)
        when :begin
          write_interpolation(node.children)
        when FLAT_INTERPOLATION
          write_interpolated_variable(node)
        else
          node.children.each { |child| buffer.record_node(child) { emit_escaped(child) } }
        end
      end

      def write_escaped_word(string)
        if WORD.match?(string) && !string.include?('#')
          write(string)
        else
          write(string.inspect[1..-2].gsub(DELIMITER) { |character| "\\#{character}" })
        end
      end

      def array_elements_generic_type
        children_types = children.to_set(&:type)

        if children_types == Set[:sym, :dsym]
          :dsym
        elsif children_types == Set[:str, :dstr]
          :dstr
        elsif children_types == Set[]
          :sym
        else
          Util.one(children_types.to_a)
        end
      end
    end # Array
  end # Writer
end # Unparser
