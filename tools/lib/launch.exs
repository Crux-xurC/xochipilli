defmodule Xochipilli.Launch do
  @moduledoc "Starts an external module with an input and an output path. Interprets neither."

  def main(tool, [module, input, output | module_arguments]) do
    # A name with a slash is a path from here; a bare name is looked up on PATH.
    wanted = if String.contains?(module, "/"), do: Path.expand(module), else: module

    case System.find_executable(wanted) do
      nil ->
        IO.puts(:stderr, "#{tool}: module not found or not executable: #{wanted}")
        System.halt(127)

      executable ->
        # The module's stderr is left alone, so it reaches ours and not our stdout.
        :io.setopts(:standard_io, encoding: :unicode)
        {message, status} = System.cmd(executable, [input, output | module_arguments])
        IO.write(message)
        System.halt(status)
    end
  end

  def main(tool, _) do
    IO.puts(:stderr, "usage: #{tool} MODULE INPUT OUTPUT [MODULE_ARGUMENT ...]")
    System.halt(2)
  end
end
