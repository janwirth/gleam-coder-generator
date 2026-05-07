//// Generate `*_decoder` functions for parsed type definitions.

import coder_generator/naming
import coder_generator/types.{
  type CustomType, type GenType, type TypeAlias, type Variant, type VariantField,
  GTBool, GTDict, GTFloat, GTInt, GTList, GTNil, GTOption, GTParameter, GTRef,
  GTResult, GTString, GTTuple,
}
import gleam/int
import gleam/list
import gleam/option
import gleam/string

pub fn for_custom(c: CustomType) -> String {
  let extra_params =
    c.parameters
    |> list.map(fn(p) {
      naming.param_decoder_name(p) <> ": decode.Decoder(" <> p <> ")"
    })
  let signature =
    "pub fn "
    <> naming.decoder_name(c.name)
    <> "("
    <> string.join(extra_params, ", ")
    <> ") -> decode.Decoder("
    <> c.name
    <> render_type_params(c.parameters)
    <> ") {"

  let body = case c.variants {
    [single] -> decode_single_variant(single)
    many -> decode_many_variants(c.name, many)
  }

  signature <> "\n" <> body <> "\n}\n"
}

pub fn for_alias(a: TypeAlias) -> String {
  let extra_params =
    a.parameters
    |> list.map(fn(p) {
      naming.param_decoder_name(p) <> ": decode.Decoder(" <> p <> ")"
    })

  let signature =
    "pub fn "
    <> naming.decoder_name(a.name)
    <> "("
    <> string.join(extra_params, ", ")
    <> ") -> decode.Decoder("
    <> a.name
    <> render_type_params(a.parameters)
    <> ") {"

  let body = "  " <> decoder_function(a.aliased)
  signature <> "\n" <> body <> "\n}\n"
}

fn render_type_params(params: List(String)) -> String {
  case params {
    [] -> ""
    _ -> "(" <> string.join(params, ", ") <> ")"
  }
}

fn decode_single_variant(v: Variant) -> String {
  case v.fields {
    [] -> "  decode.success(" <> v.name <> ")"
    fields -> {
      let pipeline = field_pipeline(fields, "  ")
      let constructor = "  decode.success(" <> construct(v.name, fields) <> ")"
      pipeline <> constructor
    }
  }
}

fn decode_many_variants(type_name: String, variants: List(Variant)) -> String {
  let placeholder = case variants {
    [first, ..] -> placeholder_value_variant(first)
    [] -> "panic"
  }
  let arms =
    variants
    |> list.map(decode_variant_arm)
    |> string.join("\n")
  let fallback =
    "    _ -> decode.failure(" <> placeholder <> ", \"" <> type_name <> "\")"
  "  use variant <- decode.field(\"type\", decode.string)\n"
  <> "  case variant {\n"
  <> arms
  <> "\n"
  <> fallback
  <> "\n  }"
}

fn decode_variant_arm(v: Variant) -> String {
  case v.fields {
    [] -> "    \"" <> v.name <> "\" -> decode.success(" <> v.name <> ")"
    fields -> {
      let pipeline = field_pipeline(fields, "      ")
      let cons = construct(v.name, fields)
      "    \""
      <> v.name
      <> "\" -> {\n"
      <> pipeline
      <> "      decode.success("
      <> cons
      <> ")\n"
      <> "    }"
    }
  }
}

fn field_pipeline(fields: List(VariantField), indent: String) -> String {
  fields
  |> list.index_map(fn(f, i) {
    let name = field_var_name(f, i)
    let key = field_key(f, i)
    let dec = decoder_function(field_type(f))
    indent
    <> "use "
    <> name
    <> " <- decode.field(\""
    <> key
    <> "\", "
    <> dec
    <> ")\n"
  })
  |> string.join("")
}

fn field_var_name(f: VariantField, i: Int) -> String {
  case f {
    types.LabelledField(label:, ..) -> label
    types.PositionalField(..) -> "v" <> int.to_string(i)
  }
}

