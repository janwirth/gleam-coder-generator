//// Find `// [generator-start]` / `// [generator-end]` blocks and replace
//// any previously-generated section with freshly-generated code.

import coder_generator/generator
import gleam/list
import gleam/result
import gleam/string

pub const start_marker = "// [generator-start]"

pub const end_marker = "// [generator-end]"

pub const gen_start = "// [generator-generated-start] -- DO NOT MODIFY or remove this line"

pub const gen_end = "// [generator-generated-end]"

pub type ProcessError {
  GenerateError(generator.GenerateError)
}

/// Walk the input text. For every marker block, regenerate the contents and
/// replace any prior generated section.
pub fn process(input: String) -> Result(String, ProcessError) {
  let existing_imports = collect_imports(input)
  process_loop(input, "", existing_imports)
}

fn process_loop(
  remaining: String,
  acc: String,
  existing: List(String),
) -> Result(String, ProcessError) {
  case string.split_once(remaining, start_marker) {
    Error(Nil) -> Ok(acc <> remaining)
    Ok(#(before, after_start)) -> {
      case string.split_once(after_start, end_marker) {
        Error(Nil) -> Ok(acc <> remaining)
        Ok(#(block_inner, after_end)) -> {
          use new_block <- result.try(transform_block(block_inner, existing))
          let block = start_marker <> new_block <> end_marker
          process_loop(after_end, acc <> before <> block, existing)
        }
      }
    }
  }
}

fn transform_block(
  block: String,
  existing_imports: List(String),
) -> Result(String, ProcessError) {
  let user_input = strip_existing_generated(block)
  use raw <- result.map(
    generator.generate(user_input)
    |> result.map_error(GenerateError),
  )
  let generated = drop_imports(raw, existing_imports)
  let trimmed_input = trim_trailing_blank(user_input)
  "\n"
  <> trimmed_input
  <> "\n\n"
  <> gen_start
  <> "\n"
  <> generated
  <> "\n"
  <> gen_end
  <> "\n"
}

/// Strip any `import …` line from `generated` that already appears in
/// `existing` (taking only the import path, ignoring `as` aliases).
fn drop_imports(generated: String, existing: List(String)) -> String {
  generated
  |> string.split("\n")
  |> list.filter(fn(line) {
    case string.starts_with(string.trim_start(line), "import ") {
      False -> True
      True -> {
        let path = import_path(line)
        !list.contains(existing, path)
      }
    }
  })
  |> string.join("\n")
}

fn collect_imports(source: String) -> List(String) {
  source
  |> string.split("\n")
  |> list.filter_map(fn(line) {
    case string.starts_with(string.trim_start(line), "import ") {
      True -> Ok(import_path(line))
      False -> Error(Nil)
    }
  })
}

fn import_path(line: String) -> String {
  let trimmed = string.trim_start(line)
  // Drop the leading "import " (7 chars) and stop at the first whitespace, '.'
  // followed by '{', or end-of-line.
  let rest = case string.split_once(trimmed, "import ") {
    Ok(#(_, after)) -> after
    Error(Nil) -> trimmed
  }
  rest
  |> string.split(" ")
  |> first_non_empty
  |> string.split(".")
  |> first_non_empty
}

fn first_non_empty(xs: List(String)) -> String {
  case xs {
    [] -> ""
    [head, ..rest] ->
      case string.trim(head) {
        "" -> first_non_empty(rest)
        s -> s
      }
  }
}

fn strip_existing_generated(block: String) -> String {
  case string.split_once(block, gen_start) {
    Ok(#(before, _)) -> before
    Error(Nil) -> block
  }
}

fn trim_trailing_blank(s: String) -> String {
  s
  |> string.split("\n")
  |> list.reverse
  |> drop_blanks
  |> list.reverse
  |> string.join("\n")
}

fn drop_blanks(lines: List(String)) -> List(String) {
  case lines {
    [] -> []
    [head, ..rest] ->
      case string.trim(head) {
        "" -> drop_blanks(rest)
        _ -> [head, ..rest]
      }
  }
}
