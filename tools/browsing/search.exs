#!/usr/bin/env elixir
Code.require_file("../lib/common.exs", __DIR__)

defmodule Xochipilli.Search do
  @moduledoc """
  A site's search in one step: its search address, one plain request, its parser. Gives the records.
  For sites whose settings say so (`search_parser`); no browser, no login, and no picture is loaded.
  """

  import Xochipilli.Common

  @max_bytes 20_000_000

  def main([site | [_ | _] = words]) do
    settings = site!(site)

    module =
      settings["search_parser"] ||
        throw({:fail, "#{settings["name"]} has no search in one step; use discover search #{site}, then capture"})

    parser = System.find_executable(module) || throw({:fail, "parser not found: #{module}"})
    query = Enum.join(words, " ")
    address = search_address(settings, query)
    html = get!(address, settings["limits"]["max_seconds"] * 1000)

    dir = save_page!(captures_dir(site), html, %{site: site, address: address, final_url: address, query: query})
    index = Path.join(dir, "index.json")

    case System.cmd(parser, [Path.join(dir, "page.html"), index]) do
      {_, 0} -> :ok
      {_, status} -> throw({:fail, "#{module} ended with #{status}; the page is #{dir}/page.html"})
    end

    records = read!(index)
    IO.puts(:stderr, "search: #{length(decode!(records, index))} records; also in #{dir}")
    IO.write(records)
  end

  def main(_), do: throw({:usage, "search SITE WORD... > INDEX_JSON"})

  defp get!(address, timeout) do
    {:ok, _} = Application.ensure_all_started([:inets, :ssl])
    # Texts such as “3 days ago” come in the user's language.
    language = (System.get_env("LANG") || "") |> String.split(["_", "."]) |> hd()
    language = if language =~ ~r/\A[a-z]{2,3}\z/, do: language <> ",en;q=0.5", else: "en"
    headers = [{~c"accept-language", String.to_charlist(language)}]
    # A redirect is not followed: it leads to a login, a consent page or another site.
    options = [timeout: timeout, connect_timeout: 10_000, autoredirect: false] ++ tls(address)

    case :httpc.request(:get, {String.to_charlist(address), headers}, options, body_format: :binary) do
      {:ok, {{_, 200, _}, _, body}} when byte_size(body) <= @max_bytes -> body
      {:ok, {{_, 200, _}, _, _}} -> throw({:fail, "the page is too large"})
      {:ok, {{_, status, _}, _, _}} -> throw({:fail, "#{address} answered #{status}; try discover search and capture"})
      {:error, reason} -> throw({:fail, "cannot get #{address}: #{inspect(reason)}"})
    end
  end

  defp tls("https:" <> _) do
    [ssl: :httpc.ssl_verify_host_options(true)]
  rescue
    _ -> throw({:fail, "the system's CA certificates were not found"})
  end

  # Said, because httpc looks for the certificates otherwise.
  defp tls(_), do: [ssl: []]
end

Xochipilli.Common.run("search", fn -> Xochipilli.Search.main(System.argv()) end)
