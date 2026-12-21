# frozen_string_literal: true

module Unparser
  class Emitter
    # Emitter for simple nodes that generate a single token
    class Simple < self
      # Nodes written as the keyword they are named after
      KEYWORDS = %i[__ENCODING__ __FILE__ __LINE__ false nil redo retry self true].freeze

      MAP = KEYWORDS.to_h { |keyword| [keyword, keyword.name] }.merge(
        blocknilarg:       '&nil',
        forward_arg:       '...',
        forwarded_args:    '...',
        kwnilarg:          '**nil',
        match_nil_pattern: '**nil',
        zsuper:            'super'
      ).freeze

      handle(*MAP.keys)

    private

      def dispatch
        write(MAP.fetch(node_type))
      end
    end # Simple
  end # Emitter
end # Unparser
