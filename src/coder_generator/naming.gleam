//// Naming conventions for generated functions.
////
//// `User` -> `user_to_json`, `user_decoder`
//// `UserId` -> `user_id_to_json`, `user_id_decoder`

import gleam/list
import gleam/string

/// PascalCase -> snake_case.
pub fn snake_case(name: String) -> String {
  name
  |> string.to_graphemes
  |> list.index_fold("", fn(acc, g, i) {
    case is_upper(g), i {
      True, 0 -> acc <> string.lowercase(g)
      True, _ -> acc <> "_" <> string.lowercase(g)
      False, _ -> acc <> g
    }
  })
}

fn is_upper(g: String) -> Bool {
  g != string.lowercase(g)
}

pub fn encoder_name(type_name: String) -> String {
  snake_case(type_name) <> "_to_json"
}

pub fn decoder_name(type_name: String) -> String {
  snake_case(type_name) <> "_decoder"
}

pub fn param_encoder_name(param: String) -> String {
  param <> "_to_json"
}

pub fn param_decoder_name(param: String) -> String {
  param <> "_decoder"
}
