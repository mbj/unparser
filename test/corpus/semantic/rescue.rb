module M
  raise
rescue => e
  e
end
class A
  class << self
  rescue
    else
  ensure
  end
end
module A
rescue
end
begin; rescue => A[1]; end
begin; rescue => A[1, 2]; end
begin; rescue => A[1, 2, 3]; end
module A; x = 1; rescue; end

# Issue #516: Ternaries
begin
rescue a ? B : C
end
begin
rescue a ? B : C, D => e
end
begin
rescue A, b ? C : D => e
end
begin
rescue a ? b ? C : D : E
end
begin
rescue *a ? b : c
end
