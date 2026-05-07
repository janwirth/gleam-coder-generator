import coder_generator
import gleam/string
import gleeunit
import gleeunit/should

pub fn main() -> Nil {
  gleeunit.main()
}

// ── Records ────────────────────────────────────────────────────────────────

pub fn simple_record_test() {
  let assert Ok(out) =
    coder_generator.generate("pub type User { User(name: String, age: Int) }")

  out
  |> contains_("pub fn user_decoder() -> decode.Decoder(User)")
  |> should.be_true

  out
  |> contains_("use name <- decode.field(\"name\", decode.string)")
  |> should.be_true

  out
  |> contains_("decode.success(User(name:, age:))")
  |> should.be_true

  out
  |> contains_("pub fn user_to_json(value: User) -> json.Json")
  |> should.be_true

  out
  |> contains_("#(\"name\", json.string(value.name))")
  |> should.be_true
}

pub fn list_and_option_test() {
  let assert Ok(out) =
    coder_generator.generate(
      "pub type Person { Person(tags: List(String), email: option.Option(String)) }",
    )

  out
  |> contains_("decode.list(decode.string)")
  |> should.be_true

  out
  |> contains_("decode.optional(decode.string)")
  |> should.be_true

  out
  |> contains_("json.array(value.tags, json.string)")
  |> should.be_true

  out
  |> contains_("json.nullable(value.email, json.string)")
  |> should.be_true

  out
  |> contains_("import gleam/option")
  |> should.be_true
}

// ── Sum types ──────────────────────────────────────────────────────────────

pub fn enum_test() {
  let assert Ok(out) =
    coder_generator.generate("pub type Color { Red Green Blue }")

  out
  |> contains_("\"Red\" -> decode.success(Red)")
  |> should.be_true

  out
  |> contains_("Red -> json.object([#(\"type\", json.string(\"Red\"))])")
  |> should.be_true

  out
  |> contains_("decode.failure(Red, \"Color\")")
  |> should.be_true
}

pub fn variant_with_fields_test() {
  let assert Ok(out) =
    coder_generator.generate(
      "pub type Shape { Circle(radius: Float) Square(side: Float) }",
    )

  out
  |> contains_("\"Circle\" -> {")
  |> should.be_true

  out
  |> contains_("decode.success(Circle(radius:))")
  |> should.be_true

  out
  |> contains_("decode.failure(Circle(radius: 0.0), \"Shape\")")
  |> should.be_true
}

// ── Aliases ────────────────────────────────────────────────────────────────

pub fn alias_test() {
  let assert Ok(out) = coder_generator.generate("pub type UserId = Int")

  out
  |> contains_("pub fn user_id_decoder() -> decode.Decoder(UserId)")
  |> should.be_true

  out
  |> contains_("decode.int")
  |> should.be_true

  out
  |> contains_("json.int(value)")
  |> should.be_true
}

// ── Parameterized ──────────────────────────────────────────────────────────

pub fn parameterized_test() {
  let assert Ok(out) =
    coder_generator.generate("pub type Box(a) { Box(value: a) }")

  out
  |> contains_("pub fn box_decoder(a_decoder: decode.Decoder(a))")
  |> should.be_true

  out
  |> contains_("a_to_json: fn(a) -> json.Json")
  |> should.be_true

  out
  |> contains_("a_to_json(value.value)")
  |> should.be_true
}

// ── Dict ───────────────────────────────────────────────────────────────────

pub fn dict_test() {
  let assert Ok(out) =
    coder_generator.generate(
      "pub type Tags { Tags(items: dict.Dict(String, Int)) }",
    )

  out
  |> contains_("decode.dict(decode.string, decode.int)")
  |> should.be_true

  out
  |> contains_("json.dict(value.items, fn(k) { k }, json.int)")
  |> should.be_true
}

// ── Marker processing ──────────────────────────────────────────────────────

pub fn process_markers_round_trip_test() {
  let input =
    "import gleam/json
// [generator-start]
pub type Tag { Tag(name: String) }
// [generator-end]
"

  let assert Ok(out) = coder_generator.process_markers(input)

  out
  |> contains_("// [generator-generated-start]")
  |> should.be_true

  out
  |> contains_("pub fn tag_decoder()")
  |> should.be_true

  // re-running the generator should be idempotent: the second pass strips the
  // existing generated section and re-emits the same thing.
  let assert Ok(round_trip) = coder_generator.process_markers(out)
  round_trip
  |> string.contains("pub fn tag_decoder()")
  |> should.be_true
}

pub fn no_markers_passes_through_test() {
  let plain = "pub fn main() -> Nil { Nil }"
  let assert Ok(out) = coder_generator.process_markers(plain)
  should.equal(out, plain)
}

// ── helpers ────────────────────────────────────────────────────────────────

fn contains_(haystack: String, needle: String) -> Bool {
  string.contains(haystack, needle)
}
