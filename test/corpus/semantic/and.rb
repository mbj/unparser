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
