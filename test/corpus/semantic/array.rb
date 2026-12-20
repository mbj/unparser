# Issue #463: Keyword splats
def a(**)
  [**]
end
[**a, b: 1]
[a: 1]
return 1, **b
