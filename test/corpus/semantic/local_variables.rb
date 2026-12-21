# Issue #502: Local variables that are not assigned
def a(&b)
  "#{b}"
end

a { |&b| "#{b}" }
a { |b; c| "#{c}" }
->(&b) { "#{b}" }

a { "#{_1}" }
a { "#{_2}" }
a { /#{_1}/ }
a { _1; b = 1 }
"#{b}"

a {
  <<~A
    #{_1}
    b
    c
    d
    e
    f
    g
    h
  A
}

/
  (?<c>.)(?<d>.) # :(
  (?<e>.)
/x =~ a
"#{c}#{d}#{e}"

# Issue #519: Assigned in the call of a block
(f = a).each { |b| b }
"#{f}"

a(g = 1) { "#{g}" }
/#{g}/

# Issue #555: Anonymous parameters passed along in an interpolation
"#{class A; end}"
"#{it}"
"#{a { _1 }}"
def a(...)
  "#{b(...)}"
end
def a(c, *, **, &)
  "#{b(c, *, **, &)}#{d = 1}#{d}"
end
def self.a(*)
  :"#{b(*)}"
end
def a(**)
  /#{b(**)}/
end
def a(&)
  `#{b(&)}`
end
def a(*)
  c { "#{_1}#{b(*)}" }
end
def a(...)
  <<~A
    #{b(...)}
    c
  A
end
