# frozen_string_literal: true

RSpec.describe Unparser::AST do
  describe '.not_close_scope?' do
    it 'is false for nodes that open a new scope' do
      %i[module class sclass def defs block itblock numblock].each do |type|
        expect(described_class.not_close_scope?(s(type))).to be(false)
      end
    end

    it 'is true for other nodes' do
      expect(described_class.not_close_scope?(s(:begin))).to be(true)
    end
  end

  describe '.not_reset_scope?' do
    it 'is false for nodes that reset the scope' do
      %i[module class sclass def defs].each do |type|
        expect(described_class.not_reset_scope?(s(type))).to be(false)
      end
    end

    it 'is true for nodes that inherit the scope' do
      %i[block itblock numblock begin].each do |type|
        expect(described_class.not_reset_scope?(s(type))).to be(true)
      end
    end
  end

  describe '.local_variable_assignments' do
    it 'returns the assignments in the scope, including the ones in blocks' do
      node = Unparser.parse('a = 1; foo { |b; c| }; b')

      expect(described_class.local_variable_assignments(node).map { |child| [child.type, child.children.first] })
        .to eql([%i[lvasgn a], %i[arg b], %i[shadowarg c]])
    end

    it 'does not return the assignments of a nested scope' do
      node = Unparser.parse('a = 1; def foo(b); c = 1; end')

      expect(described_class.local_variable_assignments(node).map { |child| child.children.first }).to eql(%i[a])
    end
  end

  describe '.local_variable_reads' do
    it 'returns the names read outside of nested scopes' do
      node = Unparser.parse('a = 1; b = 2; a; b; foo { c = 3; c }')

      expect(described_class.local_variable_reads(node)).to eql(Set[:a, :b])
    end
  end
end
