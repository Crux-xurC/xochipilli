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

    for tool <- ["nd", "parser"] do
      assert {"出力\n", 3, "警告\n"} = run(dir, [tool, module, "a", "b"])
      assert {"", 127, error} = run(dir, [tool, "no-such-module", "a", "b"])
      assert error =~ "#{tool}: module not found"
    end
  end
end

defmodule OpenTest do
  use Tools

  setup %{dir: dir} do
    records = [
      %{id: "v1", url: "https://youtu.be/aaaaaaaaaaa?si=tracking"},
      %{id: "bad", url: "https://example.invalid/"},
      %{id: "file", url: "file:///etc/passwd"},
      %{id: "none"}
    ]

    File.write!(dir <> "/index.json", JSON.encode!(records))
    {:ok, index: dir <> "/index.json"}
  end

  # Stands in for xdg-open: notes what it is given, then does the rest.
  defp opener(dir, rest) do
    File.write!(dir <> "/opener", "#!/bin/sh\necho \"$#\" \"$@\" >> '#{dir}/opened'\n#{rest}\n")
    File.chmod!(dir <> "/opener", 0o755)
    [{"XOCHIPILLI_OPENER", dir <> "/opener"}]
  end

  test "open hands over the address of the one record chosen", %{dir: dir, index: index} do
    assert {"", 0, _} = run(dir, ["open", index, "v1"], opener(dir, "exit 0"))
    assert File.read!(dir <> "/opened") == "1 https://www.youtube.com/watch?v=aaaaaaaaaaa\n"
  end

  test "open refuses other addresses, unknown ids and more than one", %{dir: dir, index: index} do
    env = opener(dir, "exit 0")

    for {arguments, status, message} <- [
          {["bad"], 1, "no known site"}, {["file"], 1, "no known site"}, {["none"], 1, "no known site"},
          {["absent"], 1, "no record with id absent"}, {["v1", "bad"], 2, "usage"}
        ] do
      assert {"", ^status, error} = run(dir, ["open", index | arguments], env)
      assert error =~ message
    end

    refute File.exists?(dir <> "/opened")
  end

  test "open tells of an opener that fails or is missing", %{dir: dir, index: index} do
    assert {"", 1, error} = run(dir, ["open", index, "v1"], opener(dir, "exit 3"))
    assert error =~ "ended with 3"
    assert {"", 1, error} = run(dir, ["open", index, "v1"], [{"XOCHIPILLI_OPENER", "no-such-opener"}])
    assert error =~ "not found"
  end

  test "open does not wait for the browser to end, nor end it", %{dir: dir, index: index} do
    env = opener(dir, "sleep 6; echo alive >> '#{dir}/opened'")
    assert {"", 0, _} = run(dir, ["open", index, "v1"], env)
    refute File.read!(dir <> "/opened") =~ "alive"
    Process.sleep(6000)
    assert File.read!(dir <> "/opened") =~ "alive"
  end
end

defmodule SearchTest do
  use Tools

  test "search goes from words to records in one step, and keeps the page", %{dir: dir} do
    data = JSON.encode!(%{contents: [%{videoRenderer: %{videoId: "aaaaaaaaaaa", title: %{simpleText: "動画"}}}]})
    page = "<script>var ytInitialData = #{data};</script>"
    port = Server.start(%{"/results?q=" <> URI.encode_www_form("猫 a&b") => page})
    site = fn more -> JSON.encode!(Map.merge(%{site: "yt", name: "Synthetic", search: "http://127.0.0.1:#{port}/results?q={query}", limits: %{max_seconds: 5, max_items: 1, max_scrolls: 0, wait_ms: 100}}, more)) end
    File.mkdir_p!(dir <> "/sites")
    File.write!(dir <> "/sites/yt.json", site.(%{search_parser: "html_index_yt"}))
    File.write!(dir <> "/sites/xt.json", site.(%{}))
    env = [{"XOCHIPILLI_SITES", dir <> "/sites"}]

    {out, 0, _} = run(dir, ["search", "yt", "猫", "a&b"], env)
    assert [%{"id" => "aaaaaaaaaaa", "text" => "動画"}] = JSON.decode!(out)
    [saved] = Path.wildcard(dir <> "/cache/xochipilli/captures/yt/*")
    assert File.read!(saved <> "/page.html") == page
    assert %{"query" => "猫 a&b"} = JSON.decode!(File.read!(saved <> "/metadata.json"))

    assert {"", 1, error} = run(dir, ["search", "yt", "other"], env)
    assert error =~ "answered 404"
    assert {"", 1, error} = run(dir, ["search", "xt", "x"], env)
    assert error =~ "no search in one step"
  end
