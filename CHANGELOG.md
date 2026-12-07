# Changelog

All notable changes to Frends Companion are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html). The user-facing plugin version lives in
`.claude-plugin/plugin.json`. Releases from 0.5.0 onward are tagged
`frends-companion-developer--vX.Y.Z`, the convention `claude plugin tag` writes. Earlier
versions were released from a different repository and have no tag here.

## [Unreleased]

## [0.18.0] - 2026-12-07

What a live API migration on a 6.4.0.1164 tenant taught about routes, specs, policies and trigger
data. An hour registration endpoint that a caller used every minute moved off its OpenAPI spec
without a lost request, through a temporary HTTP trigger on the same route. Deleting that bridge
too early later took the endpoint down for half an hour, which is why the guide now fixes the
order of the switch back.

### Added
- Switching back to linked Processes: linking is an editor step (MCP cannot add an API trigger),
  deploy the linked version everywhere before the bridge goes, and probe routes without a key
  (401 served, 404 not served). Deleting a Process removes it from every Agent Group, Production
  included; added to the deployment guide and the Process concept.
- Guide `api-route-switchover.md`: moving a live API endpoint to another spec or base path without
  downtime. Copy the Process, swap the API trigger for an HTTP trigger on the same route, then
  switch by activation in each Environment.
- API Management: specs belong to the tenant, a new spec may not overlap an existing server URL, a
  server URL cannot change in a new version, a route belongs to the active trigger, and HTTP
  triggers are protected by API Policies. `#trigger.data.username` names the API key identity
  that admitted the request, which makes a per-caller rule possible.
- API trigger: `#trigger.data.header` is a `CaseInsensitivePropertyTree`, the API key header reaches
  the Process, and `#trigger.data.body` exists only on the API trigger.
- HTTP trigger: `auth: ApiPolicy` is the default, the route matches an API operation's URL, and how
  to read the body after a trigger swap.
- Return: an HTTP result's content must be a string.
- Error reference E41 to E47: the header cast, a `JObject` as HTTP content, a leftover
  `#trigger.data.body`, a Process from API Management that MCP cannot see, an Environment missing
  from MCP, and the two server URL errors from API Management.

## [0.17.0] - 2026-12-04

A faster canvas check. One run of the `frends-canvas-arranger` agent over five MCP drafts took
almost three minutes and 30 tool calls, mostly on drafts where no shape had moved.

### Changed
- The agent runs after a build and after every change that adds, removes or rewires shapes. An edit
  to shape parameters only is checked by `validate_process` or `review_process.py`, and the reply
  says the agent was skipped.
- On the MCP route the agent takes one draft per run; the caller starts one per draft, in parallel.
  It runs `check_canvas.py` on the `get_process_data` result Claude Code saved instead of writing the
  JSON out itself, and sends a relayout only when the checker finds something. The caller sends
  `forceRelayout: true` with its own last mutation and says so.

### Added
- `check_canvas.py` also reads a result wrapped in an MCP content list.

## [0.16.1] - 2026-12-04

### Fixed
- The README said Desktop chat uses only claude.ai connectors and advised one connector per tenant.
  It now describes the route Frends documents: one `mcp-remote` entry per tenant in
  `claude_desktop_config.json`, each with its own tenant's token, with `npx` on macOS.

## [0.16.0] - 2026-12-04

One workspace per tenant: no shared `.env`, and an MCP server per workspace.

### Added
- `scripts/frends-mcp-connect.sh <tenant>` registers the workspace's own Frends MCP server
  (`frends`, local scope) for `https://<tenant>.frendsapp.com/mcp`. The person runs it in their own
  terminal; it asks for the token without showing it and refuses to run without a terminal.
- The template `CLAUDE.md` names the workspace's tenant and allows only `mcp__frends__*` tools, so an
  account-wide claude.ai connector cannot reach another tenant. The template settings deny reading
  `~/.claude.json` and running `claude mcp get`, which show the token.

### Changed
- `/frends-companion-developer:new-workspace` no longer creates a `.env` in the User Template and
  refuses a folder that has been used as a workspace (a `.env`, a token cache, exports or project
  folders). Found when `/frends-init` copied one customer's `.env` and project folders into a new
  customer's workspace.
- The generated `/frends-init` asks for the tenant, requires an empty folder, never copies `.env`,
  `.env.local`, token caches or activity logs, and hands the MCP registration to the person.
  Rerun `new-workspace` to regenerate it.
- `connect` runs per workspace only and counts only the workspace's own MCP server.

## [0.15.0] - 2026-12-02

Version comparison, imports that skip unchanged Processes, and a catalogue of the official Tasks.

### Added
- `process_diff.py`: what changed between two Process versions. Shapes added, removed and changed
  per setting, flows added and removed, Process fields per JSON leaf (such as a trigger route), and
  with `--layout` the moved shapes. Reads Platform API exports, Template exports and saved MCP
  results; exit 1 when something changed.
- `frends-process-push.sh`: with `--conflict NewVersion` it compares every Process in the file with
  its latest tenant version (layout included, so a canvas fix still counts) and skips an unchanged
  import, so no empty version is saved. `--force` imports anyway, `--check` only compares, and after
  an import the script prints the new version. Confirmed on 6.4.0.1164 with `--check` both ways.
- `tasks/official-catalog.md`: the 107 active `Frends.*` Task families from the FrendsPlatform
  organisation by category, with their last update, the legacy families and their newer
  replacements. Without GUIDs on purpose: those are per tenant.
- The smoke test runs `process_diff.py` and `frends-process-push.sh --check` on its export.

## [0.14.0] - 2026-12-02

New read-only scripts, an endpoint tester and review checks taken from Frends' own plugin.

