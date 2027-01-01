#!/usr/bin/env elixir

tools = %{
  "search" => "browsing/search.exs",
  "session" => "browsing/session.exs",
  "discover" => "browsing/discover.exs",
  "capture" => "browsing/capture.exs",
  "parser" => "parser/parser.exs",
  "nd" => "nd_tools/nd.exs",
  "open" => "viewer/open.exs"
}

if match?(["view" | _], System.argv()) do
  IO.puts(:stderr, "view: it needs the terminal to itself; run it as bin/xochipilli view INDEX_JSON")
  System.halt(2)
end

with [name | rest] <- System.argv(), {:ok, script} <- Map.fetch(tools, name) do
  System.argv(rest)
  Code.require_file(Path.join("tools", script), __DIR__)
else
  _ ->
    IO.puts(:stderr, """
    usage: xochipilli TOOL [ARGUMENT ...]

      search     SITE WORD... > INDEX_JSON          (yt: one request, no browser)
      nd         MODULE INPUT_JSON OUTPUT_JSON ...  (narrow down: time-limit; any number, or none)
      view       INDEX_JSON                         (list with pictures: play, or open in your browser)
      open       INDEX_JSON ID                      (one record, in your ordinary browser)

    For pages a search in one step does not reach:

      session    a browser session of its own: login, list, logout, forget
      discover   make URL handoffs: search, url, list, pick
      capture    save the HTML of one handoff, within limits
      parser     MODULE PAGE_HTML OUTPUT_JSON       (html_index_yt)

    Each step is yours to run; documents/workflow.md has the order.\
    """)

    System.halt(2)
end
