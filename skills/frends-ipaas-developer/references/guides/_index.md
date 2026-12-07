# Guides — index

Cohesive workflow essays. Entity-specific detail lives in the entity files; guides tie them together.

| File | What / when to read |
| --- | --- |
| [best-practices.md](best-practices.md) | The default conventions: the Frends best practices collection plus facts from the Frends guides. |
| [tooling-routes.md](tooling-routes.md) | MCP, Platform API or files per operation; detection, fallback, boundaries; working with the `frends` plugin. |
| [mcp-build-conventions.md](mcp-build-conventions.md) | House rules mapped onto the MCP process builder parameters; MCP gaps. |
| [bpmn-modeling.md](bpmn-modeling.md) | Designing a correct, readable flow; a worked example. |
| [subprocess-extraction.md](subprocess-extraction.md) | When a chunk should become a Subprocess - the extract/keep checklist and the deploy-order tax. |
| [testing-endpoints.md](testing-endpoints.md) | Calling a deployed HTTP or API trigger with `frends-endpoint-test.sh`, and reading the answer. |
| [error-handling.md](error-handling.md) | Outcome to end shape, the visible-failure catch pattern, loops, retry, the unhandled-error hook. |
| [native-shapes-first.md](native-shapes-first.md) | Build default: logic in Tasks, shapes and data; a Code shape only for one action nothing else expresses. |
| [code-shape-style.md](code-shape-style.md) | House C# style for Code shapes: full-word naming, sparse why-comments, formatting. |
| [deployment.md](deployment.md) | Promotion path, version rules, the two deploy prerequisites. |
| [api-route-switchover.md](api-route-switchover.md) | Moving a live API endpoint to another spec or base path without downtime, with a temporary HTTP trigger. |
| [debugging.md](debugging.md) | Reading Process Instances; log levels and log settings. |
| [error-reference.md](error-reference.md) | Symptom-indexed lookup of known errors: cause, fix, file to read. |
| [cli_tool_reference.md](cli_tool_reference.md) | The Platform API `frends-*.sh` tools and workflows. |
| [staying-current.md](staying-current.md) | How to query live docs and source when this skill is silent. |

Custom Task authoring moved to its own folder: [../tasks/](../tasks/).
