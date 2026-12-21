# frozen_string_literal: true

RSpec.describe Unparser::Either::Left do
  subject(:either) { described_class.new(value) }

  let(:block_result) { instance_double(Object, 'block result') }
  let(:value)        { instance_double(Object, 'value')        }

  let(:block) do
    lambda do |value|
      yields << value
      block_result
    end
  end
  let(:yields) { [] }

  describe '#value' do
    it 'returns the initialized value' do
      expect(either.value).to be(value)
    end
  end

  describe '#fmap' do
    def apply
      either.fmap(&block)
    end

    it_behaves_like 'no block evaluation'
    it_behaves_like 'requires block'
    it_behaves_like 'returns self'
  end

  describe '#bind' do
    def apply
      either.bind(&block)
    end

    it_behaves_like 'no block evaluation'
    it_behaves_like 'requires block'
    it_behaves_like 'returns self'
  end

  describe '#from_left' do
    def apply
      either.from_left(&block)
    end

    it 'returns left value' do
      expect(apply).to be(value)
    end

    it_behaves_like 'no block evaluation'
  end

  describe '#from_right' do
    def apply
      either.from_right(&block)
    end

    context 'without block' do
      let(:block) { nil }

      it 'raises RuntimeError error' do
        expect { apply }.to raise_error(
          RuntimeError,
          "Expected right value, got #{either.inspect}"
        )
      end
    end

    context 'with block' do
      let(:yields)       { []                                      }
      let(:block_return) { instance_double(Object, 'block-return') }

      let(:block) do
        lambda do |value|
          yields << value
          block_return
        end
      end

      it 'calls block with left value' do
        expect { apply }.to change(yields, :to_a).from([]).to([value])
      end

      it 'returns block value' do
        expect(apply).to be(block_return)
      end
    end
  end

  describe '#lmap' do
    def apply
      either.lmap(&block)
    end

    it_behaves_like 'requires block'
    it_behaves_like 'Functor#fmap block evaluation'
  end

  describe '#either' do
    def apply
      either.either(block, -> { fail })
    end

    it_behaves_like '#bind block evaluation'
  end

  describe '#left?' do
    def apply
      either.left?
    end

    it 'returns true' do
      expect(apply).to be(true)
    end
  end

  describe '#right?' do
    def apply
      either.right?
    end

    it 'returns false' do
      expect(apply).to be(false)
    end
  end
end
