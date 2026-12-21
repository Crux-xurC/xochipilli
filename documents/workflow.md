# Workflow

The workflow is a human-readable sequence for use with witness. It is deliberately
not a scheduler or an unattended browser controller.

1. Select a bookmark or page in the user's browser and confirm that the intended
   account and context are active.
2. Acquire a bounded page snapshot. The user decides when the content window is
   sufficient; the workflow should not keep adding content indefinitely.
3. Inspect the artifact and run the site parser selected by the suffix (`yt`, `xt`, or
   `pt`).
4. Review the JSON and conditions before choosing an external merge module. A module
   may be used to hide an NG username, filter words, classify records, or perform a
   separately documented transformation.
5. Review the generated JSON and choose a viewer. The viewer is for reading and for
   explicit hand-offs such as opening a link or saving an image.
6. Record the next human action in witness. A page refresh may be a documented script
   target, but invoking it remains a user decision.

The corresponding skeleton is [`../workflows/work_xochipilli.json`](../workflows/work_xochipilli.json).
If an implementation needs to reorder these steps, add an exception, or make a step
automatic, update `documents/scope.md` and `documents/decisions.md` first.