end

defmodule GuideTest do
  use Tools

  @moduletag timeout: 30_000
  @guide Path.expand("../bin/xochipilli", __DIR__)

  setup %{dir: dir} do
    video = fn id, title, length, author ->
      %{videoRenderer: %{videoId: id, title: %{simpleText: title}, lengthText: %{simpleText: length}, ownerText: %{simpleText: author}}}
    end

    next = %{continuationItemRenderer: %{continuationEndpoint: %{continuationCommand: %{request: "CONTINUATION_REQUEST_TYPE_SEARCH", token: "t"}}}}
    first = %{contents: [video.("aaaaaaaaaaa", "猫", "5:00", "Alice"), video.("bbbbbbbbbbb", "猫 切り抜き", "5:00", "Bob"), next]}
    second = %{contents: [video.("bbbbbbbbbbb", "again", "5:00", "Bob"), video.("ccccccccccc", "長い猫", "50:00", "Alice"), video.("ddddddddddd", "猫", "5:00", "Carol")]}
    page = ~s|<script>ytcfg.set({"INNERTUBE_CONTEXT":{"client":{"clientName":"WEB"}}});var ytInitialData = #{JSON.encode!(first)};</script>|
    port = Server.start(%{"/results?q=" <> URI.encode_www_form("猫 -犬") => page, "/youtubei/v1/search" => JSON.encode!(second)})
    File.mkdir_p!(dir <> "/sites")

    File.write!(dir <> "/sites/yt.json", JSON.encode!(%{
      site: "yt", name: "Synthetic", search_parser: "html_index_yt", search: "http://127.0.0.1:#{port}/results?q={query}",
      limits: %{max_seconds: 5, max_items: 1, max_scrolls: 0, wait_ms: 100}
    }))

    File.mkdir_p!(dir <> "/bin")
    File.write!(dir <> "/bin/fzf", "#!/bin/sh\ncat > '#{dir}/viewed'\n")
    File.chmod!(dir <> "/bin/fzf", 0o755)
    {:ok, env: [{"XOCHIPILLI_SITES", dir <> "/sites"}, {"PATH", dir <> "/bin:" <> System.get_env("PATH")}]}
  end

  defp guide(dir, env, answers) do
    File.write!(dir <> "/answers", Enum.map(answers, &(&1 <> "\n")))
    places = for {name, place} <- [{"XDG_CONFIG_HOME", "config"}, {"XDG_DATA_HOME", "data"}, {"XDG_CACHE_HOME", "cache"}], do: {name, dir <> "/" <> place}
    System.cmd("bash", ["-c", ~s(bash "$0" guide < "$1" 2>&1), @guide, dir <> "/answers"], env: places ++ env)
  end

  test "search asks for more until there are enough", %{dir: dir, env: env} do
    ids = fn arguments ->
      {out, 0, _} = run(dir, ["search" | arguments], env)
      Enum.map(JSON.decode!(out), &String.first(&1["id"]))
    end

    assert ids.(["yt", "猫", "-犬"]) == ["a", "b"]
    assert ids.(["--max", "1", "yt", "猫 -犬"]) == ["a"]
    assert ids.(["--max", "3", "yt", "猫 -犬"]) == ["a", "b", "c"]
    assert ids.(["--max", "100", "yt", "猫 -犬"]) == ["a", "b", "c", "d"]
    assert {"", 1, error} = run(dir, ["search", "--max", "101", "yt", "x"], env)
    assert error =~ "from 1 to 100"
  end

  test "the guide asks, narrows down step by step, and views; clean removes what is left", %{dir: dir, env: env} do
    nd = dir <> "/config/xochipilli/nd"
    {_, 0, _} = run(dir, ["nd", "--add", "ng-word-list", "切り抜き", "本家だけ"])
    # A wrong site, number and program are asked for again; ng-name's list is empty, and left so.
    {out, 0} = guide(dir, env, ["9", "", "0", "100", "猫 -犬", "time-limit", "30", "none", "ng-name", "", "ng-word", "", "y"])
    assert out =~ "ng-name-list is empty"
    refute File.exists?(nd <> "/lists/ng-name-list.json")
    assert out =~ "ng-word: removed by 切り抜き (本家だけ): 猫 切り抜き [Bob]"
    assert File.read!(dir <> "/viewed") == "猫  [5:00 / Alice]\n猫  [5:00 / Carol]\n"

    File.rm!(dir <> "/viewed")
    {out, 0} = guide(dir, env, ["1", "4", "猫 -犬", "ng-name", "carol", "", "", "n"])
    assert out =~ "kept 3 of 4"
    refute File.exists?(dir <> "/viewed")

    left = dir <> "/cache/xochipilli/captures"
    assert length(Path.wildcard(left <> "/yt/*/short-*.json")) == 3
    File.mkdir_p!(dir <> "/data/xochipilli/profiles/xt/main")
    {out, 0} = System.cmd("sh", ["-c", ~s(echo n | bash "$0" clean), @guide], env: [{"XDG_CACHE_HOME", dir <> "/cache"}])
    assert out =~ "left as they are"
    assert File.exists?(left)
    {_, 0, _} = run(dir, ["clean", "--yes"])
    refute File.exists?(left)
    assert File.exists?(dir <> "/data/xochipilli/profiles/xt/main") and File.exists?(nd <> "/lists/ng-word-list.json")
  end
