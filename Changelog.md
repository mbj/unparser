# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.10.0] - 2026-12-25

### Added

- `Unparser.unparse_with_source_map` and `Unparser.unparse_ast_with_source_map`, which also return a source map from each AST node to its range in the generated source ([#434](https://github.com/mbj/unparser/pull/434))
- `Unparser.unparse_with_locations` and `Unparser.unparse_ast_with_locations`, which also return an `Unparser::Locations` with the location of each AST node and its tokens in the generated source. They parse the generated source again to find them, so they are slower than `Unparser.unparse`. `Unparser::Locations#token_pairs` pairs the tokens of a node parsed from source with the same tokens in the generated source ([#476](https://github.com/mbj/unparser/pull/476))
- Support for the syntax that is new in Ruby 4.1: `&nil` parameters, and a trailing comma in the parameters of a method definition. It needs Prism 2 ([#485](https://github.com/mbj/unparser/pull/485))

### Changed

- Require version 3.3.7.2 or later of the parser gem, which Prism's translation layer needs on Ruby 3.4 and later
- Remove the emitter of `in_match` nodes. The parser gem only builds them for the one-line `expr in pattern` of Ruby 2.7, which Ruby 3.0 and later parse to a `match_pattern_p` node
- Update the vendored Memoizable to 0.5.1. Memoizing a method allocates one object less each time, which is up to 7% fewer allocations for an unparse ([#493](https://github.com/mbj/unparser/pull/493))
- Unparse faster with fewer allocations. Building the local variable scope once per unparse, not once for each `def`, `class`, and `module` around a node, takes about 20% off the time and 24% off the allocations ([#541](https://github.com/mbj/unparser/pull/541)). Keeping whether each selector parses as a constant takes off about 16% more ([#543](https://github.com/mbj/unparser/pull/543))

### Fixed

- Parse with Prism on Ruby 3.4.0, as on every other release of Ruby 3.4. The version check took `3.4.0` to be the same as `3.4`, so that one release parsed with the parser gem
- Unparsing of heredocs with a backslash or `\n` escape after an interpolation ([#472](https://github.com/mbj/unparser/pull/472))
- Round trip strings, symbols, regexps, and backticks with several statements in an interpolation, such as `"#{a; b}"`, which raised an error ([#531](https://github.com/mbj/unparser/issues/531))
- Keep the brackets of an array that is assigned inside of another expression. `foo(a = [1, 2])` unparsed as `foo(a = 1, 2)`. `a = [1, 2]` now keeps them too, where it unparsed as `a = 1, 2` ([#500](https://github.com/mbj/unparser/issues/500))
- Keep the comma of `|(a), |`, which unparsed as `|(a)|` and then takes the whole argument apart, not only its first element ([#514](https://github.com/mbj/unparser/issues/514))
- Round trip code that reads a local variable bound by pattern matching. `h => {a:}; "#{a}"` raised `UnsupportedNodeError`, and `(x in a) if a` unparsed as a different program
- Round trip strings that interpolate a block parameter such as `&a`, a block-local variable, a numbered parameter, `it`, or a named capture, which raised `UnsupportedNodeError` ([#502](https://github.com/mbj/unparser/issues/502))
- Round trip strings and regexps that interpolate a local variable assigned in the call of a block, such as `(a = b).each { }; "#{a}"`, which raised `UnsupportedNodeError` ([#519](https://github.com/mbj/unparser/issues/519))
- Round trip strings, symbols, regexps, and backticks that pass anonymous arguments along, such as `def a(...) = "#{b(...)}"`, which raised `UnsupportedNodeError` ([#555](https://github.com/mbj/unparser/issues/555))
- Keep instance, class, global, and `$1` style variables interpolated in a dynamic symbol. `:"a#@b"` unparsed as `:"a"` ([#487](https://github.com/mbj/unparser/pull/487))
- Keep the semicolon after a statement that ends in an endless range. `x = 1..;` before another statement `b` unparsed as `x = 1..b` ([#532](https://github.com/mbj/unparser/issues/532))
- Round trip instance, class, and global variables, `$1`, and `$&` interpolated without braces in heredocs, regexps, and backticks, which raised a `NoMethodError` or a `TypeError` ([#503](https://github.com/mbj/unparser/issues/503))
- Escape backslashes and `#{` in backticks. `` `a \#{b}` `` unparsed as `` `a #{b}` ``, which interpolates `b`, and `\\n` as `\n` ([#513](https://github.com/mbj/unparser/issues/513))
- Don't indent the lines of a dynamic symbol or backticks that come after a newline in it. Inside of a method, they got the indentation of the code around them, which changed the symbol or the command ([#559](https://github.com/mbj/unparser/issues/559))
- Keep the parentheses of `not(a in b)`, `foo(not(a && b))`, and the like, which unparsed as a different program ([#488](https://github.com/mbj/unparser/pull/488))
- Keep the parentheses of `not(a == b)` and other binary operators. It unparsed as `!a == b`, which only negates `a` ([#499](https://github.com/mbj/unparser/issues/499))
- Write `and` / `or` where the right operand needs it. `a and b || c` unparsed as `a && b || c`, which is another program. Never write them in an argument or a value, where `foo(a && return)` unparsed as `foo(a and return)` ([#521](https://github.com/mbj/unparser/issues/521))
- Write `and` / `or` before a range, a flip-flop, or a pattern match. `a and 1..2` unparsed as `a && 1..2`, and `a and b => c` as `a && b => c`, which are other programs ([#534](https://github.com/mbj/unparser/issues/534))
- Keep `|(a)|` and `[**a]`, which unparsed as `|a|` and `[{ **a }]`. To tell them apart, they now parse to `s(:procarg0, s(:begin, s(:arg, :a)))` and `s(:array, s(:kwargs, ...))`. An AST from `parser` itself unparses as before ([#463](https://github.com/mbj/unparser/issues/463))
- Keep a call of `-@` or `+@` on a number, such as `2.-@`, which unparsed as the literal `-2` ([#488](https://github.com/mbj/unparser/pull/488))
- Write `and` / `or` after every kind of assignment. `a ||= 1 and b` unparsed as `a ||= 1 && b`, which assigns the result of both ([#489](https://github.com/mbj/unparser/pull/489))
- Write `and` / `or` after an assignment in the middle. `a and b = c and d` unparsed as `a && b = c && d`, which assigns the result of both ([#501](https://github.com/mbj/unparser/issues/501))
- Keep an assignment after a unary or binary operator together. `1 - -x += 9` unparsed as `1 - x += 9.-@`, and `-x = 1 and b` as `-x = 1 && b`. `1 - -x` now unparses as that, not as `1 - x.-@` ([#515](https://github.com/mbj/unparser/issues/515))
- Round trip a `rescue` modifier after a command or an assignment. `a = b c rescue d => e`, `a, b = c d rescue e`, and `def a = not b rescue c` unparsed as a different program, or as none ([#490](https://github.com/mbj/unparser/pull/490))
- Write a ternary after `rescue` as one. `rescue a ? B : C` unparsed with a regular `if`, which is a syntax error there ([#516](https://github.com/mbj/unparser/issues/516))
- Round trip regexps with an escaped Ctrl-D, Ctrl-Z, or null character on Ruby 3.3, such as `/\cZa/`, which raised a `RuntimeError` ([#509](https://github.com/mbj/unparser/issues/509))
- Unparse ranges with any array at either end, such as `[1]..[2]`, which raised a `KeyError`. Strings with whitespace or brackets in them, as in `["a b"]..`, unparsed as `%w[a b]..` ([#518](https://github.com/mbj/unparser/issues/518))
- Keep a byte order mark before a comment that names an encoding. Without it, the parser gem read the strings of the output in another encoding ([#480](https://github.com/mbj/unparser/issues/480))
- Read source in the encoding that a comment names the way vim does, as in `# vim: set fileencoding=euc-jp`. Ruby reads that comment, but the parser gem doesn't, so `Unparser.parse` raised `EncodingError` for source that isn't valid UTF-8 ([#560](https://github.com/mbj/unparser/issues/560))
- Keep unicode escapes in symbols, backticks, and strings with an interpolation when the source has another encoding than UTF-8. `:"\u00e9"` unparsed as `:é`, and `"\u00e9#{a}"` raised `UnsupportedNodeError` ([#517](https://github.com/mbj/unparser/issues/517))
- Unparse regexps with a slash where neither `/` nor `%r{` works as the delimiter without escaping it, such as `/[\/{]/`, which raised a `RuntimeError` ([#554](https://github.com/mbj/unparser/issues/554))
- Raise `UnsupportedNodeError` right away for a long dynamic string that does not round trip. The time that took doubled with each part of the string ([#496](https://github.com/mbj/unparser/issues/496))
- Escape the words of an array in a pattern. `a => %w[a\ b]` unparsed as `a => %w[a b]`, and ``a => %W[a#{b}c]`` raised an error. Keep such an array inside of another pattern, where `[%w[a], b]` unparsed as `[["a"], b]` ([#533](https://github.com/mbj/unparser/issues/533))
- Round trip more strings that span several lines and have a backslash, a literal `#{`, or a carriage return, which raised `UnsupportedNodeError` ([#495](https://github.com/mbj/unparser/issues/495))
- Round trip long heredocs inside of an interpolation, as in `"#{<<~A}"`, which raised `UnsupportedNodeError` ([#520](https://github.com/mbj/unparser/issues/520))
- `bin/unparser --literal` with a string given by `--evaluate`, which raised `NameError` ([#548](https://github.com/mbj/unparser/issues/548))
- Keep a comment that names an encoding off the first line, or the second after a shebang, where it was not on that line in the source. Ruby then read the output in that encoding, and with an encoding it doesn't know, the output did not parse ([#477](https://github.com/mbj/unparser/issues/477))
- Don't write a string with a newline in it after a heredoc on the same line. In `foo(<<-A, <<-B)`, the second heredoc could unparse as such a string, and the body of the first then started inside of it ([#467](https://github.com/mbj/unparser/pull/467))
- Don't change the string of a selector, which warned that the string returned by `Symbol#to_s` will be frozen, on Ruby 3.4 and later with deprecation warnings on. For a selector that isn't ASCII, the warning quoted it in bytes that `JSON` could not write ([#478](https://github.com/mbj/unparser/pull/478))
- Round trip regexps that an escaped newline continues after the body of a heredoc, which raised `UnsupportedNodeError` on Ruby 3.4 and later. The parts of such a regexp now parse to one `str` node ([#567](https://github.com/mbj/unparser/issues/567))

## [0.9.0] - 2026-03-19

### Changed

- Remove Concord and vendor updated Equalizer ([#426](https://github.com/mbj/unparser/pull/426))

### Fixed

- All links in Included Libraries section

### Removed

- Support for Ruby 3.2

## [0.8.2] - 2026-02-24

### Added

- Ruby 4.0 specs and CI support ([#423](https://github.com/mbj/unparser/pull/423))

### Changed

- Update to RSpec 4 ([#422](https://github.com/mbj/unparser/pull/422))

### Fixed

- `NoMethodError` when exception backtrace is nil ([#424](https://github.com/mbj/unparser/pull/424))

### Removed

- Ruby 3.1 leftovers ([#420](https://github.com/mbj/unparser/pull/420))

## [0.8.1] - 2025-11-02

### Fixed

- Multiline dynamic strings without trailing newline ([#412](https://github.com/mbj/unparser/pull/412))
- Exponential performance degradation with repeated interpolations ([#415](https://github.com/mbj/unparser/pull/415))

## [0.8.0] - 2025-05-29

### Added

- `prism` parser support for Ruby 3.4 ([#387](https://github.com/mbj/unparser/pull/387), [viralpraxis](https://github.com/viralpraxis))

## [0.7.0] - 2025-03-16

### Changed

- Interface changes ([#366](https://github.com/mbj/unparser/pull/366))

### Fixed

- All known dstring issues ([#366](https://github.com/mbj/unparser/pull/366))

## [0.6.15] - 2024-06-10

### Fixed

- Additional keyword dispatch ([#373](https://github.com/mbj/unparser/pull/373))

## [0.6.14] - 2024-06-10

### Removed

- Support for Ruby 3.0, its EOL ([#369](https://github.com/mbj/unparser/pull/369))

## [0.6.13] - 2024-02-01

### Fixed

- Unparsing of symbols that do not round trip under `#inspect` ([#361](https://github.com/mbj/unparser/pull/361))

## [0.6.12] - 2024-01-10

### Fixed

- Conditionals with empty bodies ([#355](https://github.com/mbj/unparser/pull/355))

## [0.6.11] - 2023-10-31

### Removed

- Support for Ruby 2.7 ([#354](https://github.com/mbj/unparser/pull/354))

## [0.6.10] - 2023-10-31

### Fixed

- Missing heredocs on op-assign rhs ([#351](https://github.com/mbj/unparser/pull/351))

## [0.6.9] - 2023-10-08

### Fixed

- Crash on kwrestarg hash member ([#348](https://github.com/mbj/unparser/pull/348))
- {begin,end}less {i,e}range flipflops ([#349](https://github.com/mbj/unparser/pull/349))

## [0.6.8] - 2023-06-14

### Fixed

- Binary operator with csend receiver ([#347](https://github.com/mbj/unparser/pull/347), [#345](https://github.com/mbj/unparser/issues/345))

## [0.6.7] - 2023-01-08

### Security

- Add required MFA for rubygems pushes ([#338](https://github.com/mbj/unparser/pull/338))

## [0.6.6] - 2023-01-06

### Added

- Support for Ruby 3.2 syntax ([#336](https://github.com/mbj/unparser/pull/336))

## [0.6.5] - 2022-04-17

### Fixed

- Emitting of heredocs within block that has arguments ([#312](https://github.com/mbj/unparser/pull/312), [#311](https://github.com/mbj/unparser/issues/311))

### Removed

- Ruby 2.6 support as its EOL ([#313](https://github.com/mbj/unparser/pull/313))

## [0.6.4] - 2022-02-12

### Added

- 3.1+ syntax support ([#299](https://github.com/mbj/unparser/pull/299))
- 3.0+ node support for `find_pattern` and `match_rest` ([#300](https://github.com/mbj/unparser/pull/300))
- `parser` gem derived round trip tests ([#298](https://github.com/mbj/unparser/pull/298))
- Round trip tests dynamically derived from the `parser` gems test suite to CI ([#298](https://github.com/mbj/unparser/pull/298))

### Fixed

- Emit of `match_pattern` vs `match_pattern_p` ([#297](https://github.com/mbj/unparser/pull/297))

## [0.6.3] - 2022-01-16

### Changed

- Depend on parser-3.1.0. This is not yet Ruby 3.1 syntax support, only supporting the existing feature set on an updated `parser` gem ([#290](https://github.com/mbj/unparser/pull/290))

## [0.6.2] - 2021-11-09

### Fixed

- Unary operator with argument ([#281](https://github.com/mbj/unparser/pull/268))

## [0.6.1] - 2021-11-08

### Fixed

- Binary operator with kwargs argument ([#279](https://github.com/mbj/unparser/pull/279))

### Removed

- Ruby 2.5 support since its EOL ([#268](https://github.com/mbj/unparser/pull/268))

## [0.6.0] - 2021-01-06

### Changed

- Raise `Unparser::InvalidNode` error in some cases when unparsing invalid AST ([#245](https://github.com/mbj/unparser/pull/245))
- `Unparser.unparse` into an official public API ([#245](https://github.com/mbj/unparser/pull/245))

### Removed

- Lots of dependencies ([#245](https://github.com/mbj/unparser/pull/245))

## [0.5.7] - 2020-12-25

### Fixed

- Heredocs in return arguments ([#244](https://github.com/mbj/unparser/pull/244))

## [0.5.6] - 2020-12-25

### Added

- Full Ruby 3.0 syntax support ([#233](https://github.com/mbj/unparser/pull/233))

## [0.5.5] - 2020-12-24

### Fixed

- in-pattern without body ([#231](https://github.com/mbj/unparser/pull/231))

## [0.5.4] - 2020-11-04

### Fixed

- Forced ternary on control keyword ([#191](https://github.com/mbj/unparser/pull/191))

## [0.5.3] - 2020-10-18

### Changed

- Add required ruby version `>= 2.5` to gemspec

## [0.5.2] - 2020-10-16

### Added

- `Unparser.unparse_validate` interface

### Fixed

- Unary csends to emit correctly

## [0.5.1] - 2020-10-09

### Changed

- Emit empty `dstr` as `%()`

## [0.5.0] - 2020-10-08

### Added

- 2.7 syntax support
- `--literal` mode for CLI

### Fixed

- Lots of edge cases via leveraging parser specs

## [0.4.9] - 2020-09-10

### Changed

- Packaging to avoid git in gemspec

## [0.4.8] - 2020-05-25

### Added

- `Unparser::Color` module for colorized source diffs

### Changed

- Specific node type when unparser fails on an unknown node type ([#150](https://github.com/mbj/unparser/pull/150))
- Significantly improve verifier (only useful for debugging)

## [0.4.7] - 2020-01-03

### Added

- Support for endless ranges

### Changed

- Allow parser 2.7, even while syntax is not yet supported. This reduces downstream complexity

## [0.4.6] - 2020-01-02

### Changed

- Allow parser dependency to ~> 2.6.5

## [0.4.5] - 2019-05-10

### Changed

- Bump parser dependency to ~> 2.6.3

## [0.4.4] - 2019-03-27

### Changed

- Bump parser dependency to ~> 2.6.2

## [0.4.3] - 2019-02-24

### Changed

- Bump parser dependency to ~> 2.6.0

## [0.4.2] - 2018-12-04

### Changed

- Drop hard ruby version requirement. Still officially only supporting 2.5

## [0.4.1] - 2018-12-03

### Fixed

- Unparsing of `def foo(bar: bar())`

## [0.4.0] - 2018-12-03

### Added

- Experimental `Unparser.{parser,parse,parse_with_comments}`

### Changed

- Modern AST format

## [0.3.0] - 2018-11-16

### Removed

- Support for Ruby < 2.5

## [0.2.8] - 2018-07-18

### Added

- Emitters for `__FILE__` and `__LINE__` ([#70](https://github.com/mbj/unparser/pull/70))

## [0.2.7] - 2018-02-09

### Changed

- Allow ruby_parser 2.5

## [0.2.6] - 2017-05-30

### Changed

- Reduce memory consumption via not requiring all possible parsers
- Allow Ruby 2.4
- Update parser dependency

## [0.2.5] - 2016-01-24

### Added

- Support for Ruby 2.3

### Changed

- Bump parser dependency to ~> 2.3.0
- Trade uglier for more correct dstring / dsyms

### Removed

- Support for Ruby < 2.1

## [0.2.4] - 2015-05-30

### Changed

- Relax parser dependency to ~> 2.2.2

## [0.2.3] - 2015-04-28

### Changed

- Compatibility with parser ~> 2.2.2, > 2.2.2.2

## [0.2.2] - 2015-01-14

### Added

- Really add back unofficial support for 1.9.3

## [0.2.1] - 2015-01-14

### Added

- Unofficial support for 1.9.3

## [0.2.0] - 2015-01-12

### Changed

- Bump required ruby version to 2.0.0

## [0.1.17] - 2015-01-10

### Added

- Support generation under MRI 2.2

### Fixed

- jruby complex / rational generation edge case

## [0.1.16] - 2014-11-07

### Added

- Emitter for complex and rational literals

### Fixed

- Edge cases for MLHS
- Differences from 2.2.pre7 series of parser

## [0.1.15] - 2014-09-24

### Fixed

- Syntax edge case for MRI 2.1.3 parser

## [0.1.14] - 2014-06-15

### Fixed

- Emitter to correctly unparse `foo[] = 1`

## [0.1.13] - 2014-06-08

### Added

- Support for Rubinius

## [0.1.12] - 2014-04-13

### Added

- Support for 2.1 kwsplat

## [0.1.11] - 2014-04-11

### Fixed

- Performance on local variable scope inspection

## [0.1.10] - 2014-04-06

### Added

- Corpus testing on `rake ci` against rubyspec

### Fixed

- Emit of inline rescues in combination with control flow keywords

## [0.1.9] - 2014-01-14

### Fixed

- Emit of `proc { |(a)| }`

## [0.1.8] - 2014-01-11

### Fixed

- All bugs found while round tripping rubyspec

## [0.1.7] - 2014-01-03

### Added

- Support for root nodes of type resbody ([#24](https://github.com/mbj/unparser/issues/24))

## [0.1.6] - 2013-12-31

### Changed

- Emit 1.9 style hashes where possible ([#23](https://github.com/mbj/unparser/pull/23))

### Fixed

- Invalid quoting of hash keys ([#22](https://github.com/mbj/unparser/issues/22))
- Crash on take before introduced by code refactorings ([#20](https://github.com/mbj/unparser/issues/20))
- Crash on comment reproduction ([#17](https://github.com/mbj/unparser/issues/17))

## [0.1.5] - 2013-11-01

### Fixed

- Crash with comment reproduction

## [0.1.4] - 2013-11-01

### Changed

- Code cleanups
- Remove warnings

## [0.0.3] - 2013-06-17

### Changed

- Adjust to changes in parser 2.0.0.beta5 => beta6

## [0.0.2] - 2013-06-17

Initial (broken) release.

## [0.0.1] - 2013-06-15

Initial release.

[Unreleased]: https://github.com/mbj/unparser/compare/v0.10.0...HEAD
[0.10.0]: https://github.com/mbj/unparser/compare/v0.9.0...v0.10.0
[0.9.0]: https://github.com/mbj/unparser/compare/v0.8.2...v0.9.0
[0.8.2]: https://github.com/mbj/unparser/compare/v0.8.1...v0.8.2
[0.8.1]: https://github.com/mbj/unparser/compare/v0.8.0...v0.8.1
[0.8.0]: https://github.com/mbj/unparser/compare/v0.7.0...v0.8.0
[0.7.0]: https://github.com/mbj/unparser/compare/v0.6.15...v0.7.0
[0.6.15]: https://github.com/mbj/unparser/compare/v0.6.14...v0.6.15
[0.6.14]: https://github.com/mbj/unparser/compare/v0.6.13...v0.6.14
[0.6.13]: https://github.com/mbj/unparser/compare/v0.6.12...v0.6.13
[0.6.12]: https://github.com/mbj/unparser/compare/v0.6.11...v0.6.12
[0.6.11]: https://github.com/mbj/unparser/compare/v0.6.10...v0.6.11
[0.6.10]: https://github.com/mbj/unparser/compare/v0.6.9...v0.6.10
[0.6.9]: https://github.com/mbj/unparser/compare/v0.6.8...v0.6.9
[0.6.8]: https://github.com/mbj/unparser/compare/v0.6.7...v0.6.8
[0.6.7]: https://github.com/mbj/unparser/compare/v0.6.6...v0.6.7
[0.6.6]: https://github.com/mbj/unparser/compare/v0.6.5...v0.6.6
[0.6.5]: https://github.com/mbj/unparser/compare/v0.6.4...v0.6.5
[0.6.4]: https://github.com/mbj/unparser/compare/v0.6.3...v0.6.4
[0.6.3]: https://github.com/mbj/unparser/compare/v0.6.2...v0.6.3
[0.6.2]: https://github.com/mbj/unparser/compare/v0.6.1...v0.6.2
[0.6.1]: https://github.com/mbj/unparser/compare/v0.6.0...v0.6.1
[0.6.0]: https://github.com/mbj/unparser/compare/v0.5.7...v0.6.0
[0.5.7]: https://github.com/mbj/unparser/compare/v0.5.6...v0.5.7
[0.5.6]: https://github.com/mbj/unparser/compare/v0.5.5...v0.5.6
[0.5.5]: https://github.com/mbj/unparser/compare/v0.5.4...v0.5.5
[0.5.4]: https://github.com/mbj/unparser/compare/v0.5.3...v0.5.4
[0.5.3]: https://github.com/mbj/unparser/compare/v0.5.2...v0.5.3
[0.5.2]: https://github.com/mbj/unparser/compare/v0.5.1...v0.5.2
[0.5.1]: https://github.com/mbj/unparser/compare/v0.5.0...v0.5.1
[0.5.0]: https://github.com/mbj/unparser/compare/v0.4.9...v0.5.0
[0.4.9]: https://github.com/mbj/unparser/compare/v0.4.8...v0.4.9
[0.4.8]: https://github.com/mbj/unparser/compare/v0.4.7...v0.4.8
[0.4.7]: https://github.com/mbj/unparser/compare/v0.4.6...v0.4.7
[0.4.6]: https://github.com/mbj/unparser/compare/v0.4.5...v0.4.6
[0.4.5]: https://github.com/mbj/unparser/compare/v0.4.4...v0.4.5
[0.4.4]: https://github.com/mbj/unparser/compare/v0.4.3...v0.4.4
[0.4.3]: https://github.com/mbj/unparser/compare/v0.4.2...v0.4.3
[0.4.2]: https://github.com/mbj/unparser/compare/v0.4.1...v0.4.2
[0.4.1]: https://github.com/mbj/unparser/compare/v0.4.0...v0.4.1
[0.4.0]: https://github.com/mbj/unparser/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/mbj/unparser/compare/v0.2.8...v0.3.0
[0.2.8]: https://github.com/mbj/unparser/compare/v0.2.7...v0.2.8
[0.2.7]: https://github.com/mbj/unparser/compare/v0.2.6...v0.2.7
[0.2.6]: https://github.com/mbj/unparser/compare/v0.2.5...v0.2.6
[0.2.5]: https://github.com/mbj/unparser/compare/v0.2.4...v0.2.5
[0.2.4]: https://github.com/mbj/unparser/compare/v0.2.3...v0.2.4
[0.2.3]: https://github.com/mbj/unparser/compare/v0.2.2...v0.2.3
[0.2.2]: https://github.com/mbj/unparser/compare/v0.2.1...v0.2.2
[0.2.1]: https://github.com/mbj/unparser/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/mbj/unparser/compare/v0.1.17...v0.2.0
[0.1.17]: https://github.com/mbj/unparser/compare/v0.1.16...v0.1.17
[0.1.16]: https://github.com/mbj/unparser/compare/v0.1.15...v0.1.16
[0.1.15]: https://github.com/mbj/unparser/compare/v0.1.14...v0.1.15
[0.1.14]: https://github.com/mbj/unparser/compare/v0.1.13...v0.1.14
[0.1.13]: https://github.com/mbj/unparser/compare/v0.1.12...v0.1.13
[0.1.12]: https://github.com/mbj/unparser/compare/v0.1.11...v0.1.12
[0.1.11]: https://github.com/mbj/unparser/compare/v0.1.10...v0.1.11
[0.1.10]: https://github.com/mbj/unparser/compare/v0.1.9...v0.1.10
[0.1.9]: https://github.com/mbj/unparser/compare/v0.1.8...v0.1.9
[0.1.8]: https://github.com/mbj/unparser/compare/v0.1.7...v0.1.8
[0.1.7]: https://github.com/mbj/unparser/compare/v0.1.6...v0.1.7
[0.1.6]: https://github.com/mbj/unparser/compare/v0.1.5...v0.1.6
[0.1.5]: https://github.com/mbj/unparser/compare/v0.1.4...v0.1.5
[0.1.4]: https://github.com/mbj/unparser/compare/v0.0.3...v0.1.4
[0.0.3]: https://github.com/mbj/unparser/compare/v0.0.2...v0.0.3
[0.0.2]: https://github.com/mbj/unparser/compare/v0.0.1...v0.0.2
[0.0.1]: https://github.com/mbj/unparser/releases/tag/v0.0.1
