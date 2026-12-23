#!/usr/bin/env elixir
Code.require_file("../lib/common.exs", __DIR__)

defmodule Xochipilli.GophertubeList do
  @moduledoc "Turns xochipilli.index.v1 records of YouTube into the lines `gophertube --list` reads."

  import Xochipilli.Common

  def main([input, output]) do
    records = json!(input)
    is_list(records) || throw({:fail, "#{input} is not an array of records"})
    lines = for %{"site" => "yt", "url" => url} = record when is_binary(url) <- records, do: line(record)
    lines == [] && throw({:fail, "no YouTube records in #{input}"})

    case File.write(output, lines) do
      :ok -> IO.puts(:stderr, "viewer: #{length(lines)} videos; now: gophertube --list #{output}")
      {:error, reason} -> throw({:fail, "cannot write #{output}: #{:file.format_error(reason)}"})
    end
  end

  def main(_), do: throw({:usage, "viewer INDEX_JSON OUTPUT_JSONL"})

  defp line(record) do
    thumbnail = Enum.find_value(record["media"] || [], &(&1["kind"] == "thumbnail" && &1["url"]))

    fields = [
      url: record["url"], title: record["text"], author: record["author"], duration: record["duration_text"],
      views: record["views_text"], published: record["published_text"] || record["published_at"], thumbnail: thumbnail
    ]

    [JSON.encode!(for({key, value} <- fields, is_binary(value), into: %{}, do: {key, value})), "\n"]
  end
end

Xochipilli.Common.run("viewer", fn -> Xochipilli.GophertubeList.main(System.argv()) end)
