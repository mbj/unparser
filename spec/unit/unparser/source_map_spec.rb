# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Unparser::SourceMap do
  let(:node_a) { s(:int, 1) }
  let(:node_b) { s(:int, 1) }
  let(:entry_a) { described_class::Entry.new(node: node_a, generated_range: 0...1) }
  let(:entry_b) { described_class::Entry.new(node: node_a, generated_range: 2...3) }
  let(:object)  { described_class.new(entries: [entry_a, entry_b]) }

  it 'is frozen' do
    expect(object).to be_frozen
  end

  describe '#for_node' do
    it 'returns every entry of a node, in order' do
      expect(object.for_node(node_a)).to eql([entry_a, entry_b])
    end

    it 'matches nodes by identity, not by equality' do
      expect(object.for_node(node_b)).to eql([])
    end

    it 'returns entries that cannot be changed' do
      expect(object.for_node(node_a)).to be_frozen
      expect(object.for_node(node_b)).to be_frozen
    end
  end
end
