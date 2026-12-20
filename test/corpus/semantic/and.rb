a...b or c...d
a...b and c...d

if a...b or c...d
end

if a...b and c...d
end

a and b and c
(a and b) and c
a and (b and c)
a and b or c
(a and b) or c
a and (b or c)
a or b and c
(a or b) and c
a or (b and c)

# Issue #501: Assignments in the middle
a and b = c and d
a and b = c or d
a or b = c or d
a or b = c and d
a and b and c = d and e
a and b.c = d and e
a and b.c = d
a and b[1] ||= c and d
a and (b = c and d)
a && (b = c) && d
not a = b and c
a and not b = c and d
a and !b and c

# Issue #521: Grouping of the right operand
a and b || c
a and b && c
a or b || c
a or b && c
a and b || c and d
a and b || c && d
a and b && return
a and b || c = 1 and d
(a and b || c)
not(a and b || c)
a if b and c || d
"#{a and b || c}"

# Issue #534: Ranges and pattern matches as the right operand
a and 1..2
a or 1...2
a and 1..2 or b
a and b || 1..2
a and (b and 1..2)
a and b => c
not a and 1..2
a and (1..2)
foo((a and 1..2))
if a and b..c
end
if a or b...c
end

# Issue #521: Values
foo(a && return)
foo(a && b && return, b || c)
[a || return]
{ a: b && return, b => c || return }
return a && return
a ||= b && return
a += b || return
a, b = c && return
a, b = b, c || return
a.b = c && return
a[b] = c || return
def a(b = c && return, d: e || return)
end
case a
when b || return
end
