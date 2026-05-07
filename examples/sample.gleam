// Run me with:
//   gleam run -m coder_generator/cli -- examples/sample.gleam
//
// The generator will fill in the section between [generator-start] and
// [generator-end]. Re-run any time — the existing generated section is
// detected and replaced.

import gleam/dict
import gleam/option

// [generator-start]

pub type User {
  User(name: String, age: Int, email: option.Option(String), tags: List(String))
}

pub type Color {
  Red
  Green
  Blue
}

pub type Shape {
  Circle(radius: Float)
  Square(side: Float)
}

pub type Box(a) {
  Box(value: a, label: String)
}

pub type Tags {
  Tags(items: dict.Dict(String, Int))
}

pub type UserId =
  Int

// [generator-generated-start] -- DO NOT MODIFY or remove this line
import gleam/dynamic/decode
import gleam/json

pub fn tags_decoder() -> decode.Decoder(Tags) {
  use items <- decode.field("items", decode.dict(decode.string, decode.int))
  decode.success(Tags(items:))
}

pub fn tags_to_json(value: Tags) -> json.Json {
  json.object([
    #("items", json.dict(value.items, fn(k) { k }, json.int)),
  ])
}

pub fn box_decoder(a_decoder: decode.Decoder(a)) -> decode.Decoder(Box(a)) {
  use value <- decode.field("value", a_decoder)
  use label <- decode.field("label", decode.string)
  decode.success(Box(value:, label:))
}

pub fn box_to_json(value: Box(a), a_to_json: fn(a) -> json.Json) -> json.Json {
  json.object([
    #("value", a_to_json(value.value)),
    #("label", json.string(value.label)),
  ])
}

pub fn shape_decoder() -> decode.Decoder(Shape) {
  use variant <- decode.field("type", decode.string)
  case variant {
    "Circle" -> {
      use radius <- decode.field("radius", decode.float)
      decode.success(Circle(radius:))
    }
    "Square" -> {
      use side <- decode.field("side", decode.float)
      decode.success(Square(side:))
    }
    _ -> decode.failure(Circle(radius: 0.0), "Shape")
  }
}

pub fn shape_to_json(value: Shape) -> json.Json {
  case value {
    Circle(radius: v0) ->
      json.object([
        #("type", json.string("Circle")),
        #("radius", json.float(v0)),
      ])
    Square(side: v0) ->
      json.object([
        #("type", json.string("Square")),
        #("side", json.float(v0)),
      ])
  }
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

pub fn user_decoder() -> decode.Decoder(User) {
  use name <- decode.field("name", decode.string)
  use age <- decode.field("age", decode.int)
  use email <- decode.field("email", decode.optional(decode.string))
  use tags <- decode.field("tags", decode.list(decode.string))
  decode.success(User(name:, age:, email:, tags:))
}

pub fn user_to_json(value: User) -> json.Json {
  json.object([
    #("name", json.string(value.name)),
    #("age", json.int(value.age)),
    #("email", json.nullable(value.email, json.string)),
    #("tags", json.array(value.tags, json.string)),
  ])
}

pub fn user_id_decoder() -> decode.Decoder(UserId) {
  decode.int
}

pub fn user_id_to_json(value: UserId) -> json.Json {
  json.int(value)
}
// [generator-generated-end]
// [generator-end]
