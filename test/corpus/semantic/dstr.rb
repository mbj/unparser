<<DOC
DOC

<<'DOC'
DOC

<<~DOC
DOC

<<~'DOC'
DOC

<<DOC
  a
DOC

<<'DOC'
  a
DOC

<<DOC
  a
  #{}
DOC

<<~DOC
  a
  #{}
DOC

<<~DOC
  a
  #{}
  b
DOC

# Heredoc escapes: a backslash line between an interpolation and a following line
<<~DOC
  #{}
  \n
  b
DOC

<<~DOC
  #{}
  \\d
  b
DOC

<<~DOC
  a
    b
DOC

<<'DOC'
a

b
DOC

<<'DOC'
 a

 b
DOC

<<'DOC'
 a\nb
DOC

<<DOC
#{}a
 #{}a
DOC

<<DOC
  #{}
  \#{}
DOC

<<DOC
 a#{}b
 c
DOC

<<~DOC
  #{}
DOC

if true
  <<~DOC
    #{}
  DOC
end

if true
  <<~DOC
    b#{}
  DOC
end

if true
  <<~DOC
    #{}a
  DOC
end

if true
  <<-'DOC'
   a

   b
  DOC
end

"#{}a"

%(\n"#{}"\n)

%Q(-\n"#{}"\n)

"a
#{}
b"

"a\n#{}
b"

"a
#{}\nb"

'a' \
"#{}"

"" "" ""

"a#{@a}" "b"
"a#@a" "b"
"a#$a" "b"
"a#@@a" "b"

# Issue #412: Multiline dynamic strings without trailing newline
"\n\n #{x}"
"\n#{x}"
"#{x}\n"
"foo\n#{x}"

# Issue #415: Performance with repeated interpolations
"foo: #{a}\n\nfoo: #{a}\n\n"
"foo: #{a}\n\nfoo: #{a}\n\nfoo: #{a}\n\n"
"foo: #{a}\n\nfoo: #{a}\n\nfoo: #{a}\n\nfoo: #{a}\n\n"
"foo: #{a}\n\nfoo: #{a}\n\nfoo: #{a}\n\nfoo: #{a}\n\nfoo: #{a}\n\n"

# Issue #495: Escapes in a string followed by another string
"a\\
#{x}
\\d\\\"
b"

"a\\
\"\#{a}\"
\#@a
\#$a
# #a
#{x}
b"

"\\
a\r
b\nc\n
#{x}
b"

"\\d
#{x}
b" "a"

# Issue #520: Long heredocs in an interpolation
foo("#{<<~A}\n", 1)
  a
  b
  c
  d
  e
  f
  g
  #{h} "i"
A

"a\n#{<<~"A"}\n#{<<~'B'}"
  a #{b}
    c
  d #{e}
  f #{g}
  #{h}
A
  a
  #{b}
  c
  d
  e
  f
  g
  h
B

<<~A
  a
  b
  c
  d
  #{<<~B}
    a
    b
    c
    d
    e
    f
    g
    h
  B
  e
  f
  g
A

"#{foo { a = <<~A; a }}"
  a
  b
  c
  d
  e
  f
  g
  h
A
