# Issue #531: Several statements in an interpolation
"#{a; b}"
"x#{a; b}y#{}"
"#{a; b}\n#{c}\nd"
`#{a; b}`
:"#{a; b}"
/#{a; b}c/x
"#{(a; b)}"
"#{a = 1; a}"
"#{a rescue b; c}"
"#{1..; b}"
"#{a if b; c}"
"#{foo { |x| y; z }; def a; end; b}"
"#{a, b = c; "#{d; e}"}"
"#{a
b}"
<<~A
  a#{b; c}
  d
A
<<~`A`
  a#{b; c}

A
