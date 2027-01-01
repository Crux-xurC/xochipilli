# Design record

This directory is the working record for Xochipilli. It is intentionally small and
is part of the implementation, not a retrospective project diary.

- [`scope.md`](scope.md) states what the project promises, what it does not promise,
  and what remains planned.
- [`decisions.md`](decisions.md) records the selected approach and why alternatives
  were withdrawn. Each decision has one home and a stable `D-...` name.
- [`protocol.md`](protocol.md) describes the data boundaries between the tools.
- [`nd-programs.md`](nd-programs.md) is the guide to writing and sharing programs that narrow
  records down.
- [`workflow.md`](workflow.md) describes how a person uses the tools with witness.

When implementation and documents disagree, update the relevant decision before
silently changing the code. A later change should explain both the new choice and
why the previous choice was no longer sufficient.
