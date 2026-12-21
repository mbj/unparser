# frozen_string_literal: true

RSpec.describe Unparser::Adamantium::Memory do
  describe '#fetch' do
    let(:events)         { [] }
    let(:value_was_read) { -> {} }

    let(:object) do
      proxy  = instance_double(Hash)
      values = values()

      allow(proxy).to receive(:fetch) do |name, &block|
        events << :fetch
        values.fetch(name) do
          value_was_read.call
          block.call
        end
      end

      allow(proxy).to receive(:[]=) do |name, value|
        events << :set
        values[name] = value
      end

      described_class.new(proxy)
    end

    def apply
      object.fetch(:some_name) do
        events << :block_call
        @counter += 1
      end
    end

    before do
      monitor = instance_double(Monitor)

      allow(Monitor).to receive_messages(new: monitor)

      allow(monitor).to receive(:synchronize) do |&block|
        events << :synchronize_start
        block.call.tap do
          events << :synchronize_end
        end
      end

      @counter = 0
    end

    shared_examples 'expected events' do
      it 'triggers expected events' do
        expect { apply }
          .to change(events, :to_a)
          .from([]).to(expected_events)
      end

      it 'returns expected value' do
        expect(apply).to be(1)
      end

      it 'creates frozen objects' do
        expect(object.frozen?).to be(true)
      end
    end

    context 'when value is present in memory' do
      let(:values)          { { some_name: 1 } }
      let(:expected_events) { %i[fetch]        }

      it_behaves_like 'expected events'
    end

    context 'when value is not present in memory initially' do
      let(:values) { {} }

      let(:expected_events) do
        %i[
          fetch
          synchronize_start
          fetch
          block_call
          set
          synchronize_end
        ]
      end

      it_behaves_like 'expected events'
    end

    context 'when value is not present in memory initially but is inside the lock' do
      let(:values)         { {} }
      let(:value_was_read) { -> { values[:some_name] = 1 } }

      let(:expected_events) do
        %i[
          fetch
          synchronize_start
          fetch
          synchronize_end
        ]
      end

      it_behaves_like 'expected events'
    end

    context 'when value is re-read after initial generation' do
      let(:values) { {} }
      let(:expected_events) do
        %i[
          fetch
          synchronize_start
          fetch
          block_call
          set
          synchronize_end
          fetch
        ]
      end

      def apply
        super
        super
      end

      it_behaves_like 'expected events'
    end
  end
end
