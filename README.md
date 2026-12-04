# frends-companion-developer

This plugin turns Claude Code into a Frends developer who already knows the platform. It writes
correct expressions and Code Tasks, designs BPMN processes shape by shape, generates process files
you can import, and drives the Frends Platform API from your terminal.

The reason it exists: generic C# and BPMN knowledge gets Frends wrong. Ask any model to write a loop
or reference an earlier result and it invents syntax. The bundled `frends-ipaas-developer` skill
carries the real vocabulary and the traps, verified against Frends 6.2 exports and checked against
Frends 6.3 up to 6.3.2: the release notes and a live 6.3.2 tenant.

This repository is both the plugin and its marketplace, `frends-companion`.

## Before you start

You need Claude Code, either in the terminal or in the desktop app (including Cowork).

The skill itself needs nothing else. The Platform API tools are shell scripts and the process
generator is a Python script, so if you want those, install these once:

| Tool | macOS | Windows |
|---|---|---|
| bash | preinstalled | comes with [Git for Windows](https://gitforwindows.org/), or use WSL |
| curl | preinstalled | preinstalled on Windows 10 and later |
| jq | `brew install jq` | `winget install jqlang.jq`, or [jqlang.github.io/jq](https://jqlang.github.io/jq/download/) |
| Python 3.9 or newer | preinstalled, or `brew install python` | [python.org/downloads](https://www.python.org/downloads/), tick "Add python.exe to PATH" |

The Python side uses the standard library only, so there is nothing to pip install. On Windows, run
the shell scripts from Git Bash or WSL rather than PowerShell.

Check them:

```bash
bash --version
curl --version
jq --version
python3 --version
```

## Install

### In the terminal

```bash
claude plugin marketplace add wijnand-gritter/frends-companion
claude plugin install frends-companion-developer@frends-companion
```

The repository is public, so git needs no token. The same commands work inside a session as
`/plugin marketplace add ...` and `/plugin install ...`.

Moving from the GitLab install: remove it first, so the two copies do not fight over the same skills.

```bash
claude plugin uninstall frends-companion-developer@conclusion
```

Restart Claude Code, then follow [Set up](#set-up).

### In the desktop app or Cowork

Add the same marketplace from the app. Open Customize, then Plugins, choose Add marketplace and
enter `wijnand-gritter/frends-companion`. The `frends-companion` marketplace then lists one plugin,
`frends-companion-developer`; install it from there. The plugin is then available in every chat and
desktop session on your account.

#### Offline fallback: upload a `.plugin` file

Use this only when the app cannot reach GitHub, for example on a locked-down network. A `.plugin`
file is a zipped plugin directory under a different extension. This repository is the plugin
directory, so package its root:

```bash
git clone https://github.com/wijnand-gritter/frends-companion.git
cd frends-companion
zip -r ~/frends-companion-developer.plugin . -x ".git/*" -x "*.DS_Store" -x "*__pycache__*"
```

On Windows, right-click the folder, choose Send to, then Compressed folder, and rename the resulting
`.zip` to `.plugin`.

Share the file in a chat, or ask Claude in a Cowork session to package and deliver it. It arrives as
a card with an accept button, and accepting saves it to your account for every chat and desktop
session afterwards.

### Keeping it up to date

Git is the master copy. Both marketplace installs, in the terminal and in the desktop app, follow
it.

The terminal updates in the background and applies at your next session. To pull now:

```bash
claude plugin update frends-companion-developer
```

In the desktop app, update the plugin from Customize, then Plugins.

An uploaded `.plugin` file freezes at the moment you packaged it, so re-package and accept again
when this plugin changes.

### Trying it without installing

```bash
claude --plugin-dir /path/to/frends-companion
```

An install of the old `fc-integration` plugin from this repository's earlier layout fights over the
same skill. Remove it with `claude plugin uninstall fc-integration@frends-companion`, then
`claude plugin marketplace update frends-companion`.

## Set up

Installing gives you the skills. To work on a tenant you also need a workspace and at least one
route to the tenant. Each step is independent: with only a workspace, the plugin generates files you
import yourself.

### 1. Create a workspace

Run once, in any Claude Code session:

```
/frends-companion-developer:new-workspace
```

It copies the project template to a dedicated folder you choose (your User Template) and writes a
global `/frends-init` command. The User Template holds no credentials and no project work: everything
in it is copied into every workspace. Then, per tenant, open an empty folder and run:

```
/frends-init
```

It asks for the tenant and writes it into the workspace's `CLAUDE.md`, next to the route order and
safety rules, a `house_standards.md` for your own conventions and the folders for exports and
feedback. Each workspace gets its own MCP registration and its own `.env`, so ten tenants mean ten
workspaces that cannot reach each other's tenant. Start Claude Code from that folder when you work on
that tenant.

### 2. Connect the Frends MCP server (recommended)

The MCP route lets Claude build, validate and deploy drafts directly in the tenant. It needs
Frends 6.3.2 or later.

| Step | Where |
|---|---|
| Ask Frends Support to enable Frends MCP for the tenant; `https://<tenant>.frendsapp.com/mcp` answers 405 in a browser once it is on | [How to connect an AI client to Frends MCP](https://docs.frends.com/reference/frends-mcp/how-to-connect-an-ai-client-to-frends-mcp) |
| Create a Platform Application under API / MCP Applications in your user menu and issue a token, with only the scopes you need (`process:view`, add `process:edit` and `process:deploy` for building and deploying) | [Frends MCP permissions](https://docs.frends.com/reference/frends-mcp/frends-mcp-permissions) |
| Register the server for the workspace, in your own terminal, from the workspace folder | below |

```bash
bash <skill-base>/scripts/frends-mcp-connect.sh <tenant>
```

The script asks for the token without showing it and registers the server `frends` with local
scope. Claude Code keeps that registration, token included, in `~/.claude.json` under this folder
only, so each workspace reaches its own tenant and nothing is copied by `/frends-init`. Run it in a
terminal rather than through Claude or the `!` prefix, so the token stays out of the conversation.
Start Claude Code in the folder afterwards and check with `/mcp`. For a new token, run it again with
`--replace`.

A Frends connector added in claude.ai, and the connection of Frends' own `frends` plugin (which reads
`FRENDS_MCP_URL` and `FRENDS_MCP_TOKEN` from your shell), serve every folder on your account and so
reach one tenant from all of them. They suit a developer with one tenant. With several, remove the
claude.ai connector and leave those variables unset: the workspace `CLAUDE.md` tells Claude to use
only `mcp__frends__*` tools.

Claude Desktop's Code tab is Claude Code and uses the same registrations per folder. Desktop chat has
no folders. It uses claude.ai connectors and the local servers in
`~/Library/Application Support/Claude/claude_desktop_config.json` (Settings, Developer, Edit Config).
Frends documents the second route: one `mcpServers` entry per tenant that runs `mcp-remote` with the
tenant's own token. Edit the file yourself, because it holds the tokens, and restart Claude Desktop.

```json
{
  "mcpServers": {
    "frends-ict": {
      "command": "npx",
      "args": ["-y", "mcp-remote", "https://<tenant>.frendsapp.com/mcp",
               "--header", "Authorization:${FRENDS_AUTH}"],
      "env": { "FRENDS_AUTH": "Bearer <token for this tenant>" }
    }
  }
}
```

On macOS the command is `npx` (Node.js required); the Frends example uses `npx.cmd`, which is for
Windows. The token sits in `env` so the space in `Bearer <token>` stays out of the arguments. A token
issued by another tenant gets a 401, and repeated 401s can lock the account. Name each entry after
its tenant and switch on only the one you need in each conversation. These servers load only in
Desktop chat; Claude Code keeps using the workspace's own `frends` server.

### 3. Set up the Platform API (optional)

The Platform API covers what MCP does not: tags, templates, API specifications, batch exports,
Environment Variable values per environment and instance housekeeping. It also works on tenants
without MCP.

| Step | Where |
|---|---|
| Register an Entra ID application, give it the Administrator app role with admin consent, and ask Frends Support to allowlist your IP address | [How to enable the Frends Platform API](https://docs.frends.com/reference/frends-platform-api/how-to-enable-frends-platform-api) |
| In the workspace, run `/frends-companion-developer:connect`: it detects the routes, creates `.env`, fills the Environment and Agent Group ids from MCP when available, and asks for the tenant and Entra values | [Commands](#commands) |
| Paste the client secret into `.env` yourself; Claude never reads or writes it | |
| Check the setup with the read-only smoke test | `bash <skill-base>/scripts/frends-smoke-test.sh` |

Private Application tokens do not work for the Platform API; it accepts Entra ID tokens only.

### 4. Start working

Open Claude Code in the workspace and describe what you want: "build a Process that ...", "review
this export", "why does this Process fail in Test". The plugin picks the route per task and names
it in its reply. Promoting, deploying, running and importing Tasks only happen after you confirm.

## What you get

The skill loads by itself. Mention a process, a subprocess, a trigger, an agent group or a `#result`
expression and it is there, so there is nothing to invoke.

With it, Claude can:

- Work through the Frends MCP server first, the Platform API second and generated files last,
  choosing per operation and saying which route it took. With Frends' own `frends` plugin installed,
  its skills run the MCP build, review, diagnose and run workflows and the companion adds your house
  standard, its conventions overlay, the API and file routes and the reviewer.
- Design a BPMN 2.0 process flow shape by shape, and write the C# expressions and Code Tasks inside
  it.
- Build custom C# tasks from the official `dotnet new frends-task` template: identity, de-branding,
  the task contract, documentation, tests, security, versioning and packaging.
- Generate a process JSON file you can import into Frends straight away, when no MCP server is
  available.
- List, pull and push processes, tags, templates and API specifications over the Platform API.
- Deploy a process to an agent group, activate or deactivate its trigger, and run it.
- Query process instances when something failed, read and set environment variables, and inspect
  agent groups.

The `frends-reviewer` skill reviews a process export, an API process or a custom task against the
rules: the import wiring the parser enforces, and the Frends best practices collection. It runs a
checker script, adds the checks a person has to make, and reports findings with a rule id, a
severity and a fix. Point it at your own standard through `house_standards.md` in your workspace;
your conventions then replace the baseline.

The `frends-canvas-arranger` agent runs after every build, and after every change that adds, removes
or rewires shapes, on every route. An edit to shape parameters only is checked by validation. It checks that
every shape is wired and tidies the layout: in a generated file it sets the coordinates itself, and
in an MCP draft it reads the diagram, asks the builder for a relayout and checks the result. This
matters because a Process that validates can still be unreadable on the canvas.

## Commands

| Command | What it does |
|---|---|
| `/frends-companion-developer:connect` | Detects the MCP and Platform API routes, creates `.env` and fills the non-secret values; you add the client secret |
| `/frends-companion-developer:new-workspace` | Copies the project template to a dedicated folder, refuses a folder that has been used as a workspace, and writes a global `/frends-init` that asks for the tenant |
| `/frends-companion-developer:clean` | Removes development artefacts, keeps the folder structure |

Run `new-workspace` once. After that, `/frends-init` scaffolds a workspace for one tenant in an empty
directory. Re-run `new-workspace` later and Claude merges the update into your template, keeping the
preferences you set.

## What is inside

```
.claude-plugin/plugin.json   the manifest
commands/                    the three slash commands
agents/                      frends-canvas-arranger
skills/frends-ipaas-developer/
  references/                concepts, triggers, shapes, expressions, tasks, guides,
                             process-file-format, one folder per entity
  scripts/                   eleven Platform API tools, `.env` setup, live smoke and write tests,
                             an API drift check and the process generator
skills/frends-reviewer/
  references/                rule catalogue, custom task checklist, house standards, report format
  scripts/                   review_process.py, the automatic checks
template/                    what new-workspace copies into your workspace
changes/                     one fragment per pull request
```

References are split by entity so extending them is obvious: a new trigger is a new file in
`references/triggers/`, and nothing else moves. `skills/frends-ipaas-developer/CONTRIBUTING.md`
explains the shape each file follows.

## Credentials

The Platform API tools read a `.env` holding your Entra ID client id and secret, the application ID
URI, the Azure tenant, your Frends tenant name and the agent group ids. They source that file inside
bash and exchange it for a short-lived bearer token. Claude runs the tools without ever reading the
secrets.

The template's `.claude/settings.json` blocks reading `.env*`. Treat that as a convenience, not a
security boundary. Your `.env` is plaintext on your disk, so use file permissions if you need real
isolation.

## Reaching the Platform API

Frends does not enable the Platform API for you: see [Set up the Platform API](#3-set-up-the-platform-api-optional)
and [How to enable the Frends Platform API](https://docs.frends.com/reference/frends-platform-api/how-to-enable-frends-platform-api).
Until that is done the tools cannot connect, however correct your `.env` is.

Once enabled, each script posts to `https://login.microsoftonline.com/<azure-tenant>/oauth2/token`
with `grant_type=client_credentials`, then calls `https://<tenant>.frendsapp.com/api/v1/...` with the
bearer token it gets back.

`skills/frends-ipaas-developer/references/guides/cli_tool_reference.md` documents every script.

## Maturity

The knowledge works against Frends 6.2, 6.3 (6.3.0 to 6.3.2) and 6.4 (6.4.0). The serialisation
spec under `references/process-file-format/` is confirmed against real 6.2 exports, which import into
6.3 tenants, and the Visual Data Mapper encoding against an MCP draft on 6.4.0.1164. The 6.3.0 to
6.3.2 and 6.4.0 release notes are folded into the references they affect, and the .NET 10 and C# 14
support was validated on a 6.3.2 tenant through the Frends MCP server. The Platform API scripts are
not yet checked against the 6.4 OpenAPI document.

The Platform API scripts are checked against the 6.3.2 OpenAPI document and ran against a live 6.3.2
tenant: `frends-smoke-test.sh` covers the reads, `frends-write-test.sh` the import, tags, deploy,
activation, run, acknowledge and Environment Variable values on a throwaway Process. Each script
header lists what is confirmed and what has not run yet.

## Contributing

Run `bash scripts/check.sh` before you push. It validates the manifests, SemVer, the shell and
Python syntax, and every relative Markdown link. `git config core.hooksPath scripts/githooks` makes
git run it on every push. GitHub Actions runs the same script on every pull request.

Then open a pull request.

[RELEASING.md](RELEASING.md) covers cutting a version.

## Standing

This is a community project by integration developers at Conclusion. Frends neither endorses nor
supports it, no SLA covers it, and "Frends" belongs to its owner. Use it as-is.

MIT licensed, see [LICENSE](LICENSE).
