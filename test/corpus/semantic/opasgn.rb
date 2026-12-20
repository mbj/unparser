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

# Issue #515: Operators before an assignment
1 - -x += 9
1 + !x ||= 9
1 - ~x = 9
1 - - -x = 9
1 - -x.y = 9
1 - -x
1 - x = 2
1 - x = 2 and 3
1 + 2 * x = 2 and 3
1 - -x = 2 or 3
-x = 1 and b
~x += 1 and b
a && -x = 1 and b
a == b.c = 1 and d
a.b(x = 1) && c
a.!(x = 1) && c
-(x = 1) && b