### Added
- `frends-certificates.sh`: `list` across every Agent Group, `--expiring-days N` (exit 1 when a
  certificate expires within N days, for a scheduled check), `show` with the install status per
  Agent, and `usages`. Confirmed live on 6.4.0.1164; the list call needs the Agent Group's internal
  name, so the script walks all of them.
- `frends-audit-log.sh`: the tenant's audit trail by date, user and action. The route is enabled
  per tenant by Frends Support; on the Conclusion tenant it answers 403, which the script explains
  instead of retrying.
- `frends-endpoint-test.sh` and `guides/testing-endpoints.md`: call an HTTP or API trigger on an
  Agent Group without hand-written curl. A dry run by default; the API key comes from `.env`
  through a header file; one retry on a cold start; a status table for reading the answer.
- Reviewer 0.4.0: NAM-07 (no "test", "demo", "mock", "dummy" or "temp" in names a reader sees),
  STR-06 (Code Task lines of 100 characters or fewer, no lambdas), API-08 (a version segment in
  the HTTP route), all automatic; SEC-08 (connection string and password are two Environment
  Variables), STR-07 (no crossing flows, measured by `check_canvas.py`) and STR-08 (merged
  branches and no delegates before a Checkpoint) as manual checks.
- `check_api_drift.py` accepts `# OPTIONAL-ROUTE:` in a script for an endpoint only some tenants
  have, and reports it as optional instead of broken.
- The smoke test runs `certificates list` and the endpoint dry run.

## [0.13.0] - 2026-12-02

Safer Platform API scripts and the gaps found in a review against the
current Frends docs.

### Security
- `frends-common.sh` sends the client secret to curl on stdin and the bearer token through a header
  file, so neither appears on a command line where `ps` shows it. `.env` values are no longer
  exported to child processes, and xtrace is switched off while secrets are handled.
- `frends-env-vars.sh set` snapshots the current value to `active-development/env-snapshots/`
  before it writes (a Secret keeps metadata only, never its value) and refuses an empty value unless
  `--allow-empty`.

### Added
- `-h` and `--help` on every `frends-*.sh` script, handled once in `frends-common.sh`, before
  `.env` is read.
- `guides/error-reference.md`: 40 numbered symptoms (E01 to E40) with cause, fix and the reference
  to read, and a "Before you retry" checklist. `SKILL.md` now says to look the symptom up first and
  to stop after three or four experiments with a summary for the person.
- `concepts/monitoring-rules.md`: rules per Environment on promoted values, operators,
  aggregation, intervals, delays, the `#trigger.data.monitoringRule.*` references and
  `IsForMonitoringRule`.
- `debugging.md` § Process log settings: retention, "Log everything for", parameter logging.
- Checkpoint: branches merge first, state is JSON, delegates are rejected (6.3.3), a paused run
  stays on its Agent, and the 6.3.3 fixes.
- Shared State limits (100,000 characters, TTL 1 minute to 30 days, SQLite locking), Agent
  operations and the 6.3.3 Agent changes, Passthrough APIs and the API Policy authentication order.
- `triggers/mcp.md` § Access: the `/mcp` endpoint, Private Application tokens and the `mcp_tools`
  claim (`*`, `namespace.*`, a name or a list), and the AI Connector bypass.

### Fixed
- `triggers/mcp.md`: a tool name must be unique across all activated Processes in the tenant, not
  per Agent; names use letters, digits and underscores, with a dot for a namespace.
- `tooling-routes.md`: `frends:deliver-loop` is the skill; `deliver-an-integration` is its workflow.

## [0.12.0] - 2026-12-02

Deletes on the Platform API route, with a dry run as the default.

### Added
- `frends-process-delete.sh` deletes a Process through the Platform API
  (`DELETE /processes/{guid}`), which removes every version and undeploys it from every Agent
  Group. It is a dry run unless `--confirm` repeats the exact Process name, and it stops when the
  Process is deployed outside Development, is a Subprocess, or a template is linked to it or has its
  name, unless the matching `--allow-*` flag is given. An already deleted Process is reported, not
  an error. The smoke test runs its dry run.
- `frends-templates.sh delete --ids`: a dry run unless `--confirm`, and it refuses when an id is not
  found. The delete is soft: the template stays in the API's list with `isDeleted` true, so `list`
  now hides deleted templates unless `--deleted`.
- Both deletes confirmed live on 6.4.0.1164 on a throwaway Process and template. A Process delete
  also works on Development, where `frends-deploy.sh undeploy` is refused.

## [0.11.0] - 2026-12-02

The Platform API checked on 6.4, Process Templates created through the API, and the canvas arranger
on every build.

### Added
- `frends-templates.sh create`, `update` and `update-processes`: create a Process Template from a
  promoted Process, save a new template version, and move linked Processes to it. Taken from the
  6.4.0.1164 OpenAPI document. `create` and `export` confirmed live on 6.4.0.1164; `update` and
  `update-processes` not yet run.

### Changed
- The `frends-canvas-arranger` agent is mandatory: it runs after every build or change, on every
  route, also after a one-shape fix and after `forceRelayout`. On an MCP draft it measures with
  `check_canvas.py`, relayouts through `process_batch_mutate` (`process_edit_shape` has no
  `forceRelayout`) and measures again. `SKILL.md`, `mcp-build-conventions.md` and the README say so.
- Platform API checked on 6.4.0.1164: every read script passes the smoke test. The operation
  snapshot now holds 111 operations; 6.4 adds the certificate and ACME endpoints and
  `/api/v1/data-protection/status`, and removes none.
- `frends-smoke-test.sh` reads the last page of a Process's versions when the first page has no
  live version, and keeps the tenant's OpenAPI document next to its log.
- Certificate, template and export references name the 6.4 endpoints and export values.

## [0.10.0] - 2026-12-02

