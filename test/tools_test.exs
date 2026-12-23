# The tools as a person runs them, on synthetic pages only.
#   elixir test/tools_test.exs          capture is tested when a Chromium-family browser is found
# html_index_yt must be on PATH (nix develop puts it there).
ExUnit.start()

defmodule Server do
  @moduledoc "Serves the synthetic site on a free port of this machine."

  def start(pages) do
    {:ok, listen} = :gen_tcp.listen(0, [:binary, active: false, reuseaddr: true, ip: {127, 0, 0, 1}])
    {:ok, port} = :inet.port(listen)
    spawn_link(fn -> loop(listen, pages) end)
    port
  end

  defp loop(listen, pages) do
    {:ok, socket} = :gen_tcp.accept(listen)

    spawn(fn ->
      with {:ok, request} <- :gen_tcp.recv(socket, 0, 5000) do
        [_, path | _] = String.split(request, " ")
        {status, body} = if page = pages[path], do: {"200 OK", page}, else: {"404 Not Found", ""}

        :gen_tcp.send(socket, [
          "HTTP/1.1 #{status}\r\nContent-Type: text/html; charset=utf-8\r\n",
          "Content-Length: #{byte_size(body)}\r\nConnection: close\r\n\r\n", body
        ])
      end

      :gen_tcp.close(socket)
    end)

    loop(listen, pages)
  end
end

defmodule Tools do
  @moduledoc "Runs a tool with places of its own, so the modules below can run side by side."

  @root Path.expand("..", __DIR__)
  defmacro __using__(_) do
    quote do
      use ExUnit.Case, async: true
      import Tools
      setup do: Tools.place()
    end
  end

  def place do
    dir = Path.join(System.tmp_dir!(), "xochipilli-test-#{System.unique_integer([:positive])}-#{System.os_time()}")
    File.mkdir_p!(dir)
    ExUnit.Callbacks.on_exit(fn -> File.rm_rf!(dir) end)
    {:ok, dir: dir}
  end

  def run(dir, args, env \\ []) do
    env =
      [{"XDG_CONFIG_HOME", dir <> "/config"}, {"XDG_DATA_HOME", dir <> "/data"}, {"XDG_CACHE_HOME", dir <> "/cache"}] ++ env

    # stderr goes to a file, so what a tool says and what it gives are looked at apart.
    script = ~s(exec elixir "$0" "$@" 2>"$ERR")
    env = [{"ERR", dir <> "/err"} | env]
    {out, status} = System.cmd("sh", ["-c", script, Path.join(@root, "main.exs") | args], env: env)
    {out, status, File.read!(dir <> "/err")}
  end

  def handoffs(out), do: out |> String.split("\n", trim: true) |> Enum.map(&JSON.decode!/1)
end

defmodule DiscoverTest do
  use Tools

  test "discover makes a search address", %{dir: dir} do
    {out, 0, ""} = run(dir, ["discover", "search", "yt", "猫 a&b"])
    [handoff] = handoffs(out)
    assert handoff["kind"] == "xochipilli.url-handoff.v1"
    assert handoff["address"] == "https://www.youtube.com/results?search_query=" <> URI.encode_www_form("猫 a&b")
    assert handoff["source"] == %{"kind" => "search", "value" => "猫 a&b"}
  end

  test "discover finds the site of an address and gives an item one address", %{dir: dir} do
    {out, 0, ""} =
      run(dir, [
        "discover", "url", "https://youtu.be/aaaaaaaaaaa?si=tracking", "https://twitter.com/someone/status/123?s=20",
        "https://www.youtube.com/watch?list=PL1&v=bbbbbbbbbbb&t=3", "https://jp.pinterest.com/pin/45/"
      ])

    assert Enum.map(handoffs(out), &{&1["site"], &1["address"]}) == [
             {"yt", "https://www.youtube.com/watch?v=aaaaaaaaaaa"},
             {"xt", "https://x.com/i/status/123"},
             {"yt", "https://www.youtube.com/watch?v=bbbbbbbbbbb"},
             {"pt", "https://www.pinterest.com/pin/45/"}
           ]
  end

  test "discover refuses what is of no known site", %{dir: dir} do
    for address <- ["https://example.invalid/", "file:///etc/passwd", "https://youtube.com.example.invalid/watch?v=aaaaaaaaaaa"] do
      {"", 1, error} = run(dir, ["discover", "url", address])
      assert error =~ "no known site"
    end
  end

  test "discover reads a list, and picks from an index", %{dir: dir} do
    File.write!(dir <> "/list", "# mine\n\nhttps://youtu.be/aaaaaaaaaaa\n")
    {out, 0, _} = run(dir, ["discover", "list", dir <> "/list"])
    assert [%{"source" => %{"kind" => "list"}}] = handoffs(out)

    File.write!(dir <> "/index.json", JSON.encode!([%{id: "x1", url: "https://youtu.be/bbbbbbbbbbb"}]))
    {out, 0, _} = run(dir, ["discover", "pick", dir <> "/index.json", "x1"])
    assert [%{"address" => "https://www.youtube.com/watch?v=bbbbbbbbbbb"}] = handoffs(out)
    {"", 1, error} = run(dir, ["discover", "pick", dir <> "/index.json", "none"])
    assert error =~ "no record with id none"
  end
end

