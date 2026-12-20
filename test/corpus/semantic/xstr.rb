# Issue #513: Backslashes
`a \#{b} \#@b \#$b # #b \#`
`a \\n \n b\n`
`a \\\` \\`
`a
  \\1 \n
b #{c} \\#{c}\\`
%x(a "\\1" `b`)

<<`A`
a \\n \n b `c` \`
\#{b} #{c}

A

<<~`A`
  a \\n
    \#{b}

  #{c}
A
