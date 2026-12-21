# frozen_string_literal: true

RSpec.describe Unparser::AST::LocalVariableScope do
  subject(:scope) { described_class.new(node:, static_local_variables: Set[:static]) }

  let(:first)   { s(:lvasgn, :a, s(:int, 1)) }
  let(:second)  { s(:lvasgn, :a, s(:int, 2)) }
  let(:read)    { s(:lvar, :a) }
  let(:node)    { s(:begin, first, second, read) }
  let(:outside) { s(:lvasgn, :a, s(:int, 3)) }

  describe '#first_assignment?' do
    it 'is true for the assignment that defines a variable' do
      expect(scope.first_assignment?(first)).to be(true)
    end

    it 'is false for a later assignment of the variable' do
      expect(scope.first_assignment?(second)).to be(false)
    end

    it 'is false for a node outside of the scope' do
      expect(scope.first_assignment?(outside)).to be(false)
    end
  end

  describe '#local_variable_defined_for_node?' do
    it 'is true for a variable defined before the node' do
      expect(scope.local_variable_defined_for_node?(read, :a)).to be(true)
    end

    it 'is true for a static local variable' do
      expect(scope.local_variable_defined_for_node?(node, :static)).to be(true)
    end

    it 'is false for a variable defined after the node' do
      expect(scope.local_variable_defined_for_node?(node, :a)).to be(false)
    end

    it 'is false for a node outside of the scope' do
      expect(scope.local_variable_defined_for_node?(outside, :static)).to be(false)
    end
  end

  describe '#local_variables_for_node' do
    it 'returns the variables defined at the node' do
      expect(scope.local_variables_for_node(read)).to eql(Set[:static, :a])
    end

    it 'returns no variables for a node outside of the scope' do
      expect(scope.local_variables_for_node(outside)).to eql(Set.new)
    end
  end
end
