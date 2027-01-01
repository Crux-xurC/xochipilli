defmodule Xochipilli.Common do
  @moduledoc "What the tools share: messages, places on disk, and the sites' settings."

  @root Path.expand("../..", __DIR__)

  def fail(tool, message, status \\ 1) do
    IO.puts(:stderr, "#{tool}: #{message}")
    System.halt(status)
  end

  # Runs a tool's work; what it throws as {:fail, message} becomes one line and a status.
  def run(tool, fun) do
    # What is said and given is UTF-8, whatever the locale.
    for device <- [:standard_io, :standard_error], do: :io.setopts(device, encoding: :unicode)
    fun.()
  catch
    {:fail, message} -> fail(tool, message)
    {:usage, message} -> fail(tool, "usage: " <> message, 2)
  end

  def config_dir, do: place("XDG_CONFIG_HOME", ".config")
  def data_dir, do: place("XDG_DATA_HOME", ".local/share")
  def cache_dir, do: place("XDG_CACHE_HOME", ".cache")

  defp place(variable, default) do
    base =
      case System.get_env(variable) do
        value when value in [nil, ""] -> Path.join(System.user_home!(), default)
        value -> value
      end

    Path.join(base, "xochipilli")
  end

  def sites_dir, do: System.get_env("XOCHIPILLI_SITES") || Path.join(@root, "sites")

  # sites/<site>.json, with the user's own file of the same name laid over it.
  def site!(name) do
    check_name!(name)
    shipped = Path.join(sites_dir(), name <> ".json")
    own = Path.join([config_dir(), "sites", name <> ".json"])
    File.exists?(shipped) || throw({:fail, "unknown site: #{name} (known: #{Enum.join(site_names(), ", ")})"})

    settings = json!(shipped)
    settings = if File.exists?(own), do: merge(settings, json!(own)), else: settings
    check_limits!(settings["limits"])
    settings
  end

  def site_names do
    sites_dir() |> Path.join("*.json") |> Path.wildcard() |> Enum.map(&Path.basename(&1, ".json"))
  end

  defp merge(a, b) when is_map(a) and is_map(b), do: Map.merge(a, b, fn _, x, y -> merge(x, y) end)
  defp merge(_, b), do: b

  # A capture always ends: the time limit is there, and it is not a day.
  def check_limits!(limits) do
    for {key, range} <- [
          {"max_seconds", 1..600},
          {"max_items", 1..10_000},
          {"max_scrolls", 0..1000},
          {"wait_ms", 100..60_000}
        ] do
      value = limits[key]

      (is_integer(value) and value in range) ||
        throw({:fail, "limit #{key} must be an integer from #{range.first} to #{range.last}, not #{inspect(value)}"})
    end

    limits
  end

  # Names become directories.
  def check_name!(name) do
    Regex.match?(~r/\A[A-Za-z0-9_-]+\z/, name) ||
      throw({:fail, "a name has letters, digits, _ and - only: #{inspect(name)}"})

    name
  end

  def profile_dir(site, session), do: Path.join([data_dir(), "profiles", check_name!(site), check_name!(session)])
  def captures_dir(site), do: Path.join([cache_dir(), "captures", check_name!(site)])

  # The address of a site's search for the words.
  def search_address(settings, query), do: String.replace(settings["search"], "{query}", URI.encode_www_form(query))

  # Saves a page and what is known of it in a new directory under `parent`, or in `dir` when given.
  def save_page!(parent, html, metadata, dir \\ nil) do
    at = DateTime.utc_now()
    dir = dir || Path.join(parent, Calendar.strftime(at, "%Y%m%dT%H%M%S.%fZ"))
    file = Path.join(dir, "page.html")
    File.exists?(file) && throw({:fail, "#{file} is there already"})
    File.mkdir_p!(dir)
    File.chmod!(dir, 0o700)
    File.write!(file, html)
    metadata = Map.put(metadata, :captured_at, DateTime.to_iso8601(at))
    File.write!(Path.join(dir, "metadata.json"), JSON.encode!(metadata) <> "\n")
    dir
  end

  def read!(path) do
    case File.read(path) do
      {:ok, text} -> text
      {:error, reason} -> throw({:fail, "cannot read #{path}: #{:file.format_error(reason)}"})
    end
  end

  def json!(path), do: path |> read!() |> decode!(path)

  def decode!(text, where) do
    case JSON.decode(text) do
      {:ok, value} -> value
      {:error, _} -> throw({:fail, "not JSON: #{where}"})
    end
  end

  def host_of(address) when is_binary(address) do
    case URI.new(address) do
      {:ok, %URI{scheme: scheme, host: host}} when scheme in ["http", "https"] and host not in [nil, ""] ->
        String.downcase(host)

      _ ->
        nil
    end
  end

  def host_of(_), do: nil

  def sites, do: Enum.map(site_names(), &site!/1)

  # The site an address is of, and the address to use for it.
  def site_address!(sites, address) do
    host = host_of(address)

    settings =
      Enum.find(sites, &(host in &1["hosts"])) || throw({:fail, "no known site has this address: #{inspect(address)}"})

    {settings["site"], canonical(settings, address)}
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

  # The record of a parser's output that has the id.
  def record!(records, id, file) do
    is_list(records) || throw({:fail, "#{file} is not an array of records"})
    Enum.find(records, &(is_map(&1) and &1["id"] == id)) || throw({:fail, "no record with id #{id} in #{file}"})
  end

  # The browser capture drives, of the Chromium family (capture speaks its DevTools protocol).
  def browser! do
    names =
      case System.get_env("XOCHIPILLI_BROWSER") do
        value when value in [nil, ""] -> ~w(chromium google-chrome-stable google-chrome)
        value -> [value]
      end

    Enum.find_value(names, &System.find_executable/1) ||
      throw({:fail, "no browser found (looked for #{Enum.join(names, ", ")}); set XOCHIPILLI_BROWSER"})
  end
end