A measured canvas check, and the canvas arranger on every route.

### Added
- `scripts/check_canvas.py` measures a Process canvas: integrity, edges through shapes, diagonal
  segments, endpoints off their shape, shapes outside their container, overlapping siblings,
  annotation overlaps, and lane and gap. It reads a Platform API export and a saved MCP
  `get_process_data` result, and exits 0 only when every count is zero.
- `canvas-layout-conventions.md` § Checking the canvas: the defects incremental MCP edits leave
  (an inserted shape on top of the next one, containers that do not grow, loops off the lane), and
  stacking two annotations on one shape.

### Changed
- The `frends-canvas-arranger` agent runs `check_canvas.py` before and after its changes, changes
  coordinates only, and reports both tables. It is no longer file route only: it also checks an
  export edited by a script on the Platform API route and audits a Process built through the MCP.
  Found when it caught a diagonal association and 27 off-lane shapes that a scripted layout repair
  had missed.

## [0.9.2] - 2026-11-27

The Visual Data Mapper becomes the rule for every JSON mapping on 6.4.

### Changed
- On 6.4 every JSON mapping is a Visual Data Mapper, including two-field maps and template
  placeholders (`native-shapes-first.md`, `mcp-build-conventions.md`). A template's mapping step
  gets a mapper with a `REPLACE` placeholder schema and strict validation.
- `frends-reviewer` STR-05 is now minor, fires from three field sets instead of five, and also
  flags a Code Task named "Map ...", "Transform ..." or "Convert ...".

### Added
- Visual Data Mapper scope rule, confirmed on 6.4.0.1164: a mapper inside a Scope cannot use a
  source outside it (CS0103 on `frends_variable_<sourceId>`), except the enclosing Foreach. An
  Assign Variable shape works as a source; pass its shape id.

## [0.9.1] - 2026-11-27

The rest of the Frends 6.4.0 release notes, the 6.4 text-mode conditions and loops in full, and
findings from helping a colleague with a signal resume.

### Added
- Signal Resume placement and gotchas (`shapes/signal-resume.md`): the shape produces no result,
  so a bare `#result` after it fails to compile with "Cannot use a #-reference if isn't declared
  yet, or if there is no previous step"; and the 6.4.0.1164 editor's 404 on the shape's help text
  is not a compile error. Found while helping a colleague whose signal resume seemed to work only
  directly after the trigger.
- `reference-syntax.md`: what a bare `#result` reads, and why `#result[Shape name]` is safer.
- `handlebars.md`: the full 6.4 conditions and loops from the Frends Handlebars reference: the
  field types and shapes they work in, condition rules, `this.Property`, nesting, whitespace in the
  output, escaping for JSON and XML, errors at save versus at run time, when to use a Decision or a
  Visual Data Mapper instead, and the difference from the JSON Handlebars Task.

- The rest of the 6.4.0 release notes, checked item by item against the companion:
  - Visual Data Mapper editor warnings and the broken-mapping list after a schema change.
  - Certificates: no deletion while in use, references checked at deployment, no private CA to
    install on Agents, revocation and per-Agent status.
  - Bug fixes that change advice for older tenants: a Checkpoint branch ending in a Return, HTTP
    Return headers in text mode, the RabbitMQ reply-to queue, shape types changed by BPMN export
    and import (a file route caveat), and Task imports missing NuGet feed dependencies.
  - Logging: a Process that fails before any step, and a result that throws while being logged.
  - MCP fixes in 6.4: readable validation errors, colours and annotation arrows kept, and no
    `parentScopeId` needed for connections in a scope.
  - Self-hosted installations: database initializer, log4net removal, the Service Bus bootstrap
    key, the HTTP log limit settings and the `PlatformJwtAllowedIps` fix.

### Changed
- `mcp-build-conventions.md`: relayout with `forceRelayout` on every batch that inserts a shape or
  rewires connections, how to relayout without other changes, and that the canvas arranger agent
  is for the file route only.

## [0.9.0] - 2026-11-27

Frends 6.4 support, checked against the 6.4.0 release notes and the MCP server of a 6.4.0.1164
tenant, and native shapes as the build default.

### Added
- Visual Data Mapper (6.4): `shapes/visual-data-mapper.md` covers the editor, source and target
  schemas, the mapping rules and the MCP route (`process_add_vdm`, `process_set_source_schema`, the
  `data-mapper` guide). The encoding is confirmed from an MCP draft: Type 28 on a
  `businessRuleTask`, mappings in `vdmMappings`, and source schemas in a `$schemas` entry of Type 22
  with no BPMN element. The draft is in `process-file-format/examples/vdm_mcp_draft_6.4.json`.
- Managed certificates (6.4): `concepts/certificates.md` and the `#cert.<name>.<property>`
  reference. From the release notes only; not yet exercised on a tenant.
- Data mapping best practices (`guides/best-practices.md`): mapper before Code shape, map from the
  payload, one model in one place (chain mappers within a Process, a shared Subprocess across
  Processes, a validation Task for externally held schemas), strict validation where the target
  is strict. `frends-reviewer` checks the reuse part as DES-08 (manual).
- `frends-reviewer` STR-05 (info): a Code shape that sets five or more JSON fields one by one is a
  candidate for a Visual Data Mapper. It recognises `obj["field"] =`, `new JProperty(...)` and the
  common `dynamic json = new JObject(); json.field = ...` idiom.
- Visual Data Mapper behaviour confirmed by running it on 6.4.0.1164: strict schema validation
  fails the run with "Schema validation failed: Required properties are missing from object", a
  Task as the source maps the Task's `Result` object rather than its body, and a schema cannot be
  given as a `#var` reference. The reference lists the ways to keep one schema in one place.

