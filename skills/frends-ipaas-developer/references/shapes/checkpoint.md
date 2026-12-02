# Checkpoint shape

**Category:** shape (long-running) · **Baseline:** Frends 6.2

## Purpose
Stores the state of the Process into the Agent database and optionally **pauses (dehydrates)** it
until resumed later. Also useful purely as a backup/retry point: even when set to continue
immediately, the state is saved so the path can be retried after an error.

A paused run resumes on the Agent that started it. Under a high availability setup it cannot move
to another Agent, so a run paused on Agent A waits for Agent A to come back (docs). Resuming is
not possible while that Agent is down.

## Fields / configuration
- **Correlation ID** — string key the dehydrated state is stored under; [Signal Resume](signal-resume.md)
  uses the same value to resume this Checkpoint from another Process.
- **Time to Live** — minutes the state is kept (max Int32). If exceeded while paused, the context is
  discarded and the Process is reported failed.
- **Continue Execution** — toggle: dehydrate/pause here, or store state and continue immediately.

## Expressions and references
Exposes `#result` after resume: `.HydrationPoint`, `.CorrelationId`, `.TriggerId`, `.Variables`
(JObject of stored values actually used after the Checkpoint), `.OriginalProcessStartTimeUtc`,
`.Iteration`. With HTTP/API triggers, put an [Intermediate Return](intermediate-return.md) **before**
the Checkpoint so the caller gets a response instead of timing out. State size is capped by the Agent
setting `MaxDehydratedProcessDataSizeKb` (default 1024).

Placement: the Checkpoint sits between a Trigger and a Return or Throw, and no branch may bypass
it. Parallel branches and the branches of an Exclusive or Inclusive Decision must merge before the
Checkpoint, or end in their own Return or Throw (docs).

State is serialised as JSON at every Checkpoint, also with Continue Execution on, and deserialised
on resume (docs). Only values used after the Checkpoint are stored. A value that does not survive a
JSON round trip breaks this: a delegate variable such as a `Func<string, string>` or an `Action`
cannot be stored. From 6.3.3, validation rejects saving a delegate variable at a Checkpoint; before
that it failed only when the Process ran (release notes 6.3.3). Many Checkpoints in one Process
cost performance because each one repeats the serialisation cycle (docs).

Fixed in 6.3.3 (release notes 6.3.3), so on an older tenant expect these:
- Compilation failed with CS0103 when a global error handler was used together with a Checkpoint.
- Validation rejected a Checkpoint that comes after a shape with an Intermediate Return.
- Promoted results were lost at the Only errors log levels in runs that reach a Checkpoint, and a
  Process at Errors only that failed after resuming showed no logged steps. Both need a rebuild of
  the Process.

Before 6.4.0, validation wrongly rejected a branch after a Checkpoint that ended in a Return. Fixed
in 6.4.0; on an older tenant, route that branch through another shape first.

## Serialization
BPMN `intermediateCatchEvent`; JSON `Type` **24**. Confirmed `Parameters`:
```json
{ "correlationId":     { "mode": "csharp",  "value": "#process.executionid" },
  "ttlMinutes":        { "mode": "integer", "value": 1440 },
  "continueExecution": { "mode": "toggle",  "value": false } }
```
See [../process-file-format/shape-type-codes.md](../process-file-format/shape-type-codes.md).

## Source of truth
`https://docs.frends.com/reference/shapes/long-running-process-shapes/checkpoint.md`,
`https://docs.frends.com/release-notes/frends-6.3/version-6.3.3.md`
