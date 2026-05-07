-module(coder_generator_ffi).
-export([read_stdin/0, is_stdin_tty/0]).

read_stdin() ->
    read_stdin([]).

read_stdin(Acc) ->
    case io:get_line("") of
        eof -> {ok, unicode:characters_to_binary(lists:reverse(Acc))};
        {error, Reason} -> {error, Reason};
        Data when is_list(Data); is_binary(Data) ->
            read_stdin([Data | Acc])
    end.

is_stdin_tty() ->
    case io:getopts(standard_io) of
        Opts when is_list(Opts) ->
            case proplists:get_value(terminal, Opts, false) of
                true -> true;
                _ -> false
            end;
        _ -> false
    end.
