# frozen_string_literal: true

RSpec.describe Unparser::InvalidNodeError do
  subject { described_class.new(message, node) }

  let(:node)    { s(:some_node) }
  let(:message) { 'message'.dup }

  its(:node)    { is_expected.to be(node)    }
  its(:message) { is_expected.to be(message) }
  its(:frozen?) { is_expected.to be(true)    }
end