end

defmodule CatalogTest do
  use Tools

  test "a program is offered by a file in a catalog, the user's own among them", %{dir: dir} do
    catalog = dir <> "/config/xochipilli/nd/catalog"
    File.mkdir_p!(catalog)
    File.write!(catalog <> "/mine.json", JSON.encode!(%{name: "mine", program: "./mine", about: "a\tb"}))
    File.write!(catalog <> "/time-limit.json", JSON.encode!(%{name: "short", program: "time-limit"}))
    {out, 0, _} = run(dir, ["nd", "--list"])
    names = out |> String.split("\n", trim: true) |> Enum.map(&hd(String.split(&1, "\t")))
    assert "mine" in names and "short" in names and "ng-word" in names
    refute "time-limit" in names
    {out, 0, _} = run(dir, ["nd", "--menu"])
    assert out =~ "mine\x1fa b\x1f#{catalog}/mine\x1fnone\n"

    File.write!(catalog <> "/bad.json", "{}")
    assert {"", 1, error} = run(dir, ["nd", "--list"])
    assert error =~ "bad.json"
  end

  test "an entry is added to a list once, with its reason", %{dir: dir} do
    for arguments <- [["猫 \"x\"", "why"], ["b"], ["b", "again"]], do: {_, 0, _} = run(dir, ["nd", "--add", "my-list" | arguments])
    list = File.read!(dir <> "/config/xochipilli/nd/lists/my-list.json")
    assert JSON.decode!(list) == [%{"match" => "猫 \"x\"", "reason" => "why"}, %{"match" => "b"}]
    assert {"", 1, _} = run(dir, ["nd", "--add", "../x", "a"])
  end
end