defmodule RefusalTest do
  use Tools

  test "capture refuses a login site without a session, another site's address, and no limit", %{dir: dir} do
    file = dir <> "/handoff"
    write = fn site, address -> File.write!(file, JSON.encode!(%{kind: "xochipilli.url-handoff.v1", site: site, address: address})) end
    browser = [{"XOCHIPILLI_BROWSER", "true"}]
    write.("xt", "https://x.com/i/status/1")
    assert {"", 1, error} = run(dir, ["capture", file], browser)
    assert error =~ "needs a login"
    assert {"", 1, error} = run(dir, ["capture", file, "--session", "../x"], browser)
    assert error =~ "a name has"
    write.("yt", "https://example.invalid/")
    assert {"", 1, error} = run(dir, ["capture", file], browser)
    assert error =~ "not one of YouTube"
    write.("yt", "https://www.youtube.com/")
    assert {"", 1, error} = run(dir, ["capture", file, "--seconds", "0"], browser)
    assert error =~ "max_seconds"
  end
end

defmodule SessionTest do
  use Tools

  test "logout removes captures and leaves the session; forget removes the session", %{dir: dir} do
    capture = dir <> "/cache/xochipilli/captures/yt/1"
    profile = dir <> "/data/xochipilli/profiles/yt/main"
    Enum.each([capture, profile], &File.mkdir_p!/1)
    {_, 0, _} = run(dir, ["session", "logout", "yt"])
    refute File.exists?(capture)
    assert File.exists?(profile)
    assert {"yt/main\n", 0, _} = run(dir, ["session", "list"])
    {_, 0, _} = run(dir, ["session", "forget", "yt", "main"])
    refute File.exists?(profile)
  end
end

defmodule LaunchTest do
  use Tools

  test "the launchers pass a module's output, errors and status on apart", %{dir: dir} do
    module = dir <> "/module"
    File.write!(module, "#!/bin/sh\necho 出力; echo 警告 >&2; exit 3\n")
    File.chmod!(module, 0o755)

    for tool <- ["merge", "parser"] do
      assert {"出力\n", 3, "警告\n"} = run(dir, [tool, module, "a", "b"])
      assert {"", 127, error} = run(dir, [tool, "no-such-module", "a", "b"])
      assert error =~ "#{tool}: module not found"
    end
  end
end

defmodule CaptureTest do
  use Tools

  @browser Enum.find_value(
             [System.get_env("XOCHIPILLI_BROWSER") || "chromium", "google-chrome-stable"],
             &System.find_executable/1
           )

  if @browser do
    @tag timeout: 120_000
    test "a synthetic search page goes from handoff to gophertube's list", %{dir: dir} do
      video = fn id -> %{videoRenderer: %{videoId: id, title: %{runs: [%{text: "動画 " <> id}]}}} end
      data = JSON.encode!(%{contents: [video.("aaaaaaaaaaa"), video.("bbbbbbbbbbb")]})

      page = """
      <!DOCTYPE html><title>検索</title><script>var ytInitialData = #{data};</script><body><script>
      const add = () => { document.body.insertAdjacentHTML("beforeend", "<p class=item style='height:3000px'>x</p>") };
      add(); addEventListener("scroll", add);</script>
      """

      port = Server.start(%{"/results?q=x" => page, "/empty" => "<p>nothing"})
      File.mkdir_p!(dir <> "/sites")

      settings = %{
        site: "yt", name: "Synthetic", home: "http://127.0.0.1:#{port}/", hosts: ["127.0.0.1"], items: [], login: false,
        search: "http://127.0.0.1:#{port}/results?q={query}", item_selector: ".item",
        limits: %{max_seconds: 20, max_items: 50, max_scrolls: 0, wait_ms: 300}
      }

      File.write!(dir <> "/sites/yt.json", JSON.encode!(settings))
      env = [{"XOCHIPILLI_SITES", dir <> "/sites"}, {"XOCHIPILLI_BROWSER", @browser}]
      {out, 0, _} = run(dir, ["discover", "search", "yt", "x"], env)
      File.write!(dir <> "/handoff", out)

      capture = fn arguments ->
        {out, status, error} = run(dir, ["capture", dir <> "/handoff", "--headless" | arguments], env)
        assert status == 0, error
        saved = String.trim(out)
        {saved, JSON.decode!(File.read!(saved <> "/metadata.json"))}
      end

      {saved, metadata} = capture.([])
      assert %{"stopped_by" => "settled", "items" => 1, "title" => "検索", "session" => nil} = metadata
      {_, metadata} = capture.(["--scrolls", "2"])
      assert %{"stopped_by" => "settled", "scrolls" => 2} = metadata
      {_, metadata} = capture.(["--scrolls", "50", "--items", "3"])
      assert %{"stopped_by" => "items"} = metadata

      index = dir <> "/index.json"
      {_, 0, ""} = run(dir, ["parser", "html_index_yt", saved <> "/page.html", index])
      assert [%{"id" => "aaaaaaaaaaa", "text" => "動画 aaaaaaaaaaa"}, %{"id" => "bbbbbbbbbbb"}] = JSON.decode!(File.read!(index))
      {_, 0, _} = run(dir, ["viewer", index, dir <> "/list.jsonl"])
      assert [%{"title" => "動画 aaaaaaaaaaa"}, _] = handoffs(File.read!(dir <> "/list.jsonl"))

      File.write!(dir <> "/handoff", JSON.encode!(%{kind: "xochipilli.url-handoff.v1", site: "yt", address: "http://127.0.0.1:#{port}/empty"}))
      {_, metadata} = capture.(["--seconds", "2"])
      assert %{"stopped_by" => "seconds", "items" => 0} = metadata

      assert Path.wildcard(dir <> "/xochipilli-*") == []
    end
  else
    IO.puts("no browser found: capture is not tested")
  end
end
