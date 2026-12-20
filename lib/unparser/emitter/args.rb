# frozen_string_literal: true

module Unparser
  class Emitter
    # Arguments emitter
    class Args < self
      def emit_block_arguments
        delimited(normal_arguments)

        write(',') if normal_arguments.one? && trailing_comma?(normal_arguments.first)

        emit_shadowargs
      end

      def emit_def_arguments
        if children.one? && n_mlhs?(Util.one(children))
          emitter(Util.one(children)).dispatch_def
        else
          delimited(normal_arguments)
        end
      end

      def emit_lambda_arguments
        delimited(normal_arguments)
        emit_shadowargs
      end

    private

      # Test if a lone parameter only takes the first element
      #
      # Without the comma, as in `|a|` and `|(a)|`, it parses to a procarg0.
      def trailing_comma?(argument)
        n_arg?(argument) || n_mlhs?(argument)
      end

      def emit_shadowargs
        return if shadowargs.empty?

        write('; ')
        delimited(shadowargs)
      end

      def normal_arguments
        children.reject { |child| n_shadowarg?(child) }
      end
      memoize :normal_arguments

      def shadowargs
        children.select { |child| n_shadowarg?(child) }
      end
      memoize :shadowargs

    end # Arguments
  end # Emitter
end # Unparser
