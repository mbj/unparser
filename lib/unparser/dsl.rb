# frozen_string_literal: true

module Unparser
  # DSL to help defining emitters
  module DSL

  private

    # These methods run while the emitter classes load, before mutant can
    # change them, so no test can kill a mutation of one.

    # mutant:disable
    def define_child(name, index)
      define_method(name) do
        children.at(index)
      end
      private name
    end

    # mutant:disable
    def define_group(name, range)
      define_method(name) do
        children[range]
      end
      private(name)
      memoize(name)
    end

    # mutant:disable
    def children(*names)
      names.each_with_index do |name, index|
        define_child(name, index)
      end
    end

  end # DSL
end # Unparser
