//// Public library API.
////
//// ```gleam
//// import coder_generator
////
//// let assert Ok(generated) =
////   coder_generator.generate(
////     "pub type User { User(name: String, age: Int) }",
////   )
//// ```
////
//// `generate/1` returns just the encoder/decoder code for the supplied type
//// definitions. `process_markers/1` is the higher-level entry point used by
//// the CLI: it scans for `// [generator-start]` / `// [generator-end]`
//// blocks and rewrites any previously-generated section in place.

import coder_generator/generator
import coder_generator/markers
import coder_generator/parser

/// Parse-error wrapper.
pub type Error {
  ParseError(parser.ParseError)
}

/// Generate encoders + decoders for a chunk of Gleam type definitions.
pub fn generate(source: String) -> Result(String, Error) {
  generator.generate(source) |> wrap_generate
}

/// Process a full file: rewrites every `// [generator-start]` block with
/// freshly generated coders. Existing generated sections are replaced.
pub fn process_markers(source: String) -> Result(String, Error) {
  markers.process(source) |> wrap_markers
}

fn wrap_generate(r: Result(a, generator.GenerateError)) -> Result(a, Error) {
  case r {
    Ok(v) -> Ok(v)
    Error(e) -> Error(ParseError(e))
  }
}

fn wrap_markers(r: Result(a, markers.ProcessError)) -> Result(a, Error) {
  case r {
    Ok(v) -> Ok(v)
    Error(markers.GenerateError(e)) -> Error(ParseError(e))
  }
}
