# frozen_string_literal: true

RSpec.describe Unparser::AST::Walker do
  describe '.call' do
    let(:inner) { s(:int, 1)              }
    let(:left)  { s(:begin, inner)        }
    let(:right) { s(:str, 'a')            }
    let(:root)  { s(:array, left, right)  }

    def walk(controller)
      visited = []
      described_class.call(root, controller) { |node| visited << node }
      visited
    end

    it 'visits every node in depth first pre order' do
      expect(walk(->(_node) { true })).to eql([root, left, inner, right])
    end

    it 'does not visit a node the controller rejects, nor its children' do
      expect(walk(->(node) { !node.equal?(left) })).to eql([root, right])
    end

    it 'visits nothing if the controller rejects the root' do
      expect(walk(->(node) { !node.equal?(root) })).to eql([])
    end
  end
end
