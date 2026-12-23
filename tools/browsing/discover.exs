#!/usr/bin/env elixir
Code.require_file("../lib/common.exs", __DIR__)

defmodule Xochipilli.Discover do
  @moduledoc "Makes URL handoffs, one JSON object a line. Opens no page."

  import Xochipilli.Common

  @usage """
  discover search SITE WORD...     the site's search page for the words
         discover url ADDRESS...          addresses given here
         discover list FILE               addresses in a file, one a line (# starts a comment)
         discover pick INDEX_JSON ID...   chosen records of a parser's output\
  """

  def main(["search", site | [_ | _] = words]) do
    settings = site!(site)
    query = Enum.join(words, " ")
    address = String.replace(settings["search"], "{query}", URI.encode_www_form(query))
    put(site, address, "search", query)
  end

  def main(["url" | [_ | _] = addresses]) do
    sites = sites()
    addresses |> Enum.map(&from_address(sites, &1, "url", &1)) |> Enum.each(&put/1)
  end

  def main(["list", file]) do
    sites = sites()

    file
    |> read!()
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == "" or String.starts_with?(&1, "#")))
    |> Enum.map(&from_address(sites, &1, "list", Path.basename(file)))
    |> Enum.each(&put/1)
  end

  def main(["pick", file | [_ | _] = ids]) do
    records = json!(file)
    is_list(records) || throw({:fail, "#{file} is not an array of records"})
    sites = sites()

    ids
    |> Enum.map(fn id ->
      record =
        Enum.find(records, &(is_map(&1) and &1["id"] == id)) || throw({:fail, "no record with id #{id} in #{file}"})

      from_address(sites, record["url"], "index", Path.basename(file))
    end)
    |> Enum.each(&put/1)
  end

  def main(_), do: throw({:usage, @usage})

  defp sites, do: Enum.map(site_names(), &site!/1)

  defp from_address(sites, address, kind, value) do
    host = host_of(address)

    settings =
      Enum.find(sites, &(host in &1["hosts"])) || throw({:fail, "no known site has this address: #{inspect(address)}"})

    {settings["site"], canonical(settings, address), kind, value}
  end

  # One address for one item, without tracking parameters. Other pages of the site stay as given.
  defp canonical(settings, address) do
    Enum.find_value(settings["items"], address, fn item ->
      case Regex.run(Regex.compile!(item["match"]), address) do
        [_, id | _] -> String.replace(item["url"], "{id}", id)
        _ -> nil
      end
    end)
  end

  defp put({site, address, kind, value}), do: put(site, address, kind, value)

  defp put(site, address, kind, value) do
    IO.puts(
      JSON.encode!(%{
        kind: "xochipilli.url-handoff.v1",
        site: site,
        address: address,
        source: %{kind: kind, value: value},
        adapter: site
      })
    )
  end
end

Xochipilli.Common.run("discover", fn -> Xochipilli.Discover.main(System.argv()) end)
