y["#{42}\n"] += "#{42}\n"

# Issue #500: Arrays assigned inside of another expression
foo(a = [1, 2])
foo(a = [1, 2], 3)
foo(@a = [1, 2], A = [3, 4])
a = b = [1, 2]
[a = [1, 2], 3]
{ a: b = [1, 2], c: 3 }
a && b = [1, 2]
a, b = c = [1, 2]
return a = [1, 2]
while a = [1, 2]; end
foo(a = [*b, 1])
a = *b
a = *b, 1
