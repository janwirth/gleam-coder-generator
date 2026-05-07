//// Generate `*_to_json` encoder functions for a parsed type definition.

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
  let value = "value"

  let extra_params =
    c.parameters
    |> list.map(fn(p) {
      ", " <> naming.param_encoder_name(p) <> ": fn(" <> p <> ") -> json.Json"
    })
    |> string.join("")

  let signature =
    "pub fn "
    <> naming.encoder_name(c.name)
    <> "("
    <> value
    <> ": "
    <> c.name
    <> render_type_params(c.parameters)
    <> extra_params
    <> ") -> json.Json {"

  let body = case c.variants {
    [single] -> encode_single_variant(single, value)
    many -> encode_many_variants(many, value)
  }

  signature <> "\n" <> body <> "\n}\n"
}

pub fn for_alias(a: TypeAlias) -> String {
  let value = "value"

  let extra_params =
    a.parameters
    |> list.map(fn(p) {
      ", " <> naming.param_encoder_name(p) <> ": fn(" <> p <> ") -> json.Json"
    })
    |> string.join("")

  let signature =
    "pub fn "
    <> naming.encoder_name(a.name)
    <> "("
    <> value
    <> ": "
    <> a.name
    <> render_type_params(a.parameters)
    <> extra_params
    <> ") -> json.Json {"

  let body = "  " <> apply_encoder(a.aliased, value)
  signature <> "\n" <> body <> "\n}\n"
}

fn render_type_params(params: List(String)) -> String {
  case params {
    [] -> ""
    _ -> "(" <> string.join(params, ", ") <> ")"
  }
}

fn encode_single_variant(v: Variant, value: String) -> String {
  case v.fields {
    [] -> "  json.string(\"" <> v.name <> "\")"
    fields -> {
      let pairs = field_pairs(fields, value, False)
      "  json.object([\n" <> indent(pairs, 4) <> ",\n  ])"
    }
  }
}

fn encode_many_variants(variants: List(Variant), value: String) -> String {
  let arms =
    variants
    |> list.map(encode_variant_arm)
    |> string.join("\n")
  "  case " <> value <> " {\n" <> arms <> "\n  }"
}

fn encode_variant_arm(v: Variant) -> String {
  case v.fields {
    [] ->
      "    "
      <> v.name
      <> " -> json.object([#(\"type\", json.string(\""
      <> v.name
      <> "\"))])"
    fields -> {
      let pattern = variant_pattern(v.name, fields)
      let tag = "      #(\"type\", json.string(\"" <> v.name <> "\")),\n"
      let pairs = variant_field_pairs(fields)
      "    "
      <> pattern
      <> " ->\n      json.object([\n"
      <> tag
      <> pairs
      <> "      ])"
    }
  }
}

fn variant_pattern(name: String, fields: List(VariantField)) -> String {
  let parts =
    fields
    |> list.index_map(fn(f, i) { variant_pattern_field(f, i) })
    |> string.join(", ")
  name <> "(" <> parts <> ")"
}

fn variant_pattern_field(f: VariantField, i: Int) -> String {
  case f {
    types.LabelledField(label:, ..) -> label <> ": v" <> int.to_string(i)
    types.PositionalField(..) -> "v" <> int.to_string(i)
  }
}

fn variant_field_pairs(fields: List(VariantField)) -> String {
  fields
  |> list.index_map(fn(f, i) {
    let key = case f {
      types.LabelledField(label:, ..) -> label
      types.PositionalField(..) -> "_" <> int.to_string(i)
    }
    let var_name = "v" <> int.to_string(i)
    let inner_type = field_type(f)
    "      #(\""
    <> key
    <> "\", "
    <> apply_encoder(inner_type, var_name)
    <> "),\n"
  })
  |> string.join("")
}

fn field_type(f: VariantField) -> GenType {
  case f {
    types.LabelledField(type_:, ..) -> type_
    types.PositionalField(type_:) -> type_
  }
}