### Changed
- 6.4 folded into the references it affects: .NET 10 only and the Legacy Agent removed
  (`agent-and-agent-group.md`, `csharp-versions.md`, `deployment.md`); shape parameters logged at
  the Default level, secret masking and blob-only step data (`debugging.md`); Handlebars
  `{{#if}}` and `{{#each}}` (`handlebars.md`); the Schedule Trigger and API deployment rules; the
  Code shape line-comment fix.
- `tooling-routes.md`: `deploy_process` takes `activation` (`activate`, `deactivate`, `keep`),
  which replaced `activateTriggers` in 6.3.3; the guide list adds `data-mapper` and
  `troubleshooting`.
- Custom Task references follow template 2.2.0: no `GlobalSuppressions.cs` (a shared
  `.editorconfig` instead), no generated `ErrorHandlerTest.cs`, `SetupContainer.cs` with
  Testcontainers, `Options.ContinueOnFailure` for batch file Tasks, NUnit 5.
- The native-shapes guide puts the Visual Data Mapper before a Code shape for JSON mapping, and the
  MCP overlay names the `process-authoring` guide's "prefer the Code shape" advice as a delta.
- Native shapes are the build default. Claude places calls in Tasks, routes in Decisions and
  Loops, failures in Throws, and rules and constants in DMN Tasks and Environment Variables. A Code
  shape holds one action nothing else can express, and the design says why. Before, the advice to
  prefer shapes was spread over several files and phrased as a preference, so logic ended up in Code
  shapes where the diagram and the Process Instance view could not show it. The rule and its order
  of choice are in the new guide `references/guides/native-shapes-first.md`; SKILL.md, the MCP build
  conventions, the best practices and the Code Task references point to it.
- The BPMN modelling example parses the trigger body with an Assign Variable shape, no longer "Code
  Task or Assign Variable".
- The generation checklist says the generator's linear-flow limit is no reason to fold a Decision or
  a Loop into a Code Task.

### Fixed
- `mcp-build-conventions.md` named a `--mcp-json` flag that `review_process.py` does not have; the
  script detects an MCP result by itself.
- The generator's validator crashed on an export without `TriggersJson` after reporting it missing.

### Added (native shapes)
- `frends-reviewer` 0.3.0 checks Code shapes against the new default. STR-03 (major) flags calls to
  outside systems such as `HttpClient`, `SqlConnection` or `File.*`. STR-04 (minor) flags business
  `throw` statements, `#var` assignments, sleeps, value lists of five or more literals and chains of
  three or more `else if`. Both are heuristics that the reviewer confirms against the design.

## [0.8.3] - 2026-10-09

### Changed
- On the file route the skill now tells Claude to launch the `frends-canvas-arranger` agent on
  every generated or edited Process file and then run `review_process.py` on the result. Before,
  only the review was a written step; the arranger ran only when Claude picked it up from the
  agent's own description.

## [0.8.2] - 2026-10-09

### Added
- MCP Trigger, RabbitMQ Trigger and Inclusive Decision encodings confirmed from a 6.3.2.5468
  export: the MCP Trigger config keys, the RabbitMQ connection and PEM client certificate keys,
  Inclusive Decision as Type 15 with branches as Type 16, and Assign Variable as Type 12. A redacted
  example export is in `process-file-format/examples/`. Still open: the RabbitMQ certificate
  password and store keys, the `Thumbprint` and `pfx/p12` types, `replyTo` and the AMQP trigger keys.
- Platform API operations confirmed live on 6.3.2.5468: `frends-tags.sh set` (it replaces the
  tags), `frends-instances.sh details` (step data is behind `stepDataUri`), `frends-process-pull.sh
  --id` with a process version id, and undeploy from a Test Agent Group. Template and API
  specification operations stay unconfirmed: the tenant has neither.

### Changed
- README: the desktop app and Cowork install through Customize > Plugins > Add marketplace with
  `wijnand-gritter/frends-companion`; the `.plugin` upload is the offline fallback.

### Fixed
- Custom Task references corrected against a real run of the frends-task template 1.17.0: the
  workflow file names, the TODO decisions the template leaves, analyzer rule FT0012, the
  `FRENDS_SECRET_KEY` check in TestBase, `ThrowErrorOnFailure` rethrowing the original exception
  unless `ErrorMessageOnFailure` is set, the NUnit 4 `(Action)` cast, `DOTNET_ROLL_FORWARD` without a
  .NET 8 runtime, reading coverage from the cobertura file, and quoted grep globs for zsh. Reviewer
  rules TSK-03, 04, 13, 18, 24 and 25 follow the template's real behaviour.

## [0.8.1] - 2026-10-09

### Changed
- The skill states that it works against Frends 6.3 (6.3.0 to 6.3.2) and 6.2, checked against the
  6.3 release notes and a 6.3.2.5468 tenant. `staying-current.md` carries a version coverage table.
- `expressions/csharp-versions.md`: 6.3 Processes compile against .NET 10 with C# up to 14,
  validated on the tenant with .NET 9 and 10 APIs and C# 13 and 14 syntax. Code shapes can `await`.
- Custom Tasks target net8.0; `net8.0;net10.0` only for .NET 9 or 10 APIs. A net8.0 Task compiles
  in a 6.3 Process (validated with `Frends.HTTP.Request` 1.13.0). Reviewer rule TSK-09 follows.
- `TargetFramework` and `FrendsVersion` in generated files come from a sample export of the target
  tenant; `FRENDS_TARGET_FRAMEWORK` no longer defaults to net8.0.
- 6.3.0 and 6.3.1 behaviour folded into the references: unique Code shape names, no double quotes
  in shape and branch names, Throw branches without an Intermediate Return, Inclusive Decision log
  skipping, the Shared State first-write fix, RabbitMQ trigger retries and certificate validation,
  MCP Trigger OAuth access, .NET Runtime 10.0.7 for 6.3.1 Agents, blocked Task re-imports.

