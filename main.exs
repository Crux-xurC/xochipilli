#!/usr/bin/env elixir

tools = %{
  "session" => "browsing/session.exs",
  "discover" => "browsing/discover.exs",
  "capture" => "browsing/capture.exs",
  "parser" => "parser/parser.exs",
  "nd" => "nd_tools/nd.exs",
  "viewer" => "viewer/gophertube_list.exs",
  "open" => "viewer/open.exs"
}

with [name | rest] <- System.argv(), {:ok, script} <- Map.fetch(tools, name) do
  System.argv(rest)
  Code.require_file(Path.join("tools", script), __DIR__)
else
  _ ->
    IO.puts(:stderr, """
    usage: xochipilli TOOL [ARGUMENT ...]

      session    a browser session of its own: login, list, logout, forget
      discover   make URL handoffs: search, url, list, pick
      capture    save the HTML of one handoff, within limits
      parser     MODULE PAGE_HTML OUTPUT_JSON       (html_index_yt)
      nd         MODULE INPUT_JSON OUTPUT_JSON ...  (narrow down: time-limit; any number, or none)
      viewer     INDEX_JSON OUTPUT_JSONL            (for gophertube --list)
      open       INDEX_JSON ID                      (one record, in your ordinary browser)

    Each step is yours to run; documents/workflow.md has the order.\
    """)

    System.halt(2)
end
