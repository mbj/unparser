# -*- encoding: iso-8859-1 -*-
# Issue #517: Unicode escapes
:"\u00e9"
:"a\u{1f600}"
:a
{ "\u00e9": 1 }
:"\u00e9#{a}"
:"\u00e9\n#{a}"
"\u00e9#{a}"
"a\u00e9
\u3042
b" "c"
"\u00e9#{"\u00e9"}"
`\u00e9 #{a}`
/\u00e9/
<<A
  \u00e9
  #{a}
  a
  b
  c
  d
  e
  f
  g
A
