def foo(&nil)
end

def foo(bar, baz: 1, &nil)
end

foo { |&nil| }

foo { |bar, &nil| }

->(&nil) {}

def foo(bar,)
end

def foo(
  bar,
  baz: 1,
)
end
