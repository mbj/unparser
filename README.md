unparser
========

![CI](https://github.com/mbj/unparser/workflows/CI/badge.svg)
[![Gem Version](https://img.shields.io/gem/v/unparser.svg)](https://rubygems.org/gems/unparser)
[![Duel](https://raw.githubusercontent.com/mbj/unparser/duel/badge/badge.svg)](https://github.com/mbj/unparser/actions/workflows/perf.yml)

Generate equivalent source for ASTs from [parser](https://github.com/whitequark/parser).

The following constraints apply:

* No support for macruby extensions
* Only support for the [modern AST](https://github.com/whitequark/parser/#usage) format
* Only support for Ruby >= 3.3

Notable Users:

* [mutant](https://github.com/mbj/mutant) - Code review engine via mutation testing.
* [ruby-next](https://github.com/ruby-next/ruby-next) - Ruby Syntax Backports.
* Many other [reverse-dependencies](https://rubygems.org/gems/unparser/reverse_dependencies).

(if you want your tool to be mentioned here please PR the addition with a TLDR of your use case).

Public API:
-----------

While unparser is in the `0.x` versions its public API can change any moment.
I recommend to use `~> 0.x.y` style version constraints that should give the best mileage.

Usage
-----

```ruby
require 'parser/current'
require 'unparser'

ast = Unparser.parse('your(ruby(code))')

Unparser.unparse(ast) # => 'your(ruby(code))'
```

To preserve the comments from the source:

```ruby
require 'parser/current'
require 'unparser'

ast, comments = Unparser.parser.parse_with_comments(Unparser.buffer('your(ruby(code)) # with comments'))

Unparser.unparse(ast, comments: comments) # => 'your(ruby(code)) # with comments'
```

Passing in manually constructed AST:
```ruby
require 'parser/current'
require 'unparser'

module YourHelper
  def s(type, *children)
    Parser::AST::Node.new(type, children)
  end
end

include YourHelper

node = s(:def,
  :foo,
  s(:args,
    s(:arg, :x)
  ),
  s(:send,
    s(:lvar, :x),
    :+,
    s(:int, 3)
  )
)

Unparser.unparse(node) # => "def foo(x)\n  x + 3\nend"
```

Note: DO NOT attempt to pass in nodes generated via `AST::Sexp#s`, these ones return
API incompatible `AST::Node` instances, unparser needs `Parser::AST::Node` instances.

Equivalent vs identical:

```ruby
require 'unparser'

node = Unparser.parse(<<~'RUBY')
  %w[foo bar]
RUBY

generated = Unparser.unparse(node) # ["foo", "bar"], NOT %w[foo bar] !

code == generated                 # false, not identical code
Unparser.parse(generated) == node # true, but identical AST
```

Summary: unparser does not reproduce your source! It produces equivalent source.

To find where each node ended up in the generated source:

```ruby
require 'unparser'

node = Unparser.parse('foo(1, bar)')

source, source_map = Unparser.unparse_with_source_map(node)

argument = node.children.last # s(:send, nil, :bar)

source_map.for_node(argument).map { |entry| source[entry.generated_range] } # => ["bar"]
```

Nodes are looked up by identity, so pass the node objects from the AST you unparsed.
A range counts characters, not bytes, and covers the node's own text: the indentation,
comments and newlines around it are left out. A heredoc has two entries, its opening
and its body. An empty argument list writes nothing and has no entry.

A heredoc body is written after the line its opening is on, so it can land inside the
range of a node that spans that line break, even one that is not the heredoc's parent.
In `foo(<<-HEREDOC, bar { ... })` the range of the block includes the heredoc body.

To find the tokens of each node in the generated source, such as the selector of a call
or the keyword and `end` of a `def`:

```ruby
require 'unparser'

node = Unparser.parse('foo.bar(1)')

source, locations = Unparser.unparse_with_locations(node)

location, = locations.for_node(node) # a Parser::Source::Map::Send

location.selector.source # => "bar"
location.begin.source    # => "("
```

`unparse_with_locations` parses the generated source again to find the tokens, so it takes
about twice as long as `unparse`. If the range of each node is enough, use
`unparse_with_source_map`, which does not need that extra parse.

`for_node` returns an array, like the source map does: most nodes have one location, but a
node object used at more than one place in the AST has one for each, in the order they were
written. A location without an expression, like that of empty arguments written without
parentheses, has nothing to order it by, so those come last.

Each node gets the location the parser computed for the node at the same place in the
parsed source, so its tokens and ranges follow the parser's conventions.
The `static_local_variables` you pass are declared when the source is parsed again, so a
local variable that is one only through them gets its location too. For a subtree whose
local variables are assigned outside of it, like `foo(a)` taken out of `a = 1; foo(a)`, pass
them, or `a` is parsed back as a method call and has no location.

An `explicit_encoding` is written as a magic comment in front of the source, so its strings
parse as they were written. The exception is source that starts with a byte order mark, as
the parser reads the encoding from the mark. Whatever encoding the parser reads it in, the
ranges count characters of the returned source and point into a buffer holding it, which
reads each `\r\n` as `\n` like every `Parser::Source::Buffer` does.

Where the two ASTs differ, the nodes of that subtree have no location, which happens only
for an AST the parser would not build from the returned source. Source that does not parse
on its own, like `foo(...)` outside of a method that takes `...`, a string that is not valid
in its encoding, a magic comment naming an unknown encoding, or source in an encoding that is
not ASCII compatible or that it does not convert back from, like UTF8-MAC, has no locations
at all.

For a node parsed from source, `token_pairs` pairs each of its tokens in that source with
the same token in the generated source:

```ruby
node = Unparser.parse('foo do |x| x end')

_source, locations = Unparser.unparse_with_locations(node)

pairs, = locations.token_pairs(node)

pairs.transform_values { |original, generated| [original.source, generated.source] }
# => { begin: ["do", "{"], end: ["end", "}"], expression: ["foo do |x| x end", "foo { |x|\n  x\n}"] }
```

Tokens are paired by role, so their text can differ, and a token on only one side, like the
`=` of an endless `def` that is written with `end`, is left out.

Ruby Versions:
--------------

Unparser's primary reason for existence is mutant and its
supported [Ruby-Versions](https://github.com/mbj/mutant#ruby-versions).

Basically: All non EOL MRI releases.

If you need to generate Ruby Syntax outside of this band feel free to contact me (email in gemspec).

Testing:
--------

Unparser currently successfully round trips almost all ruby code around. Using Ruby >= 2.6.
If there is a non round trippable example that is NOT subjected to known [Limitations](#limitations).
please report a bug.

On CI unparser is currently tested against rubyspec with minor [excludes](https://github.com/mbj/unparser/blob/main/spec/integrations.yml).

Limitations:
------------

Source parsed with magic encoding headers other than UTF-8 and that have literal strings.
where parts can be represented in UTF-8 will fail to get reproduced.

A fix is possible as with latest updates the parser gem carries the information.

Example:

Original-Source:
```ruby
# -*- encoding: binary -*-

"\x98\x76\xAB\xCD\x45\x32\xEF\x01\x01\x23\x45\x67\x89\xAB\xCD\xEF"
```

Original-AST:
```
(str "\x98v\xAB\xCDE2\xEF\x01\x01#Eg\x89\xAB\xCD\xEF")
```

Generated-Source:

```ruby
"\x98v\xAB\xCDE2\xEF\x01\x01#Eg\x89\xAB\xCD\xEF"
```

Generated-AST:

```
(str "\x98v\xAB\xCDE2\xEF\u0001\u0001#Eg\x89\xAB\xCD\xEF")
```

Diff:

```
@@ -1,2 +1,2 @@
-(str "\x98v\xAB\xCDE2\xEF\x01\x01#Eg\x89\xAB\xCD\xEF")
+(str "\x98v\xAB\xCDE2\xEF\u0001\u0001#Eg\x89\xAB\xCD\xEF")
```

Installation
------------

Install the gem `unparser` via your preferred method.

People
------

Various people contributed to this repository. See [Contributors](https://github.com/mbj/unparser/graphs/contributors).

Included Libraries
------------------

For dependency reduction reasons unparser ships vendored (and reduced) versions of:

* [abstract_type](https://github.com/dkubb/abstract_type) -> Unparser::AbstractType
* [adamantium](https://github.com/dkubb/adamantium) -> Unparser::Adamantium
* [anima](https://github.com/mbj/anima) -> Unparser::Anima
* [equalizer](https://github.com/dkubb/equalizer) -> Unparser::Equalizer
* [memoizable](https://github.com/dkubb/memoizable) -> Unparser::Adamantium
* [mprelude](http://prelude.rubyforge.org/) -> Unparser::Either

Contributing
-------------

* Fork the project.
* Make your feature addition or bug fix.
* Add tests for it. This is important so I don't break it in a
  future version unintentionally.
* Commit, do not mess with version
  (if you want to have your own version, that is fine but bump version in a commit by itself I can ignore when I pull)
* Send me a pull request. Bonus points for topic branches.

Known Users
-------------

* [RailsRocket](https://www.railsrocket.app) - A no-code app builder that creates Rails apps

License
-------

See LICENSE file.