fn field_key(f: VariantField, i: Int) -> String {
  case f {
    types.LabelledField(label:, ..) -> label
    types.PositionalField(..) -> "_" <> int.to_string(i)
  }
}

fn field_type(f: VariantField) -> GenType {
  case f {
    types.LabelledField(type_:, ..) -> type_
    types.PositionalField(type_:) -> type_
  }
}

fn construct(name: String, fields: List(VariantField)) -> String {
  let parts =
    fields
    |> list.index_map(fn(f, i) {
      case f {
        types.LabelledField(label:, ..) -> label <> ":"
        types.PositionalField(..) -> "v" <> int.to_string(i)
      }
    })
    |> string.join(", ")
  name <> "(" <> parts <> ")"
}

/// Decoder *expression* for the given type — what you pass to
/// `decode.field("...", _)` etc.
pub fn decoder_function(t: GenType) -> String {
  case t {
    GTInt -> "decode.int"
    GTFloat -> "decode.float"
    GTString -> "decode.string"
    GTBool -> "decode.bool"
    GTNil -> "decode.success(Nil)"
    GTList(inner) -> "decode.list(" <> decoder_function(inner) <> ")"
    GTOption(inner) -> "decode.optional(" <> decoder_function(inner) <> ")"
    GTResult(_ok, _err) ->
      // Result decoders need their own helper. Inline a small one.
      "result_decoder_todo"
    GTDict(_k, v) -> "decode.dict(decode.string, " <> decoder_function(v) <> ")"
    GTTuple(elems) -> tuple_decoder(elems)
    GTRef(module:, name:, parameters:) -> {
      let prefix = case module {
        option.Some(m) -> m <> "."
        option.None -> ""
      }
      let extras =
        parameters
        |> list.map(decoder_function)
        |> string.join(", ")
      prefix <> naming.decoder_name(name) <> "(" <> extras <> ")"
    }
    GTParameter(p) -> naming.param_decoder_name(p)
  }
}

fn tuple_decoder(elems: List(GenType)) -> String {
  let bindings =
    elems
    |> list.index_map(fn(t, i) {
      let var = "t" <> int.to_string(i)
      "      use "
      <> var
      <> " <- decode.field("
      <> int.to_string(i)
      <> ", "
      <> decoder_function(t)
      <> ")\n"
    })
    |> string.join("")
  let ctor =
    "      decode.success(#("
    <> {
      elems
      |> list.index_map(fn(_, i) { "t" <> int.to_string(i) })
      |> string.join(", ")
    }
    <> "))"
  "{\n" <> bindings <> ctor <> "\n    }"
}

/// Best-effort placeholder used in `decode.failure(placeholder, name)`.
fn placeholder_value(t: GenType) -> String {
  case t {
    GTInt -> "0"
    GTFloat -> "0.0"
    GTString -> "\"\""
    GTBool -> "False"
    GTNil -> "Nil"
    GTList(_) -> "[]"
    GTOption(_) -> "option.None"
    GTResult(_, e) -> "Error(" <> placeholder_value(e) <> ")"
    GTDict(_, _) -> "dict.new()"
    GTTuple(elems) -> {
      let inner = elems |> list.map(placeholder_value) |> string.join(", ")
      "#(" <> inner <> ")"
    }
    GTRef(..) -> "panic as \"placeholder\""
    GTParameter(_) -> "panic as \"placeholder\""
  }
}

fn placeholder_value_variant(v: Variant) -> String {
  case v.fields {
    [] -> v.name
    fields -> {
      let parts =
        fields
        |> list.map(fn(f) {
          case f {
            types.LabelledField(label:, type_:) ->
              label <> ": " <> placeholder_value(type_)
            types.PositionalField(type_:) -> placeholder_value(type_)
          }
        })
        |> string.join(", ")
      v.name <> "(" <> parts <> ")"
    }
  }
}
