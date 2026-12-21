# Workflow

The workflow is a human-readable sequence for use with witness. It is deliberately
not a scheduler or an unattended browser controller.

1. Select or open a named browser session and confirm that the intended account and
   context are active. Login is completed by the user in the browser.
2. Run site-specific discovery from a search result, bookmark, or personal list, then
   inspect the generated URL handoff.
3. Choose or edit the URL handoff. The user decides which candidate is allowed to
   proceed.
4. Acquire a bounded page snapshot from the selected URL. The user decides when the content window is
   sufficient; the workflow should not keep adding content indefinitely.
5. Inspect the artifact and run the site parser selected by the suffix (`yt`, `xt`, or
   `pt`).
6. Review the JSON and conditions before choosing an external merge module. A module
   may be used to hide an NG username, filter words, classify records, or perform a
   separately documented transformation.
7. Review the generated JSON and choose a viewer. The viewer is for reading and for
   explicit hand-offs such as opening a link or saving an image.
8. Record the next human action in witness. A page refresh may be a documented script
   target, but invoking it remains a user decision.

When the session is finished, `logout` removes Xochipilli-owned transient cache. It
does not imply deletion of the user's ordinary browser profile.

The corresponding skeleton is [`../workflows/work_xochipilli.json`](../workflows/work_xochipilli.json).
If an implementation needs to reorder these steps, add an exception, or make a step
automatic, update `documents/scope.md` and `documents/decisions.md` first.
