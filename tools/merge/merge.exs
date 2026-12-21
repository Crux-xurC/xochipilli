#!/usr/bin/env elixir

defmodule Xochipilli.Merge do
  def main([module, input, output | module_arguments]) do
    executable =
      if String.contains?(module, "/") do
        Path.expand(module)
      else
        module
      end

    case System.cmd(executable, [input, output | module_arguments], stderr_to_stdout: true) do
      {message, status} ->
        IO.write(message)
        System.halt(status)
    end
  end

  def main(_) do
    IO.puts(:stderr, "usage: merge.exs MODULE INPUT_JSON OUTPUT_JSON [MODULE_ARGUMENT ...]")
    System.halt(2)
  end
end

Xochipilli.Merge.main(System.argv)
