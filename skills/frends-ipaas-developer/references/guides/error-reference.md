# Guide: error reference

A symptom-indexed lookup. Search this page for the exact error text or the symptom, apply the fix,
and read the linked file when the cause is not obvious. Entries come from our own references
(confirmed on a tenant where the linked file says so) and from the Frends common errors and FAQ
page (docs). Numbers are stable: add new entries at the end of a group with the next free number.

For reading a Process Instance and the log levels, see [debugging.md](debugging.md).

## Compile and validation

| No. | Symptom or error text | Cause | Fix | Read |
| --- | --- | --- | --- | --- |
| E01 | `error CS0165: Use of unassigned local variable 'frends_returnVar_<shapeId>'` | `#result[X]` read after branches rejoin, where X ran on one branch only; a runtime guard does not help | Assign the value to a `#var` on the branch that produces it and read `#var` after the join | [result-reference-scope](../expressions/result-reference-scope.md) |
| E02 | `Cannot use a #-reference if isn't declared yet, or if there is no previous step.` | A bare `#result` after a shape that produces no result, such as Signal Resume, or a moved shape | Name the shape: `#result[Get order]` or `#var.order` | [reference-syntax](../expressions/reference-syntax.md), [signal-resume](../shapes/signal-resume.md) |
| E03 | `CS0103: The name 'frends_variable_<sourceId>' does not exist in the current context` | A Visual Data Mapper inside a Scope uses a source outside that Scope | Put a source in the same Scope, such as an Assign Variable shape, and map from it | [visual-data-mapper](../shapes/visual-data-mapper.md) |
| E04 | `CS1061: 'Result' does not contain a definition for 'id'`, once per mapping | A mapper maps a Task's whole result object while the schema describes the body | Add an Assign Variable shape with `#result[HTTP Request].Body` and the body schema, and map from it | [visual-data-mapper](../shapes/visual-data-mapper.md) |
| E05 | `MISSING_SCHEMA` from `validate_process` | The mapper's source has no source schema | `process_set_source_schema` on the source shape id before `process_add_vdm` | [visual-data-mapper](../shapes/visual-data-mapper.md) |
| E06 | "Schema is not valid JSON" | A target schema given as `#var.targetSchema`; the schema has no expression mode | Paste the literal schema, or chain from another mapper | [visual-data-mapper](../shapes/visual-data-mapper.md) |
| E07 | CS8030 in a Code shape | The shape returns a value while assignment is off | Turn on assignment with a variable name, or drop the `return` value | [code-task](../shapes/code-task.md) |
| E08 | A `using` or library is refused in a Code shape | Code shapes cannot load namespaces Frends has not loaded | Write a custom Task | [code-tasks](../expressions/code-tasks.md), [authoring](../tasks/authoring.md) |
| E09 | The editor refuses a shape or branch name | A double quote in the name (6.3.1 and later), or a duplicate Code shape name (6.3) | Rename; keep names unique across the Process | [node-naming](../process-file-format/node-naming.md) |
| E10 | "Inclusive decision nodes have to have a common joining point" | Branches of an Inclusive Decision end separately or join at a second gateway | Route every branch to one joining shape | [inclusive-decision](../shapes/inclusive-decision.md) |
| E11 | `Cannot implicitly convert type 'object' to 'Newtonsoft.Json.Linq.JArray'` | An expression returns `object` where a `JArray` is expected | Cast explicitly: `(JArray)#var.items` (docs) | [field-types](../expressions/field-types.md) |

## Run time