### Added
- `frends-write-test.sh`: a live test of the operations that change the tenant, on a throwaway
  Process in Development; prints the plan and stops unless `--confirm`.
- `frends-smoke-test.sh`: a read-only run of every Platform API script against the tenant, with
  the export validated and reviewed and a live OpenAPI drift check.

- Platform API scripts confirmed live on 6.3.2.5468: every read, plus import, tags, deploy,
  activation, run, acknowledge and Environment Variable values. Script headers, the CLI reference
  and the README list what is confirmed; a generated `net10.0` file imports into 6.3.
- A 6.3 export carries `TargetFramework` `net10.0`; the generator takes `targetFramework`,
  `frendsVersion` and `processExecutionVersion` from the spec.
- `frends-process-list.sh` shows live latest versions only; `--all` lists every version, deleted and
  outdated ones included.

### Fixed
- `frends-process-push.sh` printed raw JSON after an import: the response `data` is an array.
- An unreachable token endpoint or tenant now reports "cannot reach" instead of exiting silently
  or reading as an authentication failure.

## [0.8.0] - 2026-10-09

### Added
- Routes: tenant work goes through the Frends MCP server first, the Platform API second and
  generated files last, chosen per operation (`references/guides/tooling-routes.md`). With Frends'
  own `frends` plugin installed, its skills run the MCP workflows and the companion adds the house
  layer. Promote, deploy, run, Task import and Environment Variable creation run only on the
  person's confirmation, on every route.
- `references/guides/mcp-build-conventions.md`: house rules mapped onto the MCP process builder
  parameters, checked against the tool schemas on Frends 6.3.2, with the MCP gaps (process
  variables, tags, a Throw with an `HttpResult` body).
- Custom Task knowledge rebuilt from the official `FrendsTaskTemplate` and `FrendsTaskSkills`
  (MIT): `tasks/template.md`, `anatomy.md`, `testing.md`, `security.md`, `house-conventions.md`,
  and rewritten `authoring.md`, `metadata.md`, `packaging.md`. The `Frends.*` prefix is reserved for
  the official catalogue; custom Tasks use `<Party>.<System>.<Action>` and the
  `ThrowErrorOnFailure` / `Success` + `Error` contract.
- Platform API scripts `frends-tags.sh`, `frends-templates.sh`, `frends-api-specs.sh`;
  `frends-instances.sh acknowledge`; `frends-process-pull.sh --batch`.
- `scripts/check_api_drift.py` and `references/guides/platform-api-operations.txt`: the 92
  operations of the 6.3.2 OpenAPI document, and a check that reports drift and broken script calls.
- `references/process-file-format/templates-and-imports.md`: Template versus Process export, the
  conversions, what each import path validates, and `#var` before `#env` for portable templates.
- `frends-env-init.sh` creates `.env` from `.env.example` with mode 600 and fills the non-secret
  keys; it refuses the client secret.
- `frends-reviewer` reads a Frends MCP `get_process_data` result and Template exports; its rules
  were calibrated over the 77 public FrendsTemplates.

### Changed
- The repository moved to GitHub (`github.com/wijnand-gritter/frends-companion`) and is its own
  marketplace, `frends-companion`, through `.claude-plugin/marketplace.json`. Install with
  `claude plugin marketplace add wijnand-gritter/frends-companion` and
  `claude plugin install frends-companion-developer@frends-companion`; uninstall
  `frends-companion-developer@conclusion` first. Plugin name, commands and the template contract
  are unchanged.
- CI moved from GitLab CI to GitHub Actions: `ci.yml` runs `scripts/check.sh` on pull requests and
  `main`; `release.yml` checks a `*--v*` tag against `plugin.json` and publishes the GitHub release.
  `scripts/check.sh` also checks that the marketplace lists the plugin.
- `frends-agentgroups.sh list` lists Agent Groups per Environment: the Platform API has no flat
  Agent Group list.
- `frends-process-push.sh` defaults `--conflict` to `Error`, the API default; pass `NewVersion` to
  update a Process.
- `frends-env-vars.sh set` takes the JSON value itself (`'"my-value"'`), the shape `show` returns.
- All Platform API scripts are checked against the Frends 6.3.2 OpenAPI document; their headers say
  so. Private Application tokens are documented as unusable for the Platform API.
- The error-handling guide states that an `HttpResult` Return accepts a status code expression.
- The reviewer reports duplicate Return and Throw names as minor and SQL built from `#var` as
  minor; `#trigger` input in SQL stays major.
- `frends-canvas-arranger` is for the file route only.
- `/connect` detects the MCP route first, treats the Platform API as optional when MCP answers and
  fills Environment and Agent Group ids from `get_overview`. `/new-workspace` sets up the User
  Template's `.env`, and `/frends-init` creates one when a workspace lacks it.

## [0.7.0] - 2026-10-09

### Added
- **`frends-reviewer` skill.** Reviews a Process export, an API Process or a custom Task and reports
  findings with a rule id, a severity and a fix. `scripts/review_process.py` checks 35 rules
  automatically, including the caught-scope import wiring, catch branches that end without a Throw,
  4xx answered through a Throw, retry that can never fire, secrets in URLs and hard-coded
  credentials, While loops without `maxIterations`, and embedded OpenAPI documents with more than
  one operation. The remaining rules are a checklist for the reviewer. An organisation's standard,
  named in the workspace's new `house_standards.md`, overrides the convention rules.
- `references/guides/best-practices.md`: the Frends best practices collection plus facts from the
  Frends guides, as the skill's default conventions.