fn field_pairs(
  fields: List(VariantField),
  value: String,
  _positional: Bool,
) -> String {
  fields
  |> list.index_map(fn(f, i) {
    case f {
      types.LabelledField(label:, type_:) -> {
        let access = value <> "." <> label
        "#(\"" <> label <> "\", " <> apply_encoder(type_, access) <> ")"
      }
      types.PositionalField(type_:) -> {
        let key = "_" <> int.to_string(i)
        // For positional fields in a single-variant record, fall back to
        // numeric tag — Gleam won't actually generate dotless accessors,
        // so this case is uncommon, but we still emit something usable.
        "#(\""
        <> key
        <> "\", "
        <> apply_encoder(type_, value <> "." <> key)
        <> ")"
      }
    }
  })
  |> string.join(",\n")
}

/// Build an encoder *expression* that turns a value of `t` into `json.Json`.
pub fn apply_encoder(t: GenType, value: String) -> String {
  case t {
    GTInt -> "json.int(" <> value <> ")"
    GTFloat -> "json.float(" <> value <> ")"
    GTString -> "json.string(" <> value <> ")"
    GTBool -> "json.bool(" <> value <> ")"
    GTNil -> "json.null()"
    GTList(inner) ->
      "json.array(" <> value <> ", " <> encoder_function(inner) <> ")"
    GTOption(inner) ->
      "json.nullable(" <> value <> ", " <> encoder_function(inner) <> ")"
    GTResult(ok, err) -> {
      let ok_enc = encoder_function(ok)
      let err_enc = encoder_function(err)
      "case "
      <> value
      <> " {\n"
      <> "        Ok(v) -> json.object([#(\"type\", json.string(\"Ok\")), #(\"value\", "
      <> ok_enc
      <> "(v))])\n"
      <> "        Error(v) -> json.object([#(\"type\", json.string(\"Error\")), #(\"value\", "
      <> err_enc
      <> "(v))])\n"
      <> "      }"
    }
    GTDict(_k, v) ->
      "json.dict(" <> value <> ", fn(k) { k }, " <> encoder_function(v) <> ")"
    GTTuple(elems) -> tuple_encoder(elems, value)
    GTRef(module:, name:, parameters:) -> {
      let prefix = case module {
        option.Some(m) -> m <> "."
        option.None -> ""
      }
      let extras =
        parameters
        |> list.map(fn(p) { ", " <> encoder_function(p) })
        |> string.join("")
      prefix <> naming.encoder_name(name) <> "(" <> value <> extras <> ")"
    }
    GTParameter(p) -> naming.param_encoder_name(p) <> "(" <> value <> ")"
  }
}

/// Build an encoder *function reference* — used when a higher-order function
/// (like `json.array`) needs a `fn(t) -> json.Json` value.
pub fn encoder_function(t: GenType) -> String {
  case t {
    GTInt -> "json.int"
    GTFloat -> "json.float"
    GTString -> "json.string"
    GTBool -> "json.bool"
    GTNil -> "fn(_) { json.null() }"
    GTRef(module:, name:, parameters: []) -> {
      let prefix = case module {
        option.Some(m) -> m <> "."
        option.None -> ""
      }
      prefix <> naming.encoder_name(name)
    }
    GTParameter(p) -> naming.param_encoder_name(p)
    _ -> "fn(v) { " <> apply_encoder(t, "v") <> " }"
  }
}

fn tuple_encoder(elems: List(GenType), value: String) -> String {
  let bindings =
    elems
    |> list.index_map(fn(_, i) { "t" <> int.to_string(i) })
  let pattern = "#(" <> string.join(bindings, ", ") <> ")"
  let pairs =
    elems
    |> list.index_map(fn(t, i) {
      "#(\""
      <> int.to_string(i)
      <> "\", "
      <> apply_encoder(t, "t" <> int.to_string(i))
      <> ")"
    })
    |> string.join(", ")
  "{\n      let "
  <> pattern
  <> " = "
  <> value
  <> "\n      json.object(["
  <> pairs
  <> "])\n    }"
}

fn indent(s: String, n: Int) -> String {
  let pad = string.repeat(" ", n)
  s
  |> string.split("\n")
  |> list.map(fn(line) {
    case line {
      "" -> ""
      _ -> pad <> line
    }
  })
  |> string.join("\n")
}
