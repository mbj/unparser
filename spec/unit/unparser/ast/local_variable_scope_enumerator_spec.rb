# frozen_string_literal: true

RSpec.describe Unparser::AST::LocalVariableScopeEnumerator do
  def scopes(node, stack: Set.new)
    [].tap { |items| described_class.each(node:, stack:) { |*scope| items << scope } }
  end

  # The local variables where the source calls `here`
  def variables(source)
    _node, current = scopes(Unparser.parse(source)).detect do |node, _current|
      node.eql?(s(:send, nil, :here))
    end

    current.to_a
  end

  describe '.each' do
    it 'yields each node with the variables after and before it' do
      value  = s(:int, 1)
      assign = s(:lvasgn, :a, value)
      read   = s(:lvar, :a)
      node   = s(:begin, assign, read)

      expect(scopes(node)).to eql(
        [
          [node,   Set[],   Set[]],
          [assign, Set[:a], Set[]],
          [value,  Set[:a], Set[:a]],
          [read,   Set[:a], Set[:a]]
        ]
      )
    end

    it 'yields frozen copies of the variables, shared while they do not change' do
      read = s(:lvar, :a)
      node = s(:begin, s(:lvasgn, :a, s(:int, 1)), read)

      (_, current, before), *, (_, last_current, last_before) = scopes(node)

      expect([current, before, last_current, last_before].all?(&:frozen?)).to be(true)
      expect(current).to equal(before)
      expect(last_current).to equal(last_before)
      expect(last_current).not_to equal(current)
    end

    it 'starts with the variables on the stack' do
      node = s(:self)

      expect(scopes(node, stack: Set[:a])).to eql([[node, Set[:a], Set[:a]]])
    end

    {
      'a = 1; here'                         => %i[a],
      'a, b = 1; here'                      => %i[a b],
      'a, @b = 1; here'                     => %i[a],
      '1 => {a:}; here'                     => %i[a],
      # Blocks inherit variables and keep their own
      'a = 1; foo { |b| here }'             => %i[a b],
      'a = 1; foo { |b| c = 1 }; here'      => %i[a],
      'foo { |a, b = 1, *c| here }'         => %i[a b c],
      'foo { |a:, b: 1, **c, &d| here }'    => %i[a b c d],
      'foo { |a; b| here }'                 => %i[a b],
      '->(a, &b) { here }'                  => %i[a b],
      # The call of a block is outside of it
      'foo(a = 1) { |b| c = 1 }; here'      => %i[a],
      '(a = 1).foo { |b| here }'            => %i[a b],
      'foo(here) { |a| b = 1 }'             => [],
      'foo(a = 1) { _1 }; here'             => %i[a],
      # Blocks with parameters that are not declared
      'a = 1; foo { _1; here }'             => %i[a _1],
      'foo { _2; here }'                    => %i[_1 _2],
      'foo { _1; a = 1 }; here'             => [],
      # Other scopes do not inherit
      'a = 1; def foo(b, &c); here; end'    => %i[b c],
      'a = 1; def foo(b); end; here'        => %i[a],
      'a = 1; def self.foo(b); here; end'   => %i[b],
      'a = 1; class Foo; here; end'         => [],
      'a = 1; class << self; here; end'     => [],
      'a = 1; module Foo; b = 1; here; end' => %i[b],
      # Anonymous parameters of a method, by how they are passed along
      'def foo(...); here; end'             => %i[...],
      'def foo(a, *, **, &); here; end'     => %i[* ** & a],
      'def self.foo(*); here; end'          => %i[*],
      'def foo(*a, **b, &c); here; end'     => %i[a b c],
      'def foo(*); bar { here }; end'       => %i[*],
      'def foo(*); end; here'               => [],
      'def foo(a, **nil); here; end'        => %i[a],
      'foo { |*, **, &| here }'             => [],
      '->(*) { here }'                      => [],
      # Named captures
      '/(?<a>.)(?<b_c1>.)/ =~ foo; here'    => %i[a b_c1],
      '/(?<a>.) # :(
        (?<b>.)/x =~ foo; here'             => %i[a b],
      '/(?<a>\xff)/n =~ foo; here'          => %i[a],
      '/(?<a>.)(?<=b)/ =~ foo; here'        => %i[a],
      'foo =~ /(?<a>.)/; here'              => []
    }.each do |source, expected|
      it "has #{expected} in #{source.inspect}" do
        expect(variables(source)).to eql(expected)
      end
    end

    it 'has the parameter of a block that uses it' do
      here = s(:send, nil, :here)
      node = s(:begin, s(:itblock, s(:send, nil, :foo), :it, here), s(:self))

      expect(scopes(node).map { |child, current| [child.type, current] }).to eql(
        [
          [:begin,   Set[]],
          [:send,    Set[]],
          [:itblock, Set[:it]],
          [:send,    Set[:it]],
          [:self,    Set[]]
        ]
      )
    end

    it 'yields a block after the call it is passed to' do
      value      = s(:int, 1)
      assign     = s(:lvasgn, :a, value)
      call       = s(:send, nil, :foo, assign)
      parameter  = s(:arg, :b)
      parameters = s(:args, parameter)
      block      = s(:block, call, parameters, nil)
      after      = s(:lvasgn, :c)
      node       = s(:begin, block, after)

      expect(scopes(node)).to eql(
        [
          [node,       Set[],       Set[]],
          [call,       Set[],       Set[]],
          [assign,     Set[:a],     Set[]],
          [value,      Set[:a],     Set[:a]],
          [block,      Set[:a],     Set[:a]],
          [parameters, Set[:a],     Set[:a]],
          [parameter,  Set[:a, :b], Set[:a]],
          [after,      Set[:a, :c], Set[:a]]
        ]
      )
    end

    it 'ignores invalid bytes in a regexp' do
      regexp = s(:regexp, s(:str, "\xff(?<a>.)"), s(:regopt))
      node   = s(:match_with_lvasgn, regexp, s(:self))

      expect(scopes(node).last).to eql([s(:self), Set[:a], Set[:a]])
    end
  end
end
