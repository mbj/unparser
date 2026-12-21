if foo
  /\n
/
end

# Issue #509: Characters that are read as the end of the file
/\cZa/
/[\s\0\C-d\C-z]#{a}\c@\cZ/
/\cD\//

# Issue #554: Slashes and an unbalanced brace
/[\/{]/
/a\/{#{b}\/c/
%r! // [^\n]* | \{ [^}]* \}? !mx
/\\\/{/
