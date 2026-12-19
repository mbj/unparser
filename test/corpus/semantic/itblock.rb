x { it }

-> { it }

# Issue #502: Local variables that are not assigned
x { "#{it}" }
x { it; a = 1 }
"#{a}"
