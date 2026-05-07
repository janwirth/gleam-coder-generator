# gleam-coder-generator

Generates `gleam/json` encoders and `gleam/dynamic/decode` decoders for your
Gleam types. A Gleam port of [janwirth/elm-coder-generator][elm].

[![Package Version](https://img.shields.io/hexpm/v/coder_generator)](https://hex.pm/packages/coder_generator)
[![Hex Docs](https://img.shields.io/badge/hex-docs-ffaff3)](https://hexdocs.pm/coder_generator/)

## What it does

You write the type:

```gleam
// [generator-start]
pub type User {
  User(name: String, age: Int, email: option.Option(String))
}

pub type Color {
  Red
  Green
  Blue
}
// [generator-end]
```

You run the generator:

```sh
gleam run -m coder_generator/cli -- src/my_module.gleam
```

You get:

```gleam
// [generator-start]
pub type User {
  User(name: String, age: Int, email: option.Option(String))
}

pub type Color {
  Red
  Green
  Blue
}

// [generator-generated-start] -- DO NOT MODIFY or remove this line
import gleam/json
import gleam/dynamic/decode
import gleam/option

pub fn user_decoder() -> decode.Decoder(User) {
  use name <- decode.field("name", decode.string)
  use age <- decode.field("age", decode.int)
  use email <- decode.field("email", decode.optional(decode.string))
  decode.success(User(name:, age:, email:))
}

pub fn user_to_json(value: User) -> json.Json {
  json.object([
    #("name", json.string(value.name)),
    #("age", json.int(value.age)),
    #("email", json.nullable(value.email, json.string)),
  ])
}

pub fn color_decoder() -> decode.Decoder(Color) {
  use variant <- decode.field("type", decode.string)
  case variant {
    "Red" -> decode.success(Red)
    "Green" -> decode.success(Green)
    "Blue" -> decode.success(Blue)
    _ -> decode.failure(Red, "Color")
  }
}

pub fn color_to_json(value: Color) -> json.Json {
  case value {
    Red -> json.object([#("type", json.string("Red"))])
    Green -> json.object([#("type", json.string("Green"))])
    Blue -> json.object([#("type", json.string("Blue"))])
  }
}
// [generator-generated-end]
// [generator-end]
```

Re-run any time. The previously generated section is detected and replaced; the
type definitions you wrote stay intact.

## Install

The CLI is a regular Gleam project. Clone the repo and use it as a runner:

```sh
git clone https://github.com/janwirth/gleam-coder-generator.git
cd gleam-coder-generator
gleam build
```

You can then invoke the CLI from this checkout against any file:

```sh
gleam run -m coder_generator/cli -- /path/to/your/file.gleam
```

Or pipe through it:

```sh
cat my_types.gleam | gleam run -m coder_generator/cli > out.gleam
```

To use it as a library in another Gleam project, add it as a path dependency in
`gleam.toml`:

```toml
[dependencies]
coder_generator = { path = "../gleam-coder-generator" }
```

(Once published on Hex you'll be able to do `gleam add coder_generator`.)

## CLI

```sh
# Process one or more files in place
gleam run -m coder_generator/cli -- file1.gleam file2.gleam

# Pipe stdin → stdout
cat file.gleam | gleam run -m coder_generator/cli
```

Only the regions between `// [generator-start]` and `// [generator-end]` are
touched. Any existing `// [generator-generated-start] … // [generator-generated-end]`
section inside a marker block is replaced; everything outside the markers is
untouched.

## Library API

```gleam
import coder_generator

pub fn main() {
  let assert Ok(generated) =
    coder_generator.generate(
      "pub type User { User(name: String, age: Int) }",
    )
  // `generated` is a String of imports + decoder + encoder
}
```

Two entry points:

| Function | Purpose |
| --- | --- |
| `coder_generator.generate(source)` | Parse the type definitions in `source` and return the generated coders as a String. |
| `coder_generator.process_markers(source)` | Scan `source` for `// [generator-start]` blocks and rewrite them with freshly generated coders. Anything outside the markers is preserved verbatim. |

## What types are supported?

| Gleam type | JSON shape |
| --- | --- |
| `Int` / `Float` | `1`, `1.5` |
| `String` | `"hello"` |
| `Bool` | `true` / `false` |
| `List(t)` | `[…]` |
| `option.Option(t)` | `t` or `null` |
| `dict.Dict(String, v)` | `{ "key": v }` |
| `#(a, b, …)` | `{ "0": a, "1": b, … }` |
| Single-variant custom type | record-shaped object using field labels |
| Multi-variant custom type | object with a `"type"` discriminator |
| `pub type T(a, b)` | encoder/decoder takes per-parameter encoders/decoders |
| `pub type X = Y` | direct delegation to `Y`'s coders |

For custom types referenced by name (e.g. `Address`), the generator emits a
call to `address_decoder()` / `address_to_json(...)` — define those types in
the same marker block, or supply your own implementation.

## How it works

* **Parsing** uses [`glance`](https://hex.pm/packages/glance), the
  Gleam-in-Gleam parser. We extract `custom_types` and `type_aliases`.
* **Lowering** turns the `glance` AST into a small internal type
  (`coder_generator/types.GenType`) that distinguishes the cases we
  know how to JSON-ify (`Int`, `Option`, `Dict`, …) from the rest
  (`GTRef`).
* **Codegen** emits straight Gleam source via string templates. The output is
  intentionally close to what you'd hand-write so it remains diff-friendly
  and easy to tweak after generation.

## Differences from elm-coder-generator

| Elm version | Gleam version |
| --- | --- |
| `-- [generator-start]` markers (Elm comments) | `// [generator-start]` (Gleam comments) |
| Emits Elm `Json.Decode` / `Json.Encode` code | Emits `gleam/json` + `gleam/dynamic/decode` code |
| Naming: `decodeFoo`, `encodeFoo` | Naming: `foo_decoder`, `foo_to_json` (snake_case, idiomatic Gleam) |
| Sum-type discriminator: `"Constructor"` | Sum-type discriminator: `"type"` |
| Anonymous record types lifted into helpers | Tuples handled inline; nested anonymous records require a named alias |
| Extensible records | Not applicable to Gleam |

## Roadmap

- [ ] Publish on Hex
- [ ] Better `Result(a, b)` decoder (currently emits a placeholder helper)
- [ ] Smart import management (dedupe with existing imports in the file)
- [ ] Configurable JSON shape (camelCase, kebab-case, untagged unions)
- [ ] Integration with `gleam format` so output is formatted automatically

## Development

```sh
gleam build       # Compile
gleam test        # Run the tests
gleam run -m coder_generator/cli -- examples/foo.gleam
```

## Acknowledgements

Special thanks to Dániel Kodaj ([@dkodaj](https://github.com/dkodaj)) for
building the original [elm-coder-generator][elm], and to the Gleam community
for `glance`, `gleam_json`, and `gleam_stdlib`.

## License

MIT — see [`LICENSE`](./LICENSE).

[elm]: https://github.com/janwirth/elm-coder-generator