- `references/process-file-format/exception-handler-rules.md`: the four rules the import parser
  enforces on a Scope with a Catch, and the single import error all four report. The rule that
  breaks generated files: **the catch branch holds exactly one node**, whose single outgoing flow
  targets the same end event the scope flows to. A catch branch of two shapes fails even when the
  graph converges on the right node, because the parser looks one hop past the Catch; several
  handler shapes go inside a Scope, which is what the editor does. Also records what the parser
  does *not* require, so a Catch with no paired Throw is no longer treated as suspect.
- `references/process-file-format/examples/scope_catch_export_6.2.json`: an editor export whose
  catch branch is itself a Scope, the authoritative example for the rules above.
- `references/process-file-format/unhandled-error-hook.md`: the "Subprocess to call on unhandled
  error" setting is a Type 18 `ElementParameters` entry with the literal id `globalErrorHandler` and
  no BPMN element, so a generator deriving entries from the diagram drops it. Records its parameter
  shape, `__timeoutMinutes` as a bare number, and the per-Throw `bypassGlobalExceptionHandler` opt-out.

### Changed
- **Error handling: a handled failure ends in a Throw.** A catch branch that reaches the end event
  records the run as successful and hides it from the Failed Processes widget. The guide now
  prescribes handler then Throw (with `bypassGlobalExceptionHandler`) in the catch Scope, a 4xx
  answer through a Return, and a Throw after a loop whose entities failed. The bundled examples keep
  their original flows and are marked as serialization references only.
- Default naming follows the Frends best practices collection: no brackets, so
  `Shared - Handle process error` instead of `[Shared] - ...`.
- Loop, Inclusive Decision, Call Subprocess, File, Schedule and Conditional Trigger, Task retry,
  logging levels, Environment Variables and API management references gained the platform
  behaviour documented in the Frends guides.
- Moved the plugin to its own repository
  (`repo.virtualsciences.nl/ai-pilot/frends-companion`) and renamed it from `fc-integration` to
  **`frends-companion-developer`**. The repo root is now the plugin, and the catalogue entry lives in
  the Conclusion marketplace (`repo.virtualsciences.nl/ai-pilot/conclusion-marketplace`).
  **Breaking for existing users:** uninstall `fc-integration@frends-companion`, then
  `/plugin marketplace add https://repo.virtualsciences.nl/ai-pilot/conclusion-marketplace.git` and
  `/plugin install frends-companion-developer@conclusion`. Slash commands move from
  `/fc-integration:*` to `/frends-companion-developer:*`; the bundled skill keeps the name
  `frends-ipaas-developer`.
- CI moved from GitHub Actions to GitLab CI (`.gitlab-ci.yml`); the Markdown link checker now lives
  at `scripts/check_links.py`.
- The README now opens with what to install before starting, naming `bash`, `curl` and `jq`, which
  the Platform API tools require and which it never mentioned, with a macOS and a Windows column for
  each. Install covers the terminal and the desktop app rather than the terminal alone, the git
  token is stated rather than linked away, and keeping the two channels in step has its own section.
  It follows the shape of the marketplace README, so a reader moving between the two finds the same
  headings in the same order.

## [0.5.0] - 2026-08-19

### Added
- `references/triggers/mcp.md`: the Frends 6.3 MCP Trigger (expose a Process as an MCP tool),
  docs-sourced with an explicit harvest-first block - serialization is unconfirmed.
- Frends 6.3 release notes folded into the affected references: AI Connector MCP Tools tab and
  opt-in reasoning (`shapes/ai-connector.md`), RabbitMQ client-certificate authentication
  (`triggers/rabbitmq.md`), OpenAPI 3.1.1 + mTLS on API Triggers (`triggers/api.md`,
  `triggers/openapi-spec-constraints.md`), Agent Registration Modes / .NET Runtime 10.0.5
  requirement / 6.4 Legacy Agent removal (`concepts/agent-and-agent-group.md`,
  `guides/deployment.md`), and the API Policy auth migration
  (`concepts/api-management.md`).
- `references/process-file-format/canvas-layout-conventions.md`: when a container collapses to a
  single shape, close the gap instead of centring the survivor in the old footprint, and shift the
  rest of the row left by the difference. Imports fine either way, which is why it goes unnoticed.
- `references/shapes/task.md`: an imported `ShouldRetry` / `MaxRetryCount` can read as empty in the
  editor's retry panel while being present and correct in the file; verify by export, not by panel.
- `references/shapes/task.md`: built-in **Retry on failure** semantics - `ShouldRetry` /
  `MaxRetryCount` (max 10) live on the shape, retries fire on exception only, and the wait is
  exponential `500ms * 2^n` (1s, 2s, 4s, 8s, 16s ...). Documented the pairing with an HTTP Task's
  `ThrowExceptionOnErrorResponse`, which turns a non-2xx into an exception so shape retry applies,
  replacing a five-shape hand-built While retry loop; plus when a hand-built loop is still
  justified (`Retry-After`, proactive pacing, selective statuses) and the 207-is-not-success trap.
- `references/triggers/openapi-spec-constraints.md`: the embedded `openApiDocument` must describe
  exactly **one** operation. A whole-API document breaks API Management binding: "API Spec not
  found", the Process lands under Unlinked processes, and every affected Process is grouped under
  the first path in its document rather than its own route. Documented what stays whole
  (`components`, `tags`, `security`, `info`, `servers`), that deleting and re-adding the trigger is
  the symptom rather than the fix, and a verified recipe for reproducing the editor's YAML
  serialization when slicing the document per operation.

### Changed
- Separated platform facts from conventions so the skill is safe to share outside the organisation
  that wrote it. `SKILL.md` states the precedence (platform facts are not negotiable; an
  organisation's own written standard beats this skill's default convention).
- `references/guides/error-handling.md`: the circuit-breaker snippet no longer hard-codes one
  tenant's process names; it uses placeholders and notes what to match on.
