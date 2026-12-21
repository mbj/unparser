# frozen_string_literal: true

RSpec.describe Unparser::Either do
  describe '.wrap_error' do
    let(:block)           { -> { fail error } }
    let(:error)           { exception.new     }
    let(:exception)       { Class.new(RuntimeError) }
    let(:other_exception) { Class.new(RuntimeError) }

    shared_examples 'block returns' do
      let(:value) { instance_double(Object, 'value') }
      let(:block) { -> { value }                     }

      it 'returns right wrapping block value' do
        expect(apply).to eql(described_class::Right.new(value))
      end
    end

    shared_examples 'covered exception' do
      it 'returns left wrapping exception' do
        expect(apply).to eql(described_class::Left.new(error))
      end
    end

    shared_examples 'uncovered exception' do
      let(:unexpected_exception) { StandardError }

      let(:block) { -> { fail unexpected_exception } }

      it 'returns raises error' do
        expect { apply }.to raise_error(unexpected_exception)
      end
    end

    context 'with a single exception' do
      def apply
        described_class.wrap_error(exception, &block)
      end

      it_behaves_like 'block returns'
      it_behaves_like 'covered exception'
      it_behaves_like 'uncovered exception'
    end

    context 'with several exceptions' do
      def apply
        described_class.wrap_error(exception, other_exception, &block)
      end

      it_behaves_like 'block returns'
      it_behaves_like 'covered exception'
      it_behaves_like 'uncovered exception'

      it 'returns left wrapping another covered exception' do
        other_error = other_exception.new

        expect(described_class.wrap_error(exception, other_exception) { fail other_error })
          .to eql(described_class::Left.new(other_error))
      end
    end
  end
end
