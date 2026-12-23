# Workflow

The workflow is a human-readable sequence for use with witness. It is deliberately
not a scheduler or an unattended browser controller.

1. Open a session if the site needs a login (`session login SITE`) and log in there, in
   the browser. Close the window: a profile is used by one browser at a time.
2. Make a URL handoff with `discover` (`search`, `url`, or `list`), read it, and edit it
   if needed.
3. `capture` the handoff. It ends at the first limit reached; with `--manual` the user
   scrolls and decides when it is enough.
4. Run the site's parser on the saved `page.html`.
5. Look at the records. If the items' own pages are wanted, choose them with
   `discover pick` and go back to step 3; a list may be all that is needed.
6. Review the JSON and conditions before choosing an external merge module. A module
   may be used to hide an NG username, filter words, classify records, or perform a
   separately documented transformation. This step may be skipped.
7. Choose a viewer. The viewer is for reading and for explicit hand-offs such as opening
   a link or saving an image.
8. Return to step 2 or finish. `session logout SITE` removes the site's captures. The
   login stays until `session forget SITE NAME`; the user's ordinary browser profile is
   never touched.

For example, on YouTube, which needs no login:

```text
xochipilli discover search yt aurora timelapse > search.jsonl
xochipilli capture search.jsonl                      # prints the directory it saved to
xochipilli parser html_index_yt DIRECTORY/page.html index.json
xochipilli viewer index.json videos.jsonl
gophertube --list videos.jsonl
xochipilli discover pick index.json VIDEO_ID > chosen.jsonl    # the second round
```

Record each step's outcome in witness. A page refresh may be a documented script target,
but invoking it remains a user decision.

The corresponding skeleton is [`../workflows/work_xochipilli.json`](../workflows/work_xochipilli.json);
its step numbers are the ones above.
If an implementation needs to reorder these steps, add an exception, or make a step
automatic, update `documents/scope.md` and `documents/decisions.md` first.
