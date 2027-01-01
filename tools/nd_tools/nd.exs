#!/usr/bin/env elixir
Code.require_file("../lib/common.exs", __DIR__)
Code.require_file("../lib/launch.exs", __DIR__)

defmodule Xochipilli.Nd do
  @moduledoc """
  What there is to narrow down by, and the lists the programs refer to. A program is described by a file
  in a catalog directory: catalog/ here, and the user's own, laid over it by file name.
  """

  import Xochipilli.Common

  @usage """
  nd PROGRAM INPUT_JSON OUTPUT_JSON [ARGUMENT ...]
         nd --list                          the programs of the catalog
         nd --add LIST MATCH [REASON]       put an entry in a reference list\
  """

  def main(["--list"]), do: Enum.each(catalog(), &IO.puts("#{&1["name"]}\t#{&1["about"]}"))
  def main(["--menu"]), do: Enum.each(catalog(), &IO.puts(menu(&1)))
  def main(["--add", list, match]), do: add(list, match, nil)
  def main(["--add", list, match, reason]), do: add(list, match, reason)
  def main(["--" <> _ | _]), do: throw({:usage, @usage})
  def main(arguments), do: Xochipilli.Launch.main("nd", arguments)

  defp own, do: Path.join(config_dir(), "nd")

  defp catalog do
    [Path.join(__DIR__, "catalog"), Path.join(own(), "catalog")]
    |> Enum.flat_map(&Path.wildcard(&1 <> "/*.json"))
    |> Map.new(&{Path.basename(&1), &1})
    |> Enum.sort()
    |> Enum.map(fn {_, path} -> path |> json!() |> check!(path) end)
  end

  defp check!(%{"name" => name, "program" => program} = entry, path) when is_binary(name) and is_binary(program) do
    check_name!(name)
    # A program with a slash is a path from the file that names it.
    program = if String.contains?(program, "/"), do: Path.expand(program, Path.dirname(path)), else: program
    Map.merge(entry, %{"program" => program, "about" => plain(entry["about"] || ""), "asks" => asks!(entry["argument"], path)})
  end

  defp check!(_, path), do: throw({:fail, "not a catalog entry with a name and a program: #{path}"})

  defp asks!(nil, _), do: ["none"]
  defp asks!(%{"list" => list}, _) when is_binary(list), do: ["list", list, list_path(list)]

  defp asks!(%{"number" => %{"ask" => ask, "default" => default, "min" => min, "max" => max}}, _)
       when is_binary(ask) and is_integer(default) and is_integer(min) and is_integer(max) and min >= 0,
       do: ["number", plain(ask), default, min, max]

  defp asks!(_, path), do: throw({:fail, "an argument is a list or a number (ask, default, min, max): #{path}"})

  # For the guide: fields apart by the unit separator, which no field holds.
  defp menu(entry), do: Enum.join([entry["name"], entry["about"], entry["program"] | entry["asks"]], "\x1f")

  defp plain(text), do: String.replace(text, ~r/[[:cntrl:]]/u, " ")

  defp list_path(list), do: Path.join([own(), "lists", check_name!(list) <> ".json"])

  defp add(list, match, reason) do
    path = list_path(list)
    match = String.trim(match)
    match != "" || throw({:usage, @usage})
    entries = if File.exists?(path), do: json!(path), else: []
    is_list(entries) || throw({:fail, "#{path} is not an array"})

    if Enum.any?(entries, &(is_map(&1) and &1["match"] == match)) do
      IO.puts("already in #{path}: #{match}")
    else
      entry = if reason in [nil, ""], do: %{match: match}, else: %{match: match, reason: reason}
      lines = Enum.map_intersperse(entries ++ [entry], ",\n", &["  ", JSON.encode!(&1)])
      File.mkdir_p!(Path.dirname(path))
      # Renamed into place, so that a list is never half written.
      File.write!(path <> ".new", ["[\n", lines, "\n]\n"])
      File.rename!(path <> ".new", path)
      IO.puts("added to #{path}: #{match}")
    end
  end
end

Xochipilli.Common.run("nd", fn -> Xochipilli.Nd.main(System.argv()) end)
