# Issue #503: Variables without braces
"#@a #@@a #$a #$1 #$&"
/#@a #@@a #$a #$1 #$&/
`#@a #@@a #$a #$1 #$&`

<<A
#@a #$&
#{b}
\\c
d
e
f
A

<<~`A`
  #@a
  a

  #$1 #{b}
A
