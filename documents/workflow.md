# Workflow

The workflow is a human-readable sequence for use with witness. It is deliberately
not a scheduler or an unattended browser controller.

1. Search: `search SITE WORD...` gives the records. For a page that needs a login or is not a
   search, take the longer way of steps 2 to 5 instead.
2. Open a session if the site needs a login (`session login SITE`) and log in there, in
   the browser. Close the window: a profile is used by one browser at a time.
3. Make a URL handoff with `discover` (`search`, `url`, or `list`), read it, and edit it
   if needed.
4. `capture` the handoff. It ends at the first limit reached; with `--manual` the user
   scrolls and decides when it is enough.
5. Run the site's parser on the saved `page.html`. If the items' own pages are wanted,
   choose them with `discover pick` and go back to step 4.
6. Look at the JSON and narrow it down with `nd`, if wanted: by length, author, word,
   or a program of your own ([`nd-programs.md`](nd-programs.md)). The output has the shape of
   the input, so the step can be repeated on its own output or skipped.
7. `view` the records. Pictures are fetched only now. Enter plays or opens, Ctrl-O opens in
   your ordinary browser, where you are logged in and can like, save, or reply.
8. Return to step 1 or finish. `session logout SITE` removes the site's captures. The
   login stays until `session forget SITE NAME`; the user's ordinary browser profile is
   never touched.

`xochipilli` alone asks for steps 1, 6, and 7 in turn. `xochipilli clean` removes what all
searches and captures left.

The same by hand, on YouTube:

```text
xochipilli search --max 50 yt aurora timelapse > index.json
xochipilli nd time-limit index.json short.json 20    # optional: only videos under 20 minutes
xochipilli view short.json                           # or index.json, without the filter
```

The longer way, for a page of any kind:

```text
xochipilli discover url ADDRESS > page.jsonl
xochipilli capture page.jsonl                        # prints the directory it saved to
xochipilli parser html_index_yt DIRECTORY/page.html index.json
xochipilli discover pick index.json VIDEO_ID > chosen.jsonl    # an item's own page
```

Record each step's outcome in witness. A page refresh may be a documented script target,
but invoking it remains a user decision.

The corresponding skeleton is [`../workflows/work_xochipilli.json`](../workflows/work_xochipilli.json);
its step numbers are the ones above.
If an implementation needs to reorder these steps, add an exception, or make a step
automatic, update `documents/scope.md` and `documents/decisions.md` first.
