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
