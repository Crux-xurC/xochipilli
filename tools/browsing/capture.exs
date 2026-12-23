#!/usr/bin/env elixir
Code.require_file("../lib/common.exs", __DIR__)

defmodule Xochipilli.DevTools do
  @moduledoc "A browser started for one capture, spoken to over a pipe: no port is opened that others could reach."

  defstruct [:port, :pid]

  def start(browser, profile, headless) do
    args =
      ["--remote-debugging-pipe", "--user-data-dir=#{profile}", "--no-first-run", "--no-default-browser-check"] ++
        if(headless, do: ["--headless=new"], else: []) ++ ["about:blank"]

    # The browser reads commands on fd 3 and answers on fd 4: our two ends of the pipe.
    script = ~s(exec "$@" 3<&0 4>&1 </dev/null >/dev/null 2>&1)

    port =
      Port.open({:spawn_executable, "/bin/sh"}, [:binary, :exit_status, args: ["-c", script, "sh", browser | args]])

    pid =
      case Port.info(port, :os_pid) do
        {:os_pid, pid} -> pid
        nil -> nil
      end

    Process.put(:buffer, "")
    %__MODULE__{port: port, pid: pid}
  end

  # Sends a command and waits for its answer; events between are dropped.
  def call(browser, method, params, session, deadline) do
    id = Process.get(:id, 0) + 1
    Process.put(:id, id)
    message = %{id: id, method: method, params: params}
    message = if session, do: Map.put(message, :sessionId, session), else: message
    Port.command(browser.port, [JSON.encode!(message), 0])
    answer(browser, id, deadline)
  end

  defp answer(browser, id, deadline) do
    case String.split(Process.get(:buffer), <<0>>, parts: 2) do
      [text, rest] ->
        Process.put(:buffer, rest)

        case JSON.decode!(text) do
          %{"id" => ^id, "result" => result} -> {:ok, result}
          %{"id" => ^id, "error" => error} -> {:error, error["message"]}
          _ -> answer(browser, id, deadline)
        end

      [_] ->
        port = browser.port

        receive do
          {^port, {:data, data}} ->
            Process.put(:buffer, Process.get(:buffer) <> data)
            answer(browser, id, deadline)

          {^port, {:exit_status, _}} ->
            throw({:fail, "the browser ended early (is the session's window still open?)"})
        after
          max(deadline - now(), 0) -> {:error, :timeout}
        end
    end
  end

  def stop(browser) do
    port = browser.port

    if Port.info(port) do
      Port.command(port, [JSON.encode!(%{id: 0, method: "Browser.close"}), 0])
      wait_exit(browser, now() + 5000)
    end
  end

  defp wait_exit(%{port: port} = browser, deadline) do
    receive do
      {^port, {:exit_status, _}} -> :ok
      {^port, {:data, _}} -> wait_exit(browser, deadline)
    after
      max(deadline - now(), 0) ->
        # The process started above, and only it.
        if browser.pid, do: System.cmd("kill", ["#{browser.pid}"], stderr_to_stdout: true)
        :killed
    end
  end

  def now, do: System.monotonic_time(:millisecond)
end