- `references/guides/code-shape-style.md`: labelled "a default, not a rule", with the
  non-negotiable platform behaviour called out separately.
- `references/process-file-format/canvas-layout-conventions.md`: the color legend is presented as
  one workable default rather than the assignment, green is described honestly as unassigned in the
  default with the happy-path variant named, and the tag scheme is generic.
- `references/process-file-format/generation-checklist.md`: the Description/Tags rule is a default;
  the OpenAPI-title gotcha stays mandatory because it is platform behaviour.

## [0.4.0] - 2026-08-16

### Added
- `references/guides/code-shape-style.md`: house C# style for Code shapes - full-word variable
  naming (no single letters or abbreviations; `i`/`j` loop counters excepted), the
  token/cast-pair pattern for JArray iteration, full-word `#var` names (`readControl`, not
  `readCtrl`), sparse why-not-what comments, and formatting rules.
- `references/guides/error-handling.md`: the "Subprocess to call on unhandled error" hook -
  reporting-only semantics, the absence of platform loop protection, the wiring table (business
  processes point at the shared handler; the handler and the error-event listener stay empty),
  and the never-throws + circuit-breaker design rules that make a shared handler safe to hook.
- `references/triggers/manual.md`: Manual Trigger parameter values are not guaranteed to be
  strings - Json.NET date parsing turns ISO-datetime-looking values into `System.DateTime`, so
  `(string)#trigger.data.x` throws `RuntimeBinderException` at runtime; documented the tolerant
  `Convert.ToString` + `is DateTime` pattern.
- `references/shapes/shared-state-task.md`: the same Json.NET conversion applies to Shared State
  `.Value` on read - an ISO-datetime string stored as a string comes back as `System.DateTime`,
  so a blind `(string)` cast fails from the second run onward (the first run takes the not-found
  default, so tests miss it); documented the tolerant read pattern for watermark-style values.
- Readability conventions in `canvas-layout-conventions.md`: the semantic color legend
  (red error / orange write / blue read / purple state / pink waiting), text-annotation rules
  (why-not-what, ~15 words, 2-4 per process), and group rules (top-level phases only, labelled,
  never nested or inside Scopes).
- `references/guides/subprocess-extraction.md`: the extract-vs-keep checklist for Subprocesses and
  the deploy-order tax, as advisory design feedback.
- `references/triggers/manual.md`: confirmed Manual Trigger parameter encoding -
  `ManualTriggerJson` field set (incl. `isSecret`), positional `manualTriggerDefaultValue-N`
  defaults mirrored in the trigger config and EP entry, `#trigger.data.<name>` string values, and
  the multi-trigger routing pattern on `#trigger.name`.
- `references/shapes/group.md` and `references/shapes/text-annotation.md`: confirmed 6.3
  serialization for the documentation-only shapes - group/category/categoryValue structure,
  textAnnotation/association structure, diagonal association edges, and the rule that none of
  them carry `ElementParameters` entries. Shape-color DI encoding (`bioc:fill` +
  `color:background-color`, editor palette) documented in `canvas-layout-conventions.md`.
- Generation checklist: every process carries a present-tense `Description` and one system tag
  per external system it touches.
- `references/shapes/shared-state-task.md`: all eight Shared State operations confirmed from a 6.3
  export - the uniform full parameter set required by every operation, `ttlMultiplier` unit
  semantics (60/3600), the `#result.Success`/`.Value`/`.Message` contract, the
  TryGetValue-with-default and GetOrAdd watermark patterns, and `PromoteResultAs` +
  `PromotedResultVariablesJson`.
- `references/triggers/schedule.md`: full confirmed Schedule Trigger config from configured 6.3
  exports - `repeatDelayType` unit-multiplier semantics with precomputed `repeatDelaySeconds`,
  `recurring` window vs fire-at-startTime behavior, Windows time-zone ids,
  `datesToExclude`/`openOnlyOnDates`, and that multiple Schedule Triggers per process are allowed
  (the one-trigger limit is API-Trigger-specific).
- `references/shapes/loop.md`: confirmed While/Foreach serialization from a 6.3 tenant export -
  loop markers (`standardLoopCharacteristics` vs `multiInstanceLoopCharacteristics isSequential`),
  the full parameter shapes (`maxIterations`/`expression`; plain-string `variable`), the dual
  meaning of `standardLoopCharacteristics` (task retry vs While), and the pre-test rule that While
  conditions must be driven by `#var` control state, not body `#result`s.

## [0.3.0] - 2026-08-15

### Added
- `references/triggers/openapi-spec-constraints.md`: the Frends-specific OpenAPI rules for API
  Triggers - one API Trigger per process, flat schemas with literal `properties` (no `allOf`),
  no YAML anchors/aliases, concrete response codes - with the symptom-to-cause table and a
  known-good skeleton.
- `references/process-file-format/node-naming.md`: node names must be unique across the whole
  process (including inside scopes); the import error, the exemptions, and a validation rule for
  generated files.
- `references/process-file-format/structured-flow-rules.md`: the import parser's structured-flow
  requirement - gateway branches must terminate or reconverge at one node, properly nested - and
  the two envelope styles that satisfy it.
- `references/process-file-format/canvas-layout-conventions.md`: DI conventions calibrated against
  hand-arranged editor exports (shape sizes by role, lane spacing, error-rail routing, catch
  placement, tags).
- `references/expressions/result-reference-scope.md`: `#result` is compiled to C# locals under
  definite-assignment rules (CS0165); referencing a conditionally-executed shape's result after a
  join fails to import - promote to `#var` on the producing branch.
- `references/triggers/api.md`: the one-API-Trigger-per-process rule and the spec-constraints
  pointer.
