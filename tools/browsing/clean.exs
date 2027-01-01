#!/usr/bin/env elixir
Code.require_file("../lib/common.exs", __DIR__)

defmodule Xochipilli.Clean do
  @moduledoc "Removes what searches and captures left in the cache. Sessions and the user's settings stay."

  import Xochipilli.Common

  def main([]), do: clean(false)
  def main(["--yes"]), do: clean(true)
  def main(_), do: throw({:usage, "clean [--yes]"})

  defp clean(sure) do
    root = Path.join(cache_dir(), "captures")

    case Path.wildcard(Path.join(root, "*/*")) do
      [] ->
        IO.puts("nothing to remove in #{root}")

      dirs ->
        size = dirs |> Enum.flat_map(&Path.wildcard(&1 <> "/**")) |> Enum.map(&size/1) |> Enum.sum()
        IO.puts("#{length(dirs)} searches and captures, #{Float.round(size / 1_000_000, 1)} MB, in #{root}")

        if sure or yes?() do
          case File.rm_rf(root) do
            {:ok, _} -> IO.puts("removed")
            {:error, reason, path} -> throw({:fail, "cannot remove #{path}: #{:file.format_error(reason)}"})
          end
        else
          IO.puts("left as they are")
        end
    end
  end

  defp size(path) do
    case File.lstat(path) do
      {:ok, %{type: :regular, size: size}} -> size
      _ -> 0
    end
  end

  defp yes? do
    answer = IO.gets("Remove them? [y/N] > ")
    is_binary(answer) and String.downcase(String.trim(answer)) in ["y", "yes"]
  end
end

Xochipilli.Common.run("clean", fn -> Xochipilli.Clean.main(System.argv()) end)
