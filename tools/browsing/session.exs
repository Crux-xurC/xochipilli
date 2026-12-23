#!/usr/bin/env elixir
Code.require_file("../lib/common.exs", __DIR__)

defmodule Xochipilli.Session do
  @moduledoc "Named browser profiles of Xochipilli's own. The user logs in; nothing here reads what the browser keeps."

  import Xochipilli.Common

  @usage """
  session login SITE [NAME]    open the site in the session's own browser profile
         session list                 the sessions there are
         session logout SITE          remove the site's captures from the cache
         session forget SITE NAME     remove a session's browser profile, its login with it\
  """

  def main(["login", site]), do: main(["login", site, site!(site)["session"] || "main"])

  def main(["login", site, name]) do
    settings = site!(site)
    dir = profile_dir(site, name)
    browser = browser!()
    File.mkdir_p!(dir)
    File.chmod!(dir, 0o700)
    IO.puts(:stderr, "session: #{site}/#{name} is open; log in there, then close the window")
    # An ordinary start, with no DevTools connection.
    System.cmd(browser, ["--user-data-dir=#{dir}", "--no-first-run", "--no-default-browser-check", settings["home"]],
      stderr_to_stdout: true
    )
  end

  def main(["list"]) do
    [data_dir(), "profiles", "*", "*"]
    |> Path.join()
    |> Path.wildcard()
    |> Enum.each(fn dir -> IO.puts(Enum.join(Enum.take(Path.split(dir), -2), "/")) end)
  end

  def main(["logout", site]) do
    site!(site)
    remove(captures_dir(site), "no captures of #{site}")
  end

  def main(["forget", site, name]), do: remove(profile_dir(site, name), "no session #{site}/#{name}")
  def main(_), do: throw({:usage, @usage})

  defp remove(dir, missing) do
    if File.dir?(dir) do
      case File.rm_rf(dir) do
        {:ok, _} -> IO.puts("removed #{dir}")
        {:error, reason, path} -> throw({:fail, "cannot remove #{path}: #{:file.format_error(reason)}"})
      end
    else
      IO.puts(missing)
    end
  end
end

Xochipilli.Common.run("session", fn -> Xochipilli.Session.main(System.argv()) end)
