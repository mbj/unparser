a = foo 1 rescue b, c = 1
a += foo 1 rescue b, c = 1
a[1] ||= foo.bar 1 rescue b, c = 1
a = foo 1 do end rescue b, c = 1
a = foo 1 rescue b = bar 2 rescue c, d = 1
a, b = foo 1 rescue c
a, b = foo 1 rescue c, d = 1
a, b = foo 1 do end rescue c
a, b = foo (c) {} rescue d
a = b = c ||= foo 1 rescue d rescue e
a = b ||= foo 1 rescue c rescue d, e = 1
a &&= b += foo 1 rescue c rescue d and e
a &&= (b += foo 1 rescue c) rescue d and e
a[1] = b = foo 1 rescue c rescue d

def a = not b rescue c
def a = not not b rescue c
def a = not (b) rescue c

case a
in 1
  foo rescue not b in c
in 2
  a = b = foo (c) {} rescue d in 3
in 4
  a = b = foo 1 rescue c rescue d, e = 1
end
