---
description: Set up your Frends User Template and generate the global /frends-init command
---

Set up the user's personal Frends project template (the User Template) and generate the global `/frends-init` command, which scaffolds one workspace per tenant from it.

Everything in the User Template is copied into every new workspace. So it holds the Reference Template and the user's own conventions, and nothing that belongs to one tenant: no `.env`, no tokens, no exports and no project work.

## Rules

- Never ask for, read, write or echo `FRENDS_CLIENT_SECRET` or an MCP token.
- Never create `.env` in the User Template. Credentials are set up per workspace, with `/frends-companion-developer:connect` and `frends-mcp-connect.sh`.
- Never turn a workspace that has been worked in into the User Template.

## Steps

1. Ask where the User Template goes (AskUserQuestion, header "Template path"):

   | Option | Description |
   |---|---|
   | `~/frends-template` (Recommended) | a dedicated folder in the home directory |
   | `~/Desktop/frends-template` | on the Desktop |
   | Current directory | only when this folder is empty or already a User Template |

2. When the folder exists, check that it is a User Template. List it with `ls -A`, including `active-development/` and its subfolders. It may hold the Reference Template files (`.claude/`, `CLAUDE.md`, `README.md`, `house_standards.md`, `preferred_connections.md`, `.env.example`, `.gitignore`, `active-development/` with only `.gitkeep` files) and files the user added to customise the template. Stop when it holds any of these:

   | Found | Means |
   |---|---|
   | `.env` or `.env.local` | credentials of a tenant |
   | `.frends-token-cache*`, `.activity-log/` or `hook-logs/` | the folder has been used as a workspace |
   | files other than `.gitkeep` under `active-development/` | exports or run output |
   | folders the Reference Template does not have, such as an API project or a `tasks/` folder | project work |

   Tell the user what you found and propose a new, empty folder. When the user wants to keep this folder as the User Template, they move the tenant files out themselves; never delete them, and never read `.env`. Ask about anything you cannot place: the user decides whether it is a customisation.

3. Find the Reference Template:
   - Load the `frends-ipaas-developer` skill. Its base directory is `<install-path>/frends-companion-developer/<version>/skills/frends-ipaas-developer`.
   - Strip `/skills/frends-ipaas-developer` and append `/template`.
   - Check the path exists with `ls`. When it does not, ask the user where the plugin is installed.

4. Copy the Reference Template into the User Template:

   | User Template | Action |
   |---|---|
   | does not exist or is empty | create it and copy everything |
   | exists | preserve `preferred_connections.md` and custom files; update the folder structure, `.gitignore`, `.env.example`, `README.md`, `CLAUDE.md`, `.claude/settings.json`; ask on conflicts |

   Keep `{{FRENDS_TENANT}}` in `CLAUDE.md` as it is: `/frends-init` fills it in per workspace. Report what was updated and what was preserved.

5. Write `~/.claude/commands/frends-init.md`, with `{{USER_TEMPLATE_PATH}}` replaced by the User Template path. Leave `{{FRENDS_TENANT}}` and `<tenant>` as they are.

   ````markdown
   ---
   description: Create a Frends workspace for one tenant from your User Template
   allowed-tools: Bash
   ---

   Scaffold a Frends workspace for one tenant in the current directory, from the User Template.

   ## Pre-flight

   Stop and tell the user why when one of these fails:

   1. The User Template exists at {{USER_TEMPLATE_PATH}}.
   2. The current directory is not the User Template and is not inside a `.git` repository.
   3. The current directory is empty, apart from `.DS_Store`. `/frends-init` never adds to a folder that holds work.
   4. `ls -A {{USER_TEMPLATE_PATH}}` shows no `.env`, `.env.local` or `.frends-token-cache`. When it does, the User Template has been used as a workspace: ask the user to rerun `/frends-companion-developer:new-workspace`.

   ## Ask

   Ask for the tenant: the `<tenant>` in `https://<tenant>.frendsapp.com`, in lowercase letters, digits and hyphens.

   ## Execution

   ```bash
   rsync -av --exclude='.git' --exclude='.env' --exclude='.env.local' --exclude='.frends-token-cache*' \
     --exclude='.activity-log' --exclude='hook-logs' "{{USER_TEMPLATE_PATH}}/" .
   perl -pi -e 's/\{\{FRENDS_TENANT\}\}/<tenant>/g' CLAUDE.md
   grep -c 'FRENDS_TENANT}}' CLAUDE.md || true
   ```

   The count must be 0. When `CLAUDE.md` has no tenant section at all, the User Template predates per-tenant workspaces: ask the user to rerun `/frends-companion-developer:new-workspace`.

   ## Post-setup

   1. Load the `frends-ipaas-developer` skill.
   2. MCP: ask the user to run this in their own terminal, from this folder:

      ```bash
      bash <skill-base>/scripts/frends-mcp-connect.sh <tenant>
      ```

      It asks for the tenant's MCP token without showing it and registers the server `frends` for this folder only. Never run it yourself and never suggest the `!` prefix: the token must stay out of the conversation.
   3. Platform API, optional: run `/frends-companion-developer:connect` in the new session. It creates this workspace's own `.env`.
   4. Report the workspace folder and the tenant, and tell the user to start Claude Code in this folder after running the script: the workspace settings and the MCP server load at session start.
   ````

6. Report:
   - the User Template path, and that it holds no `.env`
   - `/frends-init` scaffolds a workspace for one tenant in an empty folder
   - per workspace: `frends-mcp-connect.sh <tenant>` for MCP, `/frends-companion-developer:connect` for the Platform API
   - rerun `/frends-companion-developer:new-workspace` to merge plugin updates into the User Template and regenerate `/frends-init`

## Notes

- The User Template lives outside the plugin, so plugin updates never overwrite it.
- Each workspace has its own `.env` and its own MCP registration. Rotating one tenant's secret or token touches that workspace only: `frends-mcp-connect.sh --replace <tenant>` for a new MCP token.
- A claude.ai Frends connector serves every folder on the account. With one workspace per tenant, remove it in claude.ai under Settings, Connectors, so no workspace can reach the wrong tenant.
