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

    it 'is false for a parameter that names no variable' do
      node  = Unparser.parse('foo { |*| }')
      scope = described_class.new(node:, static_local_variables: Set.new)

      expect(scope.first_assignment?(node.children[1].children.first)).to be(false)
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

  describe '#first_assignment_in?' do
    # The body of a modifier conditional is written before its condition
    def apply(source)
      node            = Unparser.parse(source)
      conditional     = node.type.equal?(:if) ? node : node.children.last
      condition, body = conditional.children

      described_class.new(node:, static_local_variables: Set.new).first_assignment_in?(body, condition)
    end

    it 'is true if the body first assigns a variable the condition reads' do
      expect(apply('a = 1 if a')).to be(true)
    end

    it 'is false if the variable was assigned before' do
      expect(apply('a = 0; a = 1 if a')).to be(false)
    end

    it 'is false if the condition does not read the variable' do
      expect(apply('b = 0; a = 1 if b')).to be(false)
    end

    it 'is true if any of the variables the condition reads is first assigned in the body' do
      expect(apply('a = 0; (a = 1; b = 1) if a && b')).to be(true)
    end

    it 'ignores variables the condition does not read' do
      expect(apply('b = 0; (a = 1; b = 1) if a')).to be(true)
    end
  end
end
