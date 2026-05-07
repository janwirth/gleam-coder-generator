//// Internal AST: simplified Gleam types we know how to encode/decode.

import gleam/option.{type Option}

pub type GenType {
  GTInt
  GTFloat
  GTString
  GTBool
  GTNil
  GTList(GenType)
  GTOption(GenType)
  GTResult(GenType, GenType)
  GTDict(GenType, GenType)
  GTTuple(List(GenType))
  GTRef(module: Option(String), name: String, parameters: List(GenType))
  GTParameter(String)
}

/// A custom type variant: `User(name: String, age: Int)` etc.
pub type Variant {
  Variant(name: String, fields: List(VariantField))
}

pub type VariantField {
  /// Labelled record-style field: `name: String`
  LabelledField(label: String, type_: GenType)
  /// Positional / unlabelled field
  PositionalField(type_: GenType)
}

/// A custom type definition translated from glance.
pub type CustomType {
  CustomType(name: String, parameters: List(String), variants: List(Variant))
}

/// A type alias: `pub type UserId = Int`.
pub type TypeAlias {
  TypeAlias(name: String, parameters: List(String), aliased: GenType)
}

pub type ParsedType {
  PCustom(CustomType)
  PAlias(TypeAlias)
}
