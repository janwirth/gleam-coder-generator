//// Parse Gleam source via `glance` and lower into our `types.GenType` AST.
////
//// Anything we don't recognize becomes `GTRef`, which compiles down to
//// `<name>_to_json` / `<name>_decoder` references. That keeps the generator
//// usable even when types reference modules we haven't read.

import coder_generator/types.{
  type CustomType, type GenType, type ParsedType, type TypeAlias, type Variant,
  type VariantField, GTBool, GTDict, GTFloat, GTInt, GTList, GTNil, GTOption,
  GTParameter, GTRef, GTResult, GTString, GTTuple,
}
import glance
import gleam/list
import gleam/option
import gleam/result
import gleam/string

pub type ParseError {
  GlanceError(glance.Error)
}

/// Parse a chunk of Gleam source and return the type definitions we found.
pub fn parse(source: String) -> Result(List(ParsedType), ParseError) {
  use module <- result.try(
    glance.module(source) |> result.map_error(GlanceError),
  )

  let customs =
    module.custom_types
    |> list.map(fn(d) { d.definition })
    |> list.map(custom_to_parsed)
    |> list.map(types.PCustom)

  let aliases =
    module.type_aliases
    |> list.map(fn(d) { d.definition })
    |> list.map(alias_to_parsed)
    |> list.map(types.PAlias)

  Ok(list.append(customs, aliases))
}

fn custom_to_parsed(c: glance.CustomType) -> CustomType {
  types.CustomType(
    name: c.name,
    parameters: c.parameters,
    variants: list.map(c.variants, variant_to_parsed),
  )
}

fn variant_to_parsed(v: glance.Variant) -> Variant {
  types.Variant(name: v.name, fields: list.map(v.fields, field_to_parsed))
}

fn field_to_parsed(f: glance.VariantField) -> VariantField {
  case f {
    glance.LabelledVariantField(item:, label:) ->
      types.LabelledField(label: label, type_: type_to_gen(item))
    glance.UnlabelledVariantField(item:) ->
      types.PositionalField(type_: type_to_gen(item))
  }
}

fn alias_to_parsed(a: glance.TypeAlias) -> TypeAlias {
  types.TypeAlias(
    name: a.name,
    parameters: a.parameters,
    aliased: type_to_gen(a.aliased),
  )
}

/// Translate a glance `Type` into our `GenType`.
pub fn type_to_gen(t: glance.Type) -> GenType {
  case t {
    glance.VariableType(name:, ..) -> GTParameter(name)
    glance.TupleType(elements:, ..) -> GTTuple(list.map(elements, type_to_gen))
    glance.FunctionType(..) ->
      // Functions can't be JSON encoded — fall back to a reference so the
      // generated code still compiles (user can supply their own coder).
      GTRef(module: option.None, name: "Function", parameters: [])
    glance.HoleType(..) -> GTRef(module: option.None, name: "_", parameters: [])
    glance.NamedType(name:, module:, parameters:, ..) ->
      named_to_gen(module, name, parameters)
  }
}

fn named_to_gen(
  module: option.Option(String),
  name: String,
  parameters: List(glance.Type),
) -> GenType {
  let params = list.map(parameters, type_to_gen)
  case module, name, params {
    option.None, "Int", [] -> GTInt
    option.None, "Float", [] -> GTFloat
    option.None, "String", [] -> GTString
    option.None, "Bool", [] -> GTBool
    option.None, "Nil", [] -> GTNil
    option.None, "List", [a] -> GTList(a)
    option.None, "Option", [a] -> GTOption(a)
    option.None, "Result", [a, b] -> GTResult(a, b)
    option.None, "Dict", [a, b] -> GTDict(a, b)
    option.Some("dict"), "Dict", [a, b] -> GTDict(a, b)
    option.Some("option"), "Option", [a] -> GTOption(a)
    _, _, _ -> GTRef(module: module, name: name, parameters: params)
  }
}

/// Best-effort: when we receive a stand-alone fragment without a `pub` we still
/// try to parse it. Glance accepts most snippets, but we provide a wrapper
/// that retries with `pub` prepended on failure.
pub fn parse_lenient(source: String) -> Result(List(ParsedType), ParseError) {
  case parse(source) {
    Ok(parsed) -> Ok(parsed)
    Error(_) -> parse(prepend_pub(source))
  }
}

fn prepend_pub(source: String) -> String {
  source
  |> string.split("\n")
  |> list.map(fn(line) {
    let trimmed = string.trim_start(line)
    case string.starts_with(trimmed, "type ") {
      True -> "pub " <> line
      False -> line
    }
  })
  |> string.join("\n")
}