defmodule ViewTest do
  use Tools

  # fzf, mpv, curl, chafa and the opener are stood in for; fzf runs what it is given for the rows wanted.
  test "view plays what its site can play, opens the rest, and gets only pictures looked at", %{dir: dir} do
    program = fn name, body ->
      File.write!(dir <> "/bin/" <> name, "#!/bin/sh\n" <> body <> "\n")
      File.chmod!(dir <> "/bin/" <> name, 0o755)
    end

    File.mkdir_p!(dir <> "/bin")
    for name <- ~w(mpv curl chafa opener), do: program.(name, ~s(echo "#{name} $*" >> "$LOG"))

    program.("curl", ~S"""
    echo "curl $*" >> "$LOG"
    while [ "$1" != -o ]; do shift; done; echo x > "$2"
    """)

    program.("fzf", ~S"""
    cat > "$LOG.rows"
    for wanted in "$@"; do case "$wanted" in
      --preview=*) preview=${wanted#--preview=} ;;
      --bind=enter:execute:*) enter=${wanted#--bind=enter:execute:} ;;
      --bind=ctrl-o:execute:*) browser=${wanted#--bind=ctrl-o:execute:} ;;
    esac; done
    at() { eval "$(echo "$1" | sed "s/{n}/$2/")" </dev/null; }
    at "$preview" 0; at "$preview" 0; at "$enter" 0; at "$browser" 0; at "$enter" 1; at "$enter" 2; at "$enter" ""
    echo "$XOCHIPILLI_VIEW_DIR" > "$LOG.dir"
    exit 130
    """)

    File.write!(dir <> "/index.json", JSON.encode!([
      %{site: "yt", url: "https://www.youtube.com/watch?v=a", text: "一", media: [%{url: "https://example.invalid/1.jpg"}]},
      %{site: "xt", url: "https://x.com/i/status/1", text: "二", media: [%{url: "https://example.invalid/2.jpg"}]},
      %{site: "yt", url: "https://example.invalid/", text: "三"}
    ]))

    log = dir <> "/log"
    env = [{"PATH", dir <> "/bin:" <> System.get_env("PATH")}, {"LOG", log}, {"XOCHIPILLI_OPENER", dir <> "/bin/opener"}, {"XDG_CONFIG_HOME", dir <> "/config"}]
    {out, status} = System.cmd("bash", [Path.expand("../bin/xochipilli", __DIR__), "view", dir <> "/index.json"], env: env, stderr_to_stdout: true)
    assert status == 0, out
    assert out =~ "no known site has this address"
    assert File.read!(log <> ".rows") == "一\n二\n三\n"

    assert [curl, chafa, chafa, mpv, "opener https://www.youtube.com/watch?v=a", "opener https://x.com/i/status/1"] =
             String.split(File.read!(log), "\n", trim: true)

    assert curl =~ "--url https://example.invalid/1.jpg"
    assert chafa =~ "chafa --size="
    assert mpv =~ ~r/^mpv .*--ytdl-format=.* -- https:\/\/www.youtube.com\/watch\?v=a$/
    refute File.exists?(String.trim(File.read!(log <> ".dir")))
  end
end

defmodule TimeLimitTest do
  use Tools

  test "time-limit removes long videos and keeps those without a length", %{dir: dir} do
    records = for {id, length} <- [a: "12:00", b: "30:00", c: "1:02:03", d: nil], do: %{id: id, duration_text: length}
    File.write!(dir <> "/index.json", JSON.encode!(records))

    for {arguments, kept} <- [{[], ["a", "d"]}, {["31"], ["a", "b", "d"]}] do
      {"", 0, error} = run(dir, ["nd", "time-limit", dir <> "/index.json", dir <> "/out.json" | arguments])
      assert error =~ "1 of them without a length"
      assert Enum.map(JSON.decode!(File.read!(dir <> "/out.json")), & &1["id"]) == kept
    end
  end

  test "any number of nd steps, or none, stand between the parser's records and what reads them", %{dir: dir} do
    index = dir <> "/index.json"

    records =
      for {id, length} <- [aaaaaaaaaaa: "50:00", bbbbbbbbbbb: "25:00", ccccccccccc: "5:00"] do
        %{"schema" => "xochipilli.index.v1", "site" => "yt", "id" => "#{id}", "url" => "https://youtu.be/#{id}",
          "text" => "動画", "duration_text" => length, "unknown" => %{"kept" => [1, nil]}}
      end

    File.write!(index, JSON.encode!(records))
    {"", 0, _} = run(dir, ["nd", "time-limit", index, dir <> "/1.json", "40"])
    {"", 0, _} = run(dir, ["nd", "time-limit", dir <> "/1.json", dir <> "/2.json", "10"])

    for {file, left} <- [{index, records}, {dir <> "/1.json", tl(records)}, {dir <> "/2.json", tl(tl(records))}] do
      assert JSON.decode!(File.read!(file)) == left
      assert {_, 0, _} = run(dir, ["discover", "pick", file, "ccccccccccc"])
    end

    File.write!(dir <> "/bad.json", "{}")
    assert {"", 2, _} = run(dir, ["nd", "time-limit", dir <> "/bad.json", dir <> "/none.json"])
    refute File.exists?(dir <> "/none.json")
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
    test "a synthetic search page goes from handoff to records", %{dir: dir} do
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

      File.write!(dir <> "/handoff", JSON.encode!(%{kind: "xochipilli.url-handoff.v1", site: "yt", address: "http://127.0.0.1:#{port}/empty"}))
      {_, metadata} = capture.(["--seconds", "2"])
      assert %{"stopped_by" => "seconds", "items" => 0} = metadata

      assert Path.wildcard(dir <> "/xochipilli-*") == []
    end
  else
    IO.puts("no browser found: capture is not tested")
  end
end
