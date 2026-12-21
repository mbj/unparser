# frozen_string_literal: true

require 'pathname'

module Unparser
  # Unparser CLI implementation
  class CLI

    EXIT_SUCCESS = 0
    EXIT_FAILURE = 1

    class Target
      include AbstractType

      # Path target
      class Path < self
        include Equalizer.new(:path)

        attr_reader :path

        # rubocop:disable-next Lint/MissingSuper
        def initialize(path)
          @path = path
        end

        # Validation for this target
        #
        # @return [Validation]
        def validation
          Validation.from_path(path)
        end

        # Literal for this target
        #
        # @return [Validation]
        def literal_validation
          Validation::Literal.from_path(path)
        end
      end

      # String target
      class String
        include Equalizer.new(:string)

        attr_reader :string

        def initialize(string)
          @string = string
        end

        # Validation for this target
        #
        # @return [Validation]
        def validation
          Validation.from_string(string)
        end

        # Literal for this target
        #
        # @return [Validation]
        def literal_validation
          Validation::Literal.from_string(string)
        end
      end # String
    end # Target

    private_constant(*constants(false))

    # Run CLI
    #
    # @param [Array<String>] arguments
    #
    # @return [Integer]
    #   the exit status
    #
    # @api private
    #
    # mutant:disable
    def self.run(*)
      new(*).exit_status
    end

    # Initialize object
    #
    # @param [Array<String>] arguments
    #
    # @return [undefined]
    #
    # @api private
    # mutant:disable
    def initialize(arguments)
      @ignore  = Set.new
      @targets = []

      @fail_fast                    = false
      @start_with                   = nil
      @success                      = true
      @validation                   = :validation
      @verbose                      = false
      @ignore_original_syntax_error = false

      parse(arguments)
    end

    # mutant:disable
    def parse(arguments)
      OptionParser.new { |builder| add_options(builder) }.parse!(arguments).each do |name|
        @targets.concat(targets(name))
      end
    end

    # Add options
    #
    # @param [OptionParser] builder
    #
    # @return [undefined]
    #
    # @api private
    #
    # mutant:disable
    def add_options(builder)
      builder.banner = 'usage: unparse [options] FILE [FILE]'
      builder.separator('')
      add_target_options(builder)
      add_validation_options(builder)
    end

    # mutant:disable
    def add_target_options(builder)
      builder.on('-e', '--evaluate SOURCE') { |source| @targets << Target::String.new(source) }
      builder.on('--start-with FILE') { |path| @start_with = targets(path).first }
      builder.on('--ignore FILE') { |file| @ignore.merge(targets(file)) }
    end

    # mutant:disable
    def add_validation_options(builder)
      builder.on('-v', '--verbose') { @verbose = true }
      builder.on('-l', '--literal') { @validation = :literal_validation }
      builder.on('--ignore-original-syntax-error') { @ignore_original_syntax_error = true }
      builder.on('--fail-fast') { @fail_fast = true }
    end

    # Return exit status
    #
    # @return [Integer]
    #
    # @api private
    #
    # mutant:disable
    def exit_status
      effective_targets.each do |target|
        process_target(target)
        break if @fail_fast && !@success
      end

      @success ? EXIT_SUCCESS : EXIT_FAILURE
    end

  private

    # mutant:disable
    def process_target(target)
      validation = target.public_send(@validation)
      if validation.success?
        report_success(validation)
      elsif ignore_original_syntax_error?(validation)
        report_original_syntax_error(validation)
      else
        report_failure(validation)
      end
    end

    # mutant:disable
    def report_success(validation)
      puts validation.report if @verbose
      puts "Success: #{validation.identification}"
    end

    # mutant:disable
    def report_original_syntax_error(validation)
      exception = validation.original_node.from_left
      puts "#{exception.class}: #{validation.identification} #{exception}"
    end

    # mutant:disable
    def report_failure(validation)
      puts validation.report
      puts "Error: #{validation.identification}"
      @success = false
    end

    # mutant:disable
    def ignore_original_syntax_error?(validation)
      @ignore_original_syntax_error && validation.original_node.from_left do
        nil
      end.instance_of?(Parser::SyntaxError)
    end

    # mutant:disable
    def effective_targets
      targets = @start_with ? @targets.drop_while { |target| !target.eql?(@start_with) } : @targets
      targets.reject { |target| @ignore.include?(target) }
    end

    # mutant:disable
    def targets(file_name)
      if File.directory?(file_name)
        Dir.glob(File.join(file_name, '**/*.rb'))
      elsif File.file?(file_name)
        [file_name]
      else
        Dir.glob(file_name)
      end.map { |file| Target::Path.new(Pathname.new(file)) }
    end
  end # CLI
end # Unparser