defmodule Xochipilli.Capture do
  @moduledoc "Opens the one address of a handoff and saves its HTML when the first limit is reached."

  import Xochipilli.Common
  alias Xochipilli.DevTools

  @usage """
  capture HANDOFF_FILE [--pick N] [--session NAME] [--out DIR] [--manual] [--headless]
                 [--seconds N] [--items N] [--scrolls N]

    --pick N     the Nth line of the file (needed when it has more than one)
    --session    the browser session to use; without one, a profile thrown away afterwards
    --manual     you scroll; Enter ends it, and so do the time and item limits\
  """

  @options [
    pick: :integer, session: :string, out: :string, manual: :boolean, headless: :boolean,
    seconds: :integer, items: :integer, scrolls: :integer
  ]

  def main(argv) do
    {opts, file} =
      case OptionParser.parse(argv, strict: @options) do
        {opts, [file], []} -> {opts, file}
        _ -> throw({:usage, @usage})
      end

    handoff = handoff!(file, opts[:pick])
    settings = site!(handoff["site"])

    host_of(handoff["address"]) in settings["hosts"] ||
      throw({:fail, "the address is not one of #{settings["name"]}: #{inspect(handoff["address"])}"})

    limits =
      for {option, key} <- [seconds: "max_seconds", items: "max_items", scrolls: "max_scrolls"],
          opts[option] != nil,
          into: settings["limits"],
          do: {key, opts[option]}

    check_limits!(limits)
    browser = browser!()
    session = opts[:session] || settings["session"]
    {profile, thrown_away} = profile(settings, session)

    try do
      page = with_browser(browser, profile, opts, &read(&1, handoff["address"], settings, limits, opts))
      save(page, handoff, session, opts[:out])
    after
      if thrown_away, do: File.rm_rf(profile)
    end
  end

  defp handoff!(file, pick) do
    lines = file |> read!() |> String.split("\n") |> Enum.reject(&(String.trim(&1) == ""))

    line =
      case {lines, pick} do
        {[], _} -> throw({:fail, "no handoff in #{file}"})
        {[line], nil} -> line
        {_, nil} -> throw({:fail, "#{file} has #{length(lines)} handoffs; choose one with --pick N"})
        {_, n} when n >= 1 and n <= length(lines) -> Enum.at(lines, n - 1)
        _ -> throw({:fail, "#{file} has #{length(lines)} handoffs"})
      end

    case decode!(line, file) do
      %{"kind" => "xochipilli.url-handoff.v1", "site" => site, "address" => _} = handoff when is_binary(site) -> handoff
      _ -> throw({:fail, "not a xochipilli.url-handoff.v1: #{line}"})
    end
  end

  defp profile(settings, nil) do
    settings["login"] &&
      throw({:fail, "#{settings["name"]} needs a login: session login #{settings["site"]}, then --session main"})

    dir = Path.join(System.tmp_dir!(), "xochipilli-" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower))
    File.mkdir!(dir)
    File.chmod!(dir, 0o700)
    {dir, true}
  end

  defp profile(settings, session) do
    dir = profile_dir(settings["site"], session)
    File.dir?(dir) || throw({:fail, "no session #{settings["site"]}/#{session}; make it with: session login"})
    {dir, false}
  end

  defp with_browser(path, profile, opts, fun) do
    browser = DevTools.start(path, profile, opts[:headless])

    try do
      fun.(browser)
    after
      DevTools.stop(browser)
    end
  end

  defp read(browser, address, settings, limits, opts) do
    start = DevTools.now() + 20_000
    {:ok, %{"targetInfos" => targets}} = must(DevTools.call(browser, "Target.getTargets", %{}, nil, start))
    target = Enum.find(targets, &(&1["type"] == "page")) || throw({:fail, "the browser has no page"})
    params = %{targetId: target["targetId"], flatten: true}
    {:ok, %{"sessionId" => tab}} = must(DevTools.call(browser, "Target.attachToTarget", params, nil, start))

    deadline = DevTools.now() + limits["max_seconds"] * 1000

    case DevTools.call(browser, "Page.navigate", %{url: address}, tab, deadline) do
      {:ok, %{"errorText" => text}} when text != "" -> throw({:fail, "cannot open #{address}: #{text}"})
      {:ok, _} -> :ok
      {:error, reason} -> throw({:fail, "cannot open #{address}: #{reason}"})
    end

    if opts[:manual], do: listen_for_enter()

    look = """
    ({ items: document.querySelectorAll(#{JSON.encode!(settings["item_selector"])}).length,
       ready: document.readyState === "complete" })
    """

    state = %{items: 0, scrolls: 0, deadline: deadline, manual: opts[:manual]}
    {reason, state} = watch(browser, tab, look, limits, state)

    # Past the time limit nothing more is loaded; this only reads what is there.
    whole = """
    ({ html: (document.doctype ? "<!DOCTYPE html>\\n" : "") + document.documentElement.outerHTML,
       url: location.href, title: document.title })
    """

    case evaluate(browser, tab, whole, DevTools.now() + 20_000) do
      {:ok, page} -> Map.merge(page, %{"stopped_by" => reason, "items" => state.items, "scrolls" => state.scrolls})
      {:error, reason} -> throw({:fail, "cannot read the page: #{reason}"})
    end
  end

  defp must({:ok, _} = ok), do: ok
  defp must({:error, reason}), do: throw({:fail, "the browser did not answer: #{reason}"})

  defp listen_for_enter do
    me = self()
    IO.puts(:stderr, "capture: scroll as far as you want, then press Enter here")
    spawn(fn -> if is_binary(IO.gets("")), do: send(me, :enter) end)
  end

  # Looks every wait_ms until the first of the limits is reached.
  defp watch(browser, tab, look, limits, state) do
    wait = min(limits["wait_ms"], max(state.deadline - DevTools.now(), 0))

    receive do
      :enter -> {"user", state}
    after
      wait ->
        seen =
          case evaluate(browser, tab, look, state.deadline) do
            {:ok, seen} -> seen
            # A page in the middle of loading has nothing to say yet.
            {:error, _} -> %{"items" => 0, "ready" => false}
          end

        next = %{state | items: seen["items"]}

        cond do
          seen["items"] >= limits["max_items"] ->
            {"items", next}

          DevTools.now() >= state.deadline ->
            {"seconds", %{state | items: max(state.items, seen["items"])}}

          state.manual || seen["items"] == 0 || not seen["ready"] ->
            watch(browser, tab, look, limits, next)

          state.scrolls < limits["max_scrolls"] ->
            evaluate(browser, tab, "window.scrollTo(0, document.documentElement.scrollHeight)", state.deadline)
            watch(browser, tab, look, limits, %{next | scrolls: state.scrolls + 1})

          seen["items"] == state.items ->
            {"settled", next}

          true ->
            watch(browser, tab, look, limits, next)
        end
    end
  end

  defp evaluate(browser, tab, expression, deadline) do
    case DevTools.call(browser, "Runtime.evaluate", %{expression: expression, returnByValue: true}, tab, deadline) do
      {:ok, %{"exceptionDetails" => details}} -> {:error, details["text"]}
      {:ok, %{"result" => result}} -> {:ok, result["value"]}
      {:error, reason} -> {:error, reason}
    end
  end

  defp save(page, handoff, session, out) do
    site = handoff["site"]
    at = DateTime.utc_now()
    dir = out || Path.join(captures_dir(site), Calendar.strftime(at, "%Y%m%dT%H%M%S.%fZ"))
    file = Path.join(dir, "page.html")
    File.exists?(file) && throw({:fail, "#{file} is there already"})
    File.mkdir_p!(dir)
    File.chmod!(dir, 0o700)
    File.write!(file, page["html"])

    metadata = %{
      site: site,
      address: handoff["address"],
      final_url: page["url"],
      title: page["title"],
      captured_at: DateTime.to_iso8601(at),
      session: session,
      stopped_by: page["stopped_by"],
      items: page["items"],
      scrolls: page["scrolls"]
    }

    File.write!(Path.join(dir, "metadata.json"), JSON.encode!(metadata) <> "\n")

    host_of(page["url"]) in site!(site)["hosts"] ||
      IO.puts(:stderr, "capture: the page led to another site (a login or consent page?): #{page["url"]}")

    page["items"] == 0 && IO.puts(:stderr, "capture: no items were seen in the page")
    IO.puts(:stderr, "capture: #{page["items"]} items, stopped by: #{page["stopped_by"]}")
    IO.puts(dir)
  end
end

Xochipilli.Common.run("capture", fn -> Xochipilli.Capture.main(System.argv()) end)
