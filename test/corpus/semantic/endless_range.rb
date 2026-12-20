# Issue #532: Statements that end in an endless range
x = 1..;
b
x = y = 1...;
b
x += 1..;
b
a, b = 1..;
c
a rescue 1..;
b
a => 1..;
b
a.b = 1..; # comment
-c
x = 1..;

def a = 1..;
foo { x = 1..; b }
foo { x = 1.. }
def d; return 1..; b; end
while a = 1..; b end
while a = 1..; end
if a = 1..; b else c end
case a
when 1.. then b
when 1..;
end
case a
in 1..;
in b if c = 1..;
end
if a = 1..; end
until a = 1..; b end
class << a = 1..; b end
1..;
:"a..
#{b}"
b
1..
