# frozen_string_literal: true

RSpec.shared_examples 'AbstractType.create_new_method' do
  context 'when called on a subclass' do
    let(:object) { Class.new(abstract_type) }

    it { is_expected.to be_instance_of(object) }
  end

  context 'when called on the class' do
    let(:object) { abstract_type }

    specify do
      expect { subject }.to raise_error(
        NotImplementedError,
        "#{object} is an abstract type"
      )
    end
  end
end

RSpec.describe Unparser::AbstractType do
  let(:object)   { Class.new { include Unparser::AbstractType } }
  let(:subclass) { Class.new(object)                            }

  before do
    stub_const('Subclass', subclass)
  end

  describe 'AbstractMethodDeclarations#abstract_method' do
    subject(:declare) { object.abstract_method(:some_method) }

    it { is_expected.to equal(object) }

    it 'creates an abstract method' do
      expect { declare }.to change { subclass.method_defined?(:some_method) }
        .from(false)
        .to(true)
    end

    it 'creates an abstract method with the expected arity' do
      declare
      expect(object.instance_method(:some_method).arity).to be(-1)
    end

    it 'creates a method that raises an exception' do
      declare
      expect { subclass.new.some_method }.to raise_error(
        NotImplementedError,
        'Subclass#some_method is not implemented'
      )
    end
  end

  describe 'AbstractMethodDeclarations#abstract_singleton_method' do
    subject(:declare) { object.abstract_singleton_method(:some_method) }

    it { is_expected.to equal(object) }

    it 'creates an abstract method' do
      expect { declare }.to change { subclass.respond_to?(:some_method) }
        .from(false)
        .to(true)
    end

    it 'creates an abstract method with the expected arity' do
      declare
      expect(object.method(:some_method).arity).to be(-1)
    end

    it 'creates a method that raises an exception' do
      declare
      expect { subclass.some_method }.to raise_error(
        NotImplementedError,
        'Subclass.some_method is not implemented'
      )
    end
  end

  describe '.included' do
    let(:klass) { Class.new }

    it 'extends the klass' do
      expect(klass.singleton_class)
        .not_to include(described_class::AbstractMethodDeclarations)
      klass.send(:include, described_class)
      expect(klass.singleton_class)
        .to include(described_class::AbstractMethodDeclarations)
    end

    it 'overrides the new singleton method' do
      expect(klass.method(:new).owner).to eq(Class)
      klass.send(:include, described_class)
      expect(klass.method(:new).owner).to eq(klass.singleton_class)
    end

    it 'delegates to the ancestor' do
      included_ancestor = false
      abstract_type     = described_class.dup
      abstract_type.extend(Module.new do
        define_method(:included) { |_| included_ancestor = true }
      end)
      expect { klass.send(:include, abstract_type) }
        .to change { included_ancestor }.from(false).to(true)
    end
  end

  describe '.create_new_method' do
    context 'with arguments' do
      subject { object.new(:foo) }

      let(:abstract_type) do
        Class.new do
          include Unparser::AbstractType

          def initialize(foo)
            @foo = foo
          end
        end
      end

      it_behaves_like 'AbstractType.create_new_method'
    end

    context 'with a block' do
      subject { object.new(:foo) { nil } }

      let(:abstract_type) do
        Class.new do
          include Unparser::AbstractType

          def initialize(foo)
            @foo = foo
            yield
          end
        end
      end

      it_behaves_like 'AbstractType.create_new_method'
    end

    context 'without arguments' do
      subject { object.new }

      let(:abstract_type) { Class.new { include Unparser::AbstractType } }

      it_behaves_like 'AbstractType.create_new_method'
    end

    context 'with a superclass other than Object' do
      subject { object.new }

      let(:abstract_type) { Class.new(RuntimeError) { include Unparser::AbstractType } }

      it_behaves_like 'AbstractType.create_new_method'
    end
  end
end