- Generation checklist: caveats for name uniqueness, structured joins, `#result` scope, the
  json-mode string trap, gateway-condition placement, and canvas conventions.
- SKILL.md router entries and two new "conventions generic knowledge gets wrong" bullets for the
  above.

### Changed
- `frends-canvas-arranger` agent: layout guidance replaced with the calibrated house conventions
  (references `canvas-layout-conventions.md`).
- New and corrected references carry "Baseline: Frends 6.3" where confirmed against a 6.3 tenant.

### Fixed
- `references/shapes/assign-variable.md`: serialization was documented as "Type 8 likely"; an
  Assign is a `scriptTask` / Type 12 distinguished by its `variableName` parameters. Documented the
  per-mode runtime types (json mode holds JSON text, not a parsed object).
- `references/shapes/exclusive-decision.md`: branch conditions were documented as living on the
  outgoing `sequenceFlow` entries; the condition lives on the gateway's own entry, and labeled
  flows carry empty `Parameters` with `IsDefault` flags.

## [0.2.0] - 2026-07-03

### Added
- Full entity-per-file `frends-ipaas-developer` skill: per-file concepts, triggers, shapes,
  expressions, custom-Task authoring, and a split process-file-format spec, with a per-folder
  `_index.md`, a `CONTRIBUTING.md`, and a copy-to-extend `_TEMPLATE.md`.
- Complete shape coverage (22 shapes) and trigger coverage (11 triggers), including Shared State,
  DMN, AI Connector, Intermediate Return, the long-running shapes (Checkpoint / Scheduled Resume /
  Signal Resume), the artifact/documentation shapes, Sequence Flow, and the messaging triggers
  (AMQP, Service Bus, RabbitMQ, Azure Event Hub, TCP).
- Serialization spec (`references/process-file-format/`) confirmed against real Frends 6.2 exports,
  including a full Type-code table and all 11 trigger `$type`/`config` shapes.
- Frends Platform API CLI tools (`frends-*.sh`) and the `frends-canvas-arranger` agent.
- Single-repo marketplace manifest at `.claude-plugin/marketplace.json`.

### Changed
- Command set finalized as `/frends-companion-developer:connect`, `/frends-companion-developer:new-workspace`, and
  `/frends-companion-developer:clean`; the generated global scaffolder is now `/frends-init`.
- Removed third-party platform comparison references so the docs read as a standalone project.

### Fixed
- Corrected two serialization guesses against real 6.2 data: Type 21 is the DMN Task (not a data
  object reference), and Type 8 is a Scope (not Assign Variable).

## [0.1.0] - initial scaffold
- Initial Frends Companion plugin, marketplace, and bundled skill.

[Unreleased]: https://github.com/wijnand-gritter/frends-companion/compare/frends-companion-developer--v0.18.0...main
[0.18.0]: https://github.com/wijnand-gritter/frends-companion/compare/frends-companion-developer--v0.17.0...frends-companion-developer--v0.18.0
[0.17.0]: https://github.com/wijnand-gritter/frends-companion/compare/frends-companion-developer--v0.16.1...frends-companion-developer--v0.17.0
[0.16.1]: https://github.com/wijnand-gritter/frends-companion/compare/frends-companion-developer--v0.16.0...frends-companion-developer--v0.16.1
[0.16.0]: https://github.com/wijnand-gritter/frends-companion/compare/frends-companion-developer--v0.15.0...frends-companion-developer--v0.16.0
[0.15.0]: https://github.com/wijnand-gritter/frends-companion/compare/frends-companion-developer--v0.14.0...frends-companion-developer--v0.15.0
[0.14.0]: https://github.com/wijnand-gritter/frends-companion/compare/frends-companion-developer--v0.13.0...frends-companion-developer--v0.14.0
[0.13.0]: https://github.com/wijnand-gritter/frends-companion/compare/frends-companion-developer--v0.12.0...frends-companion-developer--v0.13.0
[0.12.0]: https://github.com/wijnand-gritter/frends-companion/compare/frends-companion-developer--v0.11.0...frends-companion-developer--v0.12.0
[0.11.0]: https://github.com/wijnand-gritter/frends-companion/compare/frends-companion-developer--v0.10.0...frends-companion-developer--v0.11.0
[0.10.0]: https://github.com/wijnand-gritter/frends-companion/compare/frends-companion-developer--v0.9.2...frends-companion-developer--v0.10.0
[0.9.2]: https://github.com/wijnand-gritter/frends-companion/compare/frends-companion-developer--v0.9.1...frends-companion-developer--v0.9.2
[0.9.1]: https://github.com/wijnand-gritter/frends-companion/compare/frends-companion-developer--v0.9.0...frends-companion-developer--v0.9.1
[0.9.0]: https://github.com/wijnand-gritter/frends-companion/compare/frends-companion-developer--v0.8.3...frends-companion-developer--v0.9.0
[0.8.3]: https://github.com/wijnand-gritter/frends-companion/compare/frends-companion-developer--v0.8.2...frends-companion-developer--v0.8.3
[0.8.2]: https://github.com/wijnand-gritter/frends-companion/compare/frends-companion-developer--v0.8.1...frends-companion-developer--v0.8.2
[0.8.1]: https://github.com/wijnand-gritter/frends-companion/compare/frends-companion-developer--v0.8.0...frends-companion-developer--v0.8.1
[0.8.0]: https://github.com/wijnand-gritter/frends-companion/compare/frends-companion-developer--v0.7.0...frends-companion-developer--v0.8.0
[0.7.0]: https://github.com/wijnand-gritter/frends-companion/compare/frends-companion-developer--v0.5.0...frends-companion-developer--v0.7.0
[0.5.0]: https://github.com/wijnand-gritter/frends-companion/releases/tag/frends-companion-developer--v0.5.0
