//// CLI entry point. Two modes:
////
////   * stdin pipe: `cat foo.gleam | gleam run -m coder_generator/cli`
////   * file args:  `gleam run -m coder_generator/cli -- foo.gleam bar.gleam`
////
//// In stdin mode the rewritten source is printed to stdout. In file-arg mode
//// each file is rewritten in place.

import argv
import coder_generator
import gleam/io
import gleam/list
import gleam/result
import simplifile

pub fn main() -> Nil {
  case argv.load().arguments {
    [] -> run_stdin()
    files -> run_files(files)
  }
}

fn run_stdin() -> Nil {
  case is_stdin_tty() {
    True -> {
      io.println(
        "Pipe Gleam source to me, or pass file paths as arguments.\n"
        <> "  Usage: cat foo.gleam | gleam run -m coder_generator/cli\n"
        <> "         gleam run -m coder_generator/cli -- file1.gleam file2.gleam",
      )
      Nil
    }
    False -> {
      case read_stdin() {
        Ok(source) -> {
          case coder_generator.process_markers(source) {
            Ok(out) -> io.print(out)
            Error(e) -> {
              io.println_error(format_error(e))
              Nil
            }
          }
        }
        Error(_) -> {
          io.println_error("failed to read stdin")
          Nil
        }
      }
    }
  }
}

fn run_files(files: List(String)) -> Nil {
  list.each(files, process_file)
}

fn process_file(path: String) -> Nil {
  let outcome = {
    use source <- result.try(
      simplifile.read(path)
      |> result.map_error(fn(e) {
        "read error: " <> simplifile.describe_error(e)
      }),
    )
    use generated <- result.try(
      coder_generator.process_markers(source)
      |> result.map_error(format_error),
    )
    simplifile.write(path, generated)
    |> result.map_error(fn(e) {
      "write error: " <> simplifile.describe_error(e)
    })
  }

  case outcome {
    Ok(_) -> io.println(path <> ": ok")
    Error(msg) -> io.println_error(path <> ": " <> msg)
  }
}

fn format_error(e: coder_generator.Error) -> String {
  case e {
    coder_generator.ParseError(_) -> "parse error in marker block"
  }
}

@external(erlang, "coder_generator_ffi", "read_stdin")
fn read_stdin() -> Result(String, anything)

@external(erlang, "coder_generator_ffi", "is_stdin_tty")
fn is_stdin_tty() -> Bool
