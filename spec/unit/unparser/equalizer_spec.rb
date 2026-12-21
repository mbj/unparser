# frozen_string_literal: true

require 'pp'

RSpec.describe Unparser::Equalizer do
  context 'with no keys' do
    subject(:equalizer) { described_class.new }

    let(:klass)    { Class.new  }
    let(:instance) { klass.new  }

    before do
      allow(klass).to receive(:name).and_return('User')
      klass.send(:include, equalizer)
    end

    it { is_expected.to be_instance_of(Module) }

    describe '#eql?' do
      it 'is true for a copy' do
        expect(instance.eql?(instance.dup)).to be(true)
      end

      it 'is false for another object' do
        expect(instance.eql?(Object.new)).to be(false)
      end
    end

    describe '#==' do
      it 'is true for a copy' do
        expect(instance == instance.dup).to be(true)
      end

      it 'is false for another object' do
        expect(instance == Object.new).to be(false)
      end
    end

    describe '#hash' do
      it 'has the expected arity' do
        expect(klass.instance_method(:hash).arity).to be(0)
      end

      it { expect(instance.hash).to eql([klass].hash) } # rubocop:disable Security/CompoundHash
    end

    describe '#inspect' do
      it 'returns a string representation' do
        expect(instance.inspect).to be_a(String)
        expect(instance.inspect).to include('#<')
      end
    end

    describe '#deconstruct' do
      it 'returns empty array' do
        expect(instance.deconstruct).to eql([])
      end
    end

    describe '#deconstruct_keys' do
      it 'returns empty hash when nil' do
        expect(instance.deconstruct_keys(nil)).to eql({})
      end
    end
  end

  context 'with keys' do
    subject(:equalizer) { described_class.new(:firstname, :lastname) }

    let(:instance) { klass.new('John', 'Doe') }

    let(:klass) do
      Class.new do
        attr_reader :firstname, :lastname

        def initialize(firstname, lastname)
          @firstname = firstname
          @lastname = lastname
          @extra = 'hidden'
        end
      end
    end

    before do
      allow(klass).to receive_messages(name: nil, inspect: 'User')
      klass.send(:include, equalizer)
    end

    it { is_expected.to be_instance_of(Module) }

    it 'sets a temporary name on the module' do
      expect(equalizer.to_s).to include('Equalizer(firstname, lastname)')
    end

    it 'makes equalizer_keys private' do
      expect(instance.private_methods).to include(:equalizer_keys)
      expect(instance.public_methods).not_to include(:equalizer_keys)
    end

    it 'includes InspectMethods by default' do
      expect(equalizer.ancestors).to include(Unparser::Equalizer::InspectMethods)
    end

    describe '#eql?' do
      it 'is true for an object of the same class with the same values' do
        expect(instance.eql?(instance.dup)).to be(true)
      end

      it 'is false for an object of the same class with different values' do
        expect(instance.eql?(klass.new('Sue', 'Doe'))).to be(false)
      end

      it 'is false for an object of another class' do
        expect(instance.eql?(Object.new)).to be(false)
      end
    end

    describe '#==' do
      it 'is true for an object of the same class with the same values' do
        expect(instance == instance.dup).to be(true)
      end

      it 'is false for an object of the same class with different values' do
        expect(instance == klass.new('Sue', 'Doe')).to be(false)
        expect(instance == klass.new('Foo', 'Bar')).to be(false)
      end

      it 'is false for an object of another class' do
        expect(instance == Object.new).to be(false)
      end

      it 'is true for an instance of a subclass with the same values' do
        expect(instance == Class.new(klass).new('John', 'Doe')).to be(true)
      end

      it 'is false from an instance of a subclass to one of the superclass' do
        expect(Class.new(klass).new('John', 'Doe') == instance).to be(false)
      end
    end

    describe '#hash' do
      it 'returns the expected hash' do
        expect(instance.hash).to eql([klass, 'John', 'Doe'].hash)
      end

      it 'differs when class differs' do
        other_klass = Class.new do
          include Unparser::Equalizer.new(:firstname, :lastname)

          attr_reader :firstname, :lastname

          def initialize(firstname, lastname)
            @firstname = firstname
            @lastname = lastname
          end
        end

        other = other_klass.new('John', 'Doe')
        expect(instance.hash).not_to eql(other.hash)
      end
    end

    describe '#inspect' do
      it 'returns the expected string' do
        expect(instance.inspect)
          .to include('@firstname="John", @lastname="Doe"')
      end

      it 'excludes non-equalizer instance variables' do
        expect(instance.inspect).not_to include('@extra')
      end

      it 'includes the object identity' do
        expect(instance.inspect).to match(/#<.*0x[0-9a-f]+/)
      end

      it 'uses bind_call on self for object identity' do
        to_s = Object.instance_method(:to_s).bind_call(instance)
        expect(instance.inspect).to start_with(to_s.sub(/>$/, ''))
      end
    end

    describe '#pretty_print' do
      it 'outputs using pp_object format with only equalizer ivars' do
        output = PP.pp(instance, StringIO.new).string
        expect(output).to include('@firstname')
        expect(output).to include('@lastname')
        expect(output).not_to include('@extra')
      end

      it 'calls pp_object on the pretty printer' do
        pretty_printer = instance_double(PP, pp_object: nil)
        instance.pretty_print(pretty_printer)
        expect(pretty_printer).to have_received(:pp_object).with(instance)
      end
    end

    describe '#pretty_print_instance_variables' do
      it 'returns ivar names for the equalizer keys' do
        expect(instance.pretty_print_instance_variables)
          .to eql(%i[@firstname @lastname])
      end
    end

    describe '#deconstruct' do
      it 'returns attribute values in order' do
        expect(instance.deconstruct).to eql(%w[John Doe])
      end

      it 'returns values via __send__' do
        expect(instance.deconstruct.length).to be(2)
      end
    end

    describe '#deconstruct_keys' do
      it 'returns all keys when nil' do
        expect(instance.deconstruct_keys(nil))
          .to eql(firstname: 'John', lastname: 'Doe')
      end

      it 'returns only requested keys' do
        expect(instance.deconstruct_keys(%i[firstname]))
          .to eql(firstname: 'John')
      end

      it 'ignores unknown keys' do
        expect(instance.deconstruct_keys(%i[unknown]))
          .to eql({})
      end
    end
  end

  context 'with inspect: false' do
    subject(:equalizer) { described_class.new(:firstname, inspect: false) }

    let(:klass) do
      Class.new do
        attr_reader :firstname

        def initialize(firstname)
          @firstname = firstname
        end
      end
    end

    before { klass.send(:include, equalizer) }

    it 'does not include InspectMethods' do
      expect(equalizer.ancestors).not_to include(Unparser::Equalizer::InspectMethods)
    end

    it 'does not define inspect from InspectMethods' do
      expect(equalizer.instance_methods).not_to include(:inspect)
    end

    it 'does not define pretty_print' do
      expect(equalizer.instance_methods).not_to include(:pretty_print)
    end
  end

  it 'freezes the keys' do
    klass = Class.new do
      attr_reader :first, :second

      def initialize(first, second)
        @first  = first
        @second = second
      end
    end
    klass.send(:include, described_class.new(:first, :second))
    instance = klass.new(1, 2)
    expect(instance.send(:equalizer_keys)).to be_frozen
  end
end
