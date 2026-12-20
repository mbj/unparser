- 1
-
1
1..- 1
--1
- 1.5

case not 1 in 2
in false
end

case 1 or not a in 2
in 1
end

case not(a in 1) in 2
in true
end

# Issue #499: Negated binary operators
not a == b
not(a == b)
not a =~ b
not /(?<a>.)/ =~ b
not !a == b
not not a == b
not a + b < c
not a.==(b, c)
foo(not(a == b))
a && not(b == c)
a and not b == c
-2 ** 10
-2.0 ** a
