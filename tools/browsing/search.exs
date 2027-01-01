#!/usr/bin/env elixir
Code.require_file("../lib/common.exs", __DIR__)

defmodule Xochipilli.Search do
  @moduledoc """
  A site's search in one step: its search address, a plain request, its parser. Gives the records.
  For sites whose settings say so (`search_parser`); no browser, no login, and no picture is loaded.
  """

  import Xochipilli.Common

  @max_bytes 20_000_000
  @max_pages 10

  @usage """
  search [--max N] [--out DIR] SITE WORD... > INDEX_JSON
         search --sites    the sites it works for

    --max N      up to N records, 1 to 100; without it, what the first page has
    --out DIR    keep the pages and index.json there, not in the cache\
  """

  def main(["--sites"]) do
    for %{"search_parser" => _} = settings <- sites(), do: IO.puts("#{settings["site"]}\t#{settings["name"]}")
  end

  def main(argv) do
    # Options come first, so that a word may start with “-”, which leaves a word out of a search.
    case OptionParser.parse_head(argv, strict: [max: :integer, out: :string]) do
      {opts, [site | [_ | _] = words], []} -> search(site, Enum.join(words, " "), opts)
      _ -> throw({:usage, @usage})
    end
  end

  defp search(site, query, opts) do
    max = opts[:max]
    max in 1..100 or max == nil || throw({:fail, "--max is from 1 to 100, not #{max}"})
    settings = site!(site)

    module =
      settings["search_parser"] ||
        throw({:fail, "#{settings["name"]} has no search in one step; use discover search #{site}, then capture"})

    parser = System.find_executable(module) || throw({:fail, "parser not found: #{module}"})
    address = search_address(settings, query)
    timeout = settings["limits"]["max_seconds"] * 1000
    html = request!(:get, address, nil, timeout)
    metadata = %{site: site, address: address, final_url: address, query: query}
    dir = save_page!(captures_dir(site), html, metadata, opts[:out])
    first = Path.join(dir, "page.html")
    records = more(parse!(parser, first, dir), first, 2, %{parser: parser, first: first, dir: dir, address: address, timeout: timeout, max: max})
    records = if max, do: Enum.take(records, max), else: records

    index = Path.join(dir, "index.json")
    # An array, with a record a line.
    json = ["[\n", records |> Enum.map(&JSON.encode!/1) |> Enum.intersperse(",\n"), "\n]\n"]
    File.write!(index, json)
    IO.puts(:stderr, "search: #{length(records)} records; also in #{dir}")
    IO.write(IO.iodata_to_binary(json))
  end

  # Asks for the next results, as the site's page does when scrolled, until there are enough or no more.
  defp more(records, last, n, search) do
    with true <- search.max != nil and length(records) < search.max and n <= @max_pages,
         {text, 0} when text != "" <- System.cmd(search.parser, ["--next", search.first, last]) do
      %{"path" => "/" <> _ = path, "body" => body} = decode!(text, "the parser's --next")
      Process.sleep(500)
      page = Path.join(search.dir, "page-#{n}.json")
      # The same site, whatever the page says.
      address = search.address |> URI.parse() |> Map.merge(%{path: path, query: nil}) |> URI.to_string()
      File.write!(page, request!(:post, address, JSON.encode!(body), search.timeout))

      case Enum.uniq_by(records ++ parse!(search.parser, page, search.dir), & &1["id"]) do
        ^records -> records
        longer -> more(longer, page, n + 1, search)
      end
    else
      _ -> records
    end
  catch
    # What there is already is worth more than nothing.
    {:fail, message} ->
      IO.puts(:stderr, "search: stopped at #{length(records)} records: #{message}")
      records
  end

  defp parse!(parser, page, dir) do
    out = Path.join(dir, "records.json")

    case System.cmd(parser, [page, out]) do
      {_, 0} -> :ok
      {_, status} -> throw({:fail, "#{Path.basename(parser)} ended with #{status}; the page is #{page}"})
    end

    records = json!(out)
    File.rm(out)
    records
  end

  defp request!(method, address, body, timeout) do
    {:ok, _} = Application.ensure_all_started([:inets, :ssl])
    # Texts such as “3 days ago” come in the user's language.
    language = (System.get_env("LANG") || "") |> String.split(["_", "."]) |> hd()
    language = if language =~ ~r/\A[a-z]{2,3}\z/, do: language <> ",en;q=0.5", else: "en"
    headers = [{~c"accept-language", String.to_charlist(language)}]
    # A redirect is not followed: it leads to a login, a consent page or another site.
    options = [timeout: timeout, connect_timeout: 10_000, autoredirect: false] ++ tls(address)

    url = String.to_charlist(address)
    request = if method == :post, do: {url, headers, ~c"application/json", body}, else: {url, headers}

    case :httpc.request(method, request, options, body_format: :binary) do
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
