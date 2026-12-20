case foo
in %s[a b]
end
case foo
in %r[foo]
end
case foo
in %r[/foo.+bar/]
end
case foo
in %r:/foo.+bar/:
end
case foo
in %x(rm -rf /)
end
case foo
in %i[]
end
case foo
in %w[]
end
case foo
in %q[a b c #{foo}]
end
case foo
in %q[a b c $FILE]
end
a in b, and c

# Issue #533: Word arrays
a => %w[a\ b]
a => %w[\[ \] \\]
a => %w[a
b]
a => %i[a\ b "]
a => A(%w[a b])
a => B[%w[a\ b], c]
a => [*, %w[a\ b], *]
a in %W[#{a}b\\ c]
a in %I[a= []= #{b}]
case a
in %w[a\ b] then b
in %w[a\ b].. then c
in ...%W[a#{b} \[]
in %w[a]..%w[b] | (%w[c] | [%w[d]]) then c
end
