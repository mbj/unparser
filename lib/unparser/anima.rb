# frozen_string_literal: true

module Unparser
  # Original code before vendoring and reduction from: https://github.com/mbj/anima.
  class Anima < Module
    include Adamantium, Equalizer.new(:attributes)

    # Return names
    #
    # @return [AttributeSet]
    attr_reader :attributes

    # Initialize object
    #
    # @return [undefined]
    #
    # rubocop:disable-next Lint/MissingSuper
    def initialize(*names)
      @attributes = names.uniq.map(&Attribute.public_method(:new)).freeze

      define_instance_methods(names.uniq)
    end

    # Return new anima with attributes added
    #
    # @return [Anima]
    #
    # @example
    #   anima = Anima.new(:foo)
    #   anima.add(:bar) # equals Anima.new(:foo, :bar)
    #
    def add(*names)
      new(attribute_names + names)
    end

    # Return new anima with attributes removed
    #
    # @return [Anima]
    #
    # @example
    #   anima = Anima.new(:foo, :bar)
    #   anima.remove(:bar) # equals Anima.new(:foo)
    #
    def remove(*names)
      new(attribute_names - names)
    end

    # Return attributes hash for instance
    #
    # @param [Object] object
    #
    # @return [Hash]
    def attributes_hash(object)
      attributes.to_h { |attribute| [attribute.name, attribute.get(object)] }
    end

    # Return attribute names
    #
    # @return [Enumerable<Symbol>]
    def attribute_names
      attributes.map(&:name)
    end
    memoize :attribute_names

    # Initialize instance
    #
    # @param [Object] object
    #
    # @param [Hash] attribute_hash
    #
    # @return [self]
    def initialize_instance(object, attribute_hash)
      assert_known_attributes(object.class, attribute_hash)
      attributes.each do |attribute|
        attribute.load(object, attribute_hash)
      end
      self
    end

    # Static instance methods for anima infected classes
    module InstanceMethods
      # Initialize an anima infected object
      #
      # @param [#to_h] attributes
      #   a hash that matches anima defined attributes
      #
      # @return [undefined]
      #
      # rubocop:disable-next Lint/MissingSuper
      def initialize(attributes)
        anima_initialize(attributes)
      end

      # Return a hash representation of an anima infected object
      #
      # @example
      #   anima.to_h # => { :foo => : bar }
      #
      # @return [Hash]
      #
      # @api public
      def to_h
        anima_to_h
      end

      # Return updated instance
      #
      # @example
      #   klass = Class.new do
      #     include Anima.new(:foo, :bar)
      #   end
      #
      #   foo = klass.new(:foo => 1, :bar => 2)
      #   updated = foo.with(:foo => 3)
      #   updated.foo # => 3
      #   updated.bar # => 2
      #
      # @param [Hash] attributes
      #
      # @return [Anima]
      #
      # @api public
      def with(attributes)
        self.class.new(to_h.update(attributes))
      end
    end # InstanceMethods

    private

    # Define the methods that #initialize and #to_h call for the attributes
    #
    # They name each attribute, rather than go through them for each
    # instance, as every emitter and writer is an anima object. Given
    # other attributes than these, the initializer raises as
    # #initialize_instance does, and the hash reads each attribute with
    # its reader, as #attributes_hash does.
    #
    # They are private methods of this module, not #initialize and #to_h
    # themselves, so an #initialize that a class defines still comes
    # before them when a subclass includes another anima.
    #
    # @param [Array<Symbol>] names
    #
    # @return [undefined]
    #
    # mutant:disable
    def define_instance_methods(names)
      define_initialize(names)
      define_to_h(names)
    end

    # mutant:disable
    def define_initialize(names)
      known = ["attributes.size.equal?(#{names.size})", *names.map { |name| "attributes.key?(:#{name})" }]

      module_eval(<<~RUBY, __FILE__, __LINE__ + 1)
        private def anima_initialize(attributes)
          if #{known.join(' && ')} # if attributes.size.equal?(2) && attributes.key?(:foo) && attributes.key?(:bar)
            #{names.map { |name| "@#{name} = attributes[:#{name}]" }.join("\n")} # @foo = attributes[:foo]; @bar = attributes[:bar]
          else
            self.class.anima.initialize_instance(self, attributes)
          end
        end
      RUBY
    end

    # mutant:disable
    def define_to_h(names)
      module_eval(<<~RUBY, __FILE__, __LINE__ + 1)
        private def anima_to_h
          { #{names.map { |name| "#{name}: #{name}" }.join(', ')} } # { foo: foo, bar: bar }
        end
      RUBY
    end

    # Infect the instance with anima
    #
    # @param [Class, Module] scope
    #
    # @return [undefined]
    #
    # mutant:disable
    def included(descendant)
      descendant.instance_exec(self, attribute_names) do |anima, names|
        # Define anima method

        singleton_class.undef_method(:anima) if singleton_class.method_defined?(:anima)
        define_singleton_method(:anima) { anima }

        # Define instance methods
        include InstanceMethods

        names.each { |name| undef_method(name) if method_defined?(name) }

        # Define attribute readers
        attr_reader(*names)

        # Define equalizer
        include Equalizer.new(*names)
      end
    end

    # Fail unless keys in +attribute_hash+ matches #attribute_names
    #
    # @param [Class] klass
    #   the class being initialized
    #
    # @param [Hash] attribute_hash
    #   the attributes to initialize +object+ with
    #
    # @return [undefined]
    #
    # @raise [Error]
    def assert_known_attributes(klass, attribute_hash)
      keys = attribute_hash.keys

      unknown = keys - attribute_names
      missing = attribute_names - keys

      unless unknown.empty? && missing.empty?
        fail Error.new(klass, missing, unknown)
      end
    end

    # Return new instance
    #
    # @param [Enumerable<Symbol>] attributes
    #
    # @return [Anima]
    def new(attributes)
      self.class.new(*attributes)
    end
  end # Anima
end # Unparser
