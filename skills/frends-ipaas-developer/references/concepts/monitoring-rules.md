# Monitoring rules

Category: concept · Baseline: Frends 6.4.0 (docs; not yet exercised on a tenant)

## Purpose
A monitoring rule watches all executions in an [Environment](environment.md) together and sends an
alert when the data they promote does not meet a condition. Where a Catch or the unhandled-error
hook reacts to one failed run, a monitoring rule notices patterns across runs: an order Process that
handled 12 orders in an hour instead of the usual 100, or a nightly file transfer that never ran at
all.

## When to use
- Silence: "no successful file transfer between 06:00 and 18:00 on a working day". A Process that
  never starts cannot report its own failure; a rule counting its promoted success value can.
- Volume: fewer orders than expected per hour, or more than a partner's limit.
- Repeated errors: more than 10 timeouts in an hour, where one timeout is not worth a ticket.
- Duration or size thresholds, when the Process promotes the number to compare.

For a single failed run, use the error pattern in
[../guides/error-handling.md](../guides/error-handling.md) instead.

## Key facts
- Rules are set per Environment, under Administration > Monitoring Rules, by a user with the
  Administrator role or matching permissions (docs). A rule made in Test does not exist in
  Production: create it again there.
- Rules work only on promoted values: the "Promote result as" setting of a shape, which is logged
  at every log level (docs). See [process-instance.md](process-instance.md) and
  [../guides/debugging.md](../guides/debugging.md). A rule cannot see a value that is not promoted,
  so decide the promoted names, such as `OrderHandling_OrderId`, while building the Process. One
  promoted name used in several Processes lets one rule watch all of them.
- Actions: an email to the recipients (comma-separated, sent from the Control Panel server in
  Frends Cloud), a run of one or more Processes chosen per Agent Group, or both (docs).

## Fields / configuration
Editor labels (docs):
- Name: say what is watched and when it alerts, for example
  `OrderProcessing - OrderId Count below 100 in 1 hour`.
- Recipients and Triggered Processes.
- "Filter on variable values": off counts every occurrence of the promoted value; on matches its
  content with a filter operator and a filter value.
- Variable to monitor, with the filter operator:

| Operator | Matches | Value type |
| --- | --- | --- |
| `Exists` | every run where the value exists | any |
| `Contains` | C# `String.Contains`, no wildcards such as `*` | numbers are converted to string |
| `Equals` | exact text | numbers are converted to string |
| `Greater Than` | values above the filter value | numeric only; a string is never matched |
| `Less Than` | values below the filter value | numeric only; a string is never matched |

- Send alert if: an aggregation type, a comparison operator and a numeric threshold.

| Aggregation type | Computes |
| --- | --- |
| Count of variable values | all matched values |
| Count of distinct variable values | unique matched values |
| Sum of variable values | the sum; values must be numeric |
| Maximum of variable values | the largest numeric value |
| Count of instances | Process Instances that match the filter |

  The comparison operators are `Greater or equal to`, `Less or equal to` and `Not Equal to` in the
  configuration list, while the page's examples use `Less than` and `Greater than` (docs). Check
  the labels in the editor.
- During time interval: 1, 5, 10, 15, 20 or 30 minutes, or 1 to 24 hours. Longer periods need a
  custom solution, such as a triggered Process that keeps a running total in an Environment
  Variable (docs).
- Timezone and date settings: time zone, active days, active start and stop time, and national
  holidays per country and year on which the rule does not run.

## Timing
- Intervals start at midnight and must divide 24 hours into equal parts: use 1, 2, 3, 4, 6, 8, 12
  or 24 hours. A 10-hour interval checks 00:00-10:00 and 10:00-20:00 and never checks 20:00-24:00
  (docs).
- Align the interval with the active window. A 2-hour interval with an active window of 07:00-15:00
  can miss the first hour, because the windows run 06:00-08:00, 08:00-10:00 and so on (docs).
- A rule is checked after one full interval plus a processing delay of 10 minutes by default, so
  that all log messages and promoted values have been written. The delay is the
  `MonitoringRuleAlertProcessingDelay` setting of the messaging service (docs). An hourly rule for
  09:00-10:00 alerts at about 10:10, not at 10:00.
- After an alert, the same rule waits one hour by default before it alerts again (docs).

## Expressions and references
A Process started by a rule receives the rule's details under `#trigger.data.monitoringRule`
(docs):

| Reference | Type | Holds |
| --- | --- | --- |
| `#trigger.data.monitoringRule.name` | string | the rule's name |
| `#trigger.data.monitoringRule.error` | string | why the rule fired |
| `#trigger.data.monitoringRule.expectedValue` | string | the condition and the actual value |
| `#trigger.data.monitoringRule.variableName` | string | the promoted value the rule watches |
| `#trigger.data.monitoringRule.emailRecipients` | string[] | the rule's recipients |
| `#trigger.data.monitoringRule.triggeredProcesses` | object[] | GUID and Agent Group per triggered Process |

An `expectedValue` reads like `Rule not met, expected GreaterThan 10.0 for 1/14/2022 12:10:00 PM
+02:00 over 10 Minutes, but was 4.0000.` (docs). Use it in a ticket text as it is; do not parse it.

## Serialisation
Only a Process whose [Manual Trigger](../triggers/manual.md) has "Use for Monitoring Rules" switched
on can be picked as a triggered Process (docs). In a Process export the setting is the Process
record field `IsForMonitoringRule`, next to `PromotedResultVariablesJson`; a template wraps the same
record, so it carries the field too. Every example export, such as
[subprocess_export_6.2.json](../process-file-format/examples/subprocess_export_6.2.json), has it
as `false`, and
`generate_process.py` writes `false`. Set it to `true` only for a Process built as an alert
handler, such as `Shared - Raise ticket for monitoring rule`.

## Conventions
- Promote small identifiers and counters (`OrderId`, `FilesTransferred`, `ErrorCode`), never
  payloads; many promoted values on a busy Process slow the Instance list.
- Let one shared alert-handler Process turn a rule into a ticket or a chat message, so every rule
  reports the same way.

## Source of truth
- `https://docs.frends.com/reference/administration/monitoring-rules.md`
