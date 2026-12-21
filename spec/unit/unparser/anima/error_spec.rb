# frozen_string_literal: true

RSpec.describe Unparser::Anima::Error do
  describe '#message' do
    subject(:message) { object.message }

    let(:object) { described_class.new(Unparser::Anima, missing, unknown) }

    let(:missing) { %i[missing] }
    let(:unknown) { %i[unknown] }

    it 'returns the message string' do
      expect(message).to eql('Unparser::Anima attributes missing: [:missing], unknown: [:unknown]')
    end

    it_behaves_like 'an idempotent method'
  end
end