| No. | Symptom or error text | Cause | Fix | Read |
| --- | --- | --- | --- | --- |
| E12 | `RuntimeBinderException: Cannot convert type 'System.DateTime' to 'string'` | Json.NET turns an ISO date in trigger data or Shared State into `DateTime`; a blind `(string)` cast fails | Use the tolerant conversion pattern; never cast date-like values to `string` | [manual](../triggers/manual.md), [shared-state-task](../shapes/shared-state-task.md) |
| E13 | `The best overloaded method match for 'string.this[int]' has some invalid arguments` | A variable assigned in `json` mode is a string at run time | Assign `new JObject()` in `csharp` mode | [assign-variable](../shapes/assign-variable.md) |
| E14 | `Schema validation failed: Required properties are missing from object: ownerId.` | "Strict schema validation" is on and a required target field is unmapped | Map the field, or catch the failure in the Scope's Catch | [visual-data-mapper](../shapes/visual-data-mapper.md) |
| E15 | A failed run shows as successful and is missing from the Dashboard's failed list | The Catch branch ends at an end event instead of a Throw | End the catch branch with a Throw | [scope-and-catch](../shapes/scope-and-catch.md), [error-handling](error-handling.md) |
| E16 | A step shows a serialisation error as its result | The result threw while it was logged, such as a lazily evaluated query (6.4) | The step ran and only its log entry failed; materialise a lazy result, such as with `.ToList()`, if the value must show | [debugging](debugging.md) |
| E17 | `No source files found` or `RenameSourceFileBeforeTransfer - file not found` | Two instances of a File-triggered Process race for one file | Set "Maximum concurrent instances" to 1 on the trigger | [file](../triggers/file.md) |
| E18 | A File Trigger turns blue, then red | The Agent service account cannot read or write the watched directory | Grant the rights and restart the trigger | [file](../triggers/file.md) |
| E19 | `System.DivideByZeroException` in a Schedule Trigger | "Repeat" is on with an empty or zero interval | Set a non-zero repeat interval (docs) | [schedule](../triggers/schedule.md) |
| E20 | `System.OutOfMemoryException` | Large files read whole, verbose logging on a busy Process, or a leaking custom Task | Stream or batch the data, lower the log level, dispose objects in custom Tasks (docs) | [debugging](debugging.md), [anatomy](../tasks/anatomy.md) |
| E21 | Successful runs do not appear in the Instance list | The log level is Only errors | Expected; promote the values support needs, or use "Log everything for" while testing (docs) | [debugging](debugging.md) |
| E41 | `Unable to cast object of type 'Frends.ExecutableProcess.CaseInsensitivePropertyTree' to type 'System.Collections.Generic.IDictionary`2[System.String,System.String]'` | `#trigger.data.header` cast to a dictionary | Read a header by name, or serialise the tree with `JsonConvert` to list the names | [api](../triggers/api.md) |
| E42 | `Wrong parameter type JObject for HTTP result content. Expected one of: String` | An HTTP Return's content expression returns a `JObject` | End the expression with `.ToString()` | [return](../shapes/return.md) |
| E43 | 500 at run time after replacing an API trigger with an HTTP trigger, although `validate_process` passed | A shape still reads `#trigger.data.body.<field>`, which only the API trigger fills | Read `JObject.Parse((string)#trigger.data.httpBody)` in every shape | [http](../triggers/http.md), [api-route-switchover](api-route-switchover.md) |

## MCP route

| No. | Symptom or error text | Cause | Fix | Read |
| --- | --- | --- | --- | --- |
| E22 | 401, 403 or a token error from an MCP tool | Missing or expired access | Stop and discuss it with the person; repeated bad authentication can lock the account | [tooling-routes](tooling-routes.md) |
| E23 | A tool is missing, a connection error, or a 404 on a tool | The MCP server does not offer the operation | Move the operation to the Platform API route | [tooling-routes](tooling-routes.md) |
| E24 | Shapes overlap, a Foreach or Scope does not grow, a loop sits off the main lane | Shape-by-shape edits without `forceRelayout` | Send `forceRelayout: true` on the last mutation, then run the canvas arranger | [mcp-build-conventions](mcp-build-conventions.md), [canvas-layout-conventions](../process-file-format/canvas-layout-conventions.md) |
| E25 | The Signal Resume settings panel fails with a 404 "Could not find documentation for element type Signal resume" | The editor cannot load the shape's help text (6.4.0.1164) | Not a compile error; configure the shape with `process_add_signal_rehydration` | [signal-resume](../shapes/signal-resume.md) |
| E44 | `list_processes` and `list_process_drafts` do not show a Process created from API Management | `list_processes` returns deployed Processes only, and the new Process has no deployment or draft yet | Open it in the editor to create a draft, or deploy it to Development | [api-management](../concepts/api-management.md) |
| E45 | `get_overview` or `list_processes` misses an Environment, such as Production | The MCP token's user has no rights there; MCP works as that user, not as the person | Grant the rights to the MCP user, reconnect with `/mcp`, and retry; a change can take a minute to show | [tooling-routes](tooling-routes.md) |

## Platform API and import

