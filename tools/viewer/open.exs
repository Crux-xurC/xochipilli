#!/usr/bin/env elixir
Code.require_file("../lib/common.exs", __DIR__)

defmodule Xochipilli.Open do
  @moduledoc "Hands the address of one record to the user's ordinary browser. What is done there is the user's."

  import Xochipilli.Common

  # An opener may stay for as long as the browser does; a failure comes sooner than this.
  @wait 2000

  def main([input, id]) do
    {_, address} = input |> json!() |> record!(id, input) |> Map.get("url") |> then(&site_address!(sites(), &1))
    open(opener!(), address)
    IO.puts(:stderr, "open: #{address}")
  end

  def main(_), do: throw({:usage, "open INDEX_JSON ID"})

  defp opener! do
    name =
      case System.get_env("XOCHIPILLI_OPENER") do
        value when value in [nil, ""] -> "xdg-open"
        value -> value
      end

    System.find_executable(name) || throw({:fail, "#{name} not found; set XOCHIPILLI_OPENER"})
  end

  defp open(opener, address) do
    # The browser outlives this tool, so it is given none of its input or output.
    script = ~s(exec "$@" </dev/null >/dev/null 2>&1)
    port = Port.open({:spawn_executable, "/bin/sh"}, [:exit_status, args: ["-c", script, "sh", opener, address]])

    receive do
      {^port, {:exit_status, 0}} -> :ok
      {^port, {:exit_status, status}} -> throw({:fail, "#{opener} ended with #{status}: #{address}"})
    after
      @wait -> :ok
    end
  end
end

Xochipilli.Common.run("open", fn -> Xochipilli.Open.main(System.argv()) end)
