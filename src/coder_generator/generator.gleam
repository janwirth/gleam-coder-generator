//// Top-level orchestration: parse source, emit decoders + encoders, prepend
//// the imports we need, return one big String of generated Gleam code.

import coder_generator/decoder
import coder_generator/encoder
import coder_generator/parser.{type ParseError}
import coder_generator/types.{
  type GenType, type ParsedType, GTBool, GTDict, GTFloat, GTInt, GTList, GTNil,
  GTOption, GTParameter, GTRef, GTResult, GTString, GTTuple,
}
import gleam/list
import gleam/result
import gleam/set.{type Set}
import gleam/string

pub type GenerateError =
  ParseError

/// Parse a snippet and return a single String containing the generated
/// imports, decoders, and encoders.
pub fn generate(source: String) -> Result(String, GenerateError) {
  use parsed <- result.map(parser.parse_lenient(source))
  let used = collect_used(parsed)
  let imports = render_imports(used)
  let bodies = parsed |> list.map(generate_one) |> string.join("\n")
  let result_helper = case set.contains(used, NeedsResultHelper) {
    True -> "\n" <> result_decoder_helper()
    False -> ""
  }
  imports <> "\n\n" <> bodies <> result_helper
}

fn generate_one(p: ParsedType) -> String {
  case p {
    types.PCustom(c) -> decoder.for_custom(c) <> "\n" <> encoder.for_custom(c)
    types.PAlias(a) -> decoder.for_alias(a) <> "\n" <> encoder.for_alias(a)
  }
}

// ── Imports ────────────────────────────────────────────────────────────────

pub type Used {
  NeedsJson
  NeedsDecode
  NeedsOption
  NeedsDict
  NeedsResultHelper
}

fn collect_used(types: List(ParsedType)) -> Set(Used) {
  let base = set.from_list([NeedsJson, NeedsDecode])
  list.fold(types, base, fn(acc, p) {
    case p {
      types.PCustom(c) ->
        list.fold(c.variants, acc, fn(acc, v) {
          list.fold(v.fields, acc, fn(acc, f) {
            collect_from_type(field_type(f), acc)
          })
        })
      types.PAlias(a) -> collect_from_type(a.aliased, acc)
    }
  })
}

fn field_type(f: types.VariantField) -> GenType {
  case f {
    types.LabelledField(type_:, ..) -> type_
    types.PositionalField(type_:) -> type_
  }
}

fn collect_from_type(t: GenType, acc: Set(Used)) -> Set(Used) {
  case t {
    GTOption(inner) ->
      set.insert(acc, NeedsOption) |> collect_from_type(inner, _)
    GTDict(_, v) -> set.insert(acc, NeedsDict) |> collect_from_type(v, _)
    GTList(inner) -> collect_from_type(inner, acc)
    GTResult(o, e) ->
      acc
      |> set.insert(NeedsResultHelper)
      |> collect_from_type(o, _)
      |> collect_from_type(e, _)
    GTTuple(elems) ->
      list.fold(elems, acc, fn(a, t) { collect_from_type(t, a) })
    GTRef(parameters:, ..) ->
      list.fold(parameters, acc, fn(a, t) { collect_from_type(t, a) })
    GTInt | GTFloat | GTString | GTBool | GTNil | GTParameter(_) -> acc
  }
}

fn render_imports(used: Set(Used)) -> String {
  [
    #(NeedsJson, "import gleam/json"),
    #(NeedsDecode, "import gleam/dynamic/decode"),
    #(NeedsOption, "import gleam/option"),
    #(NeedsDict, "import gleam/dict"),
  ]
  |> list.filter_map(fn(pair) {
    let #(flag, line) = pair
    case set.contains(used, flag) {
      True -> Ok(line)
      False -> Error(Nil)
    }
  })
  |> string.join("\n")
}

// ── Helpers ────────────────────────────────────────────────────────────────

/// Inline decoder for `Result(a, b)`. Emitted only when needed.
fn result_decoder_helper() -> String {
  "
fn result_decoder_todo() -> decode.Decoder(a) {
  decode.failure(panic as \"Result decoder not generated; supply your own\", \"Result\")
}
"
}