| No. | Symptom or error text | Cause | Fix | Read |
| --- | --- | --- | --- | --- |
| E26 | 401 or 403 from a `frends-*.sh` script | Platform API not enabled, Entra ID app role or consent missing, or the IP is not allowlisted | Stop; check enablement, role, consent, allowlist and credentials with the person before a retry | [cli_tool_reference](cli_tool_reference.md) |
| E27 | `curl` exit code 35 | The SSL handshake fails, usually on a corporate VPN or SSL inspection such as Zscaler | Ask the person to check the VPN and inspection tooling; `FRENDS_VERIFY_SSL=false` is a last resort | [cli_tool_reference](cli_tool_reference.md) |
| E28 | `An exception handler must return to the same node as the source it's catching from.` | A Scope with a Catch breaks one of the four wiring rules, such as two shapes in the catch branch | Wrap the catch work in one Scope that flows to the same end event | [exception-handler-rules](../process-file-format/exception-handler-rules.md) |
| E29 | `All branches of decision node <id> must join at the same node.` | Gateway branches do not nest or rejoin properly | Let each branch end in its own Return or Throw, or rejoin at one node | [structured-flow-rules](../process-file-format/structured-flow-rules.md) |
| E30 | `Node name ... already used by another node` | Duplicate shape names, including inside Scopes | Make every name unique across the Process | [node-naming](../process-file-format/node-naming.md) |
| E31 | `Sequence contains no matching element` on import | A `LinkedTasks` key differs from the Process `UniqueIdentifier` | Key `LinkedTasks` by the Process `UniqueIdentifier` | [generation-checklist](../process-file-format/generation-checklist.md) |
| E32 | `Value cannot be null. (Parameter 'modifier')` on import | A Process import with `Modifier: null`, which only a template import accepts | Set a non-null `Modifier`; also `GraphJson: ""` | [templates-and-imports](../process-file-format/templates-and-imports.md) |
| E33 | "API Spec not found"; Processes listed under Unlinked processes | The API Trigger embeds the whole OpenAPI document | Embed only the one operation that Process implements | [openapi-spec-constraints](../triggers/openapi-spec-constraints.md) |
| E34 | `Could not add trigger '<route>' on agent <name>: Value cannot be null. (Parameter 'source')` | A schema in the embedded document has no literal `properties`, such as pure `allOf` | Give every reachable schema its own `properties` | [openapi-spec-constraints](../triggers/openapi-spec-constraints.md) |
| E46 | `The server url is already in use by other OpenAPI Specifications (<url>)` | The new spec's server URL overlaps an existing spec's, in any Environment | Use a sibling base path, or move the live operations with a bridge first | [api-management](../concepts/api-management.md), [api-route-switchover](api-route-switchover.md) |
| E47 | `Server url can not be modified` | A new version of a spec changes the server URL | Create a new spec instead | [api-route-switchover](api-route-switchover.md) |

## Agents and deployment

| No. | Symptom or error text | Cause | Fix | Read |
| --- | --- | --- | --- | --- |
| E35 | A deployment fails on a missing Environment Variable | A referenced `#env` has no value in the target Environment | Have the person set the value in the target Environment, then deploy again | [deployment](deployment.md), [environment-variables](../concepts/environment-variables.md) |
| E36 | A deployment fails on a Subprocess | The Subprocess is not deployed to the target Agent Group | Deploy the Subprocess first, then the parent | [deployment](deployment.md) |
| E37 | A 6.4 deployment refuses an old version | The version was compiled for .NET Framework 4.7.1 | Save a new version, which compiles for .NET 10 | [deployment](deployment.md) |
| E38 | `Method not found: ...` after a Frends upgrade | A custom Task was compiled against an older platform dependency | Rebuild the Task against the new platform's dependency versions (docs) | [packaging](../tasks/packaging.md) |
| E39 | `Cannot start service FrendsAgent$... Error 1053` | The required .NET runtime is missing on the Agent host | Check `dotnet --info`; install the Hosting Bundle and Desktop Runtime, rerun the installer (docs) | [agent-and-agent-group](../concepts/agent-and-agent-group.md) |
| E40 | The Agent is grey or offline; schedules do not fire | The Agent lost its Service Bus connection, or ports 5671 and 5672 are blocked | Restart the Agent service; add `;TransportType=AmqpWebSockets` to use port 443 (docs) | [agent-and-agent-group](../concepts/agent-and-agent-group.md) |

## Before you retry
1. Read the full error, including inner exceptions and every compile error that
   `validate_process` lists, not only the first one the editor shows.
2. Search this table for the exact text, then for the symptom.
3. Read the reference file of the shape, trigger or Task involved. Most fixes are already written
   down there.
4. Run at most three or four experiments, each changing one thing, such as a single field mode or
   one reference.
5. If the error persists, stop and summarise for the person: the exact error, what you tried, what
   each attempt changed, and what you would try next. A 401, 403 or token error goes straight to
   this step.

When a new error is solved, add it here with the next free number and a link to the file that
explains it.

## Source of truth
- `https://docs.frends.com/guides/general/common-errors-and-faq.md`
- The linked reference files, which carry their own sources and tenant confirmations.
