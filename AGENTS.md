# Agent Guidelines for useful-prompts

## Project Type
Reference library of AI prompts - Markdown files with YAML frontmatter. NO build/test/lint commands exist. Files deploy via shell scripts.

## Build/Test Commands
N/A - This is a content repository, not a running application. No npm/bundle/test/lint commands.

## Repository Structure
Every prompt/skill/command is maintained in **four parallel copies**, one per platform:

| Directory | Platform | Format |
| --- | --- | --- |
| `Github Copilot/Prompt Files/` | GitHub Copilot | `kebab-case.prompt.md`, frontmatter: `description` + `agent: agent` |
| `Github Copilot/Instructions/` | GitHub Copilot (auto-apply) | `kebab-case.instructions.md`, frontmatter: `description` + `applyTo` |
| `Cursor/Skills/<name>/SKILL.md` | Cursor | frontmatter: `name` + `description` + `disable-model-invocation: true` |
| `Claude Code/Skills/<name>/SKILL.md` | Claude Code | same shape as Cursor — usually a byte-identical copy |
| `opencode/skills/<name>/SKILL.md` | Opencode | frontmatter: `name` + `description` only (no `disable-model-invocation`, so the model can see and load them). Skills are not slash commands: users mention `@name` or pick from `/skills` |

**Note on GitHub Copilot frontmatter:** the key is `agent`, not `mode` — every current prompt file uses `agent: agent`. If you see `mode: agent` referenced anywhere, it's stale; don't reproduce it in new files.

## Code Style & Conventions
- **File naming**: `kebab-case.prompt.md` / `SKILL.md` under a `kebab-case/` folder
- **Frontmatter**: REQUIRED on ALL .md files — see the table above for the exact keys per platform
- **Quadruple-platform**: ALWAYS maintain ALL FOUR versions (Copilot, Cursor, Claude Code, Opencode) for every prompt/skill
- **Content sync**: Body content should be identical across all four versions except for frontmatter and, where genuinely necessary, tool-specific instructions. The `gh-pr-*` skills fetch PR data with the `gh` CLI only on every platform (no GitHub MCP or VS Code GitHub PR extension tools, which don't work reliably); Copilot's versions additionally avoid `gh pr diff`, which crashes VS Code, and diff with `git diff origin/<base>...origin/<head>` instead. The review and checklist skills' "How to launch them on this platform" paragraph (under "Large Reviews: Parallel Subagents") is also per-platform, because each tool launches subagents differently: Claude Code's `Agent` tool, Cursor's subagents, Copilot's `runSubagent` tool, and opencode's Task tool with the `general` subagent. Don't add `tools:` frontmatter to Copilot prompt files to enable subagents: it replaces the default tool list. The security checklists' "Independent Verification" step reuses that same launch paragraph, so it needs no per-platform text of its own. `address-pr-comments` Step 5 names the installed path of `local-code-review` on each platform (`~/.cursor/skills/...`, `~/.claude/skills/...`, Copilot's prompts dir, `~/.config/opencode/skills/...`), because on Cursor and Claude Code `local-code-review` has `disable-model-invocation: true` and so can't be invoked by the agent (and Copilot prompt files can't be invoked as tools); it must read the file and follow it. Opencode keeps the same step so the bodies stay in sync
- **Shared bodies**: `security-review-checklist` and `gh-pr-security-review-checklist` share one body from "Review Method" through "Suggested Scanners" (including "Wildcard Questions"), plus "Severity Guide" and "Sources"; keep those sections identical across both variants and all four platforms
- **Attribution**: when a skill adapts ideas from an external project, credit it (with its license and copyright line) in the skill's `## Sources` section and in the README's Acknowledgments, e.g. the security checklists credit Cloudflare's [security-audit skill](https://github.com/cloudflare/security-audit-skill) (MIT License). Paraphrase and adapt; don't copy text wholesale
- **Opencode arguments**: Opencode skills get no `$ARGUMENTS` substitution, so don't add placeholders; word the step to read the PR number, file path, etc. from the user's message. Refer to other skills as `@name`, not `/name`
- **Opencode invocation**: Opencode skills omit `disable-model-invocation: true`, which in Opencode hides a skill from the model's skill list, so the skills wouldn't show as available in a session. It was never a safety control anyway: the `skill` tool can still load a hidden skill by ID (checked in v2.4.3). So skills that post or create things must ask for approval in their own steps. The exception is `address-pr-comments`, which by design posts replies and resolves threads without approval, and asks only if the model loaded it without the user's request
- **Naming**: the local code review skill is named `local-code-review` (folder/file and invocation name) across all four platforms, including Claude Code, to avoid colliding with Claude Code's own review tooling
- **Deprecation**: Move deprecated files to `deprecated/` subfolder (see `Github Copilot/Prompt Files/deprecated/`) - NEVER delete. Retired chat modes/agents (Beast Mode, Principal Engineer) live in the top-level `deprecated/` tree, which mirrors their original paths (`deprecated/Github Copilot/Chat Modes/`, `deprecated/opencode/agent/`). The install and import scripts no longer handle chat modes or agents, so nothing under it is installed
- **Git patterns**: Most prompts start with `git diff HEAD` to analyze changes
- **Priority emojis**: Code reviews use 🟣 CRITICAL, 🔴 HIGH, 🟡 MEDIUM, 🟢 LOW
- **Documentation**: `README.md` MUST be kept in sync with every change to this repo — not just new prompts. Any change to file structure, scripts (e.g. `install-*.sh`), directory layout, or available commands requires a matching `README.md` update in the same change. When creating/updating a prompt specifically, also update the root `README.md` table and this file for discoverability

## Deployment & Installation
- Copilot: `./scripts/install-copilot.sh` → `~/Library/Application Support/Code/User/prompts` (macOS)
- Cursor: `./scripts/install-cursor.sh` → `~/.cursor/skills/`
- Claude Code: `./scripts/install-claude.sh` → `~/.claude/skills/`
- Opencode: `./scripts/install-opencode.sh` → `~/.config/opencode/skills/` (also offers to delete command files in `command/` or `commands/` that share a skill's name, whoever created them)
- All platforms at once: `./scripts/install-all.sh` runs every `install-*.sh` script in sequence

## Importing New Skills (reverse direction)
The `import-*.sh` scripts (sharing helpers from `scripts/import-lib.sh`) go the other way: they scan a platform's global config dir for skills/prompts not yet tracked in this repo, copy the new item into its canonical directory, and auto-generate best-effort ports to the other three platforms (frontmatter translated, body copied as-is).
- `./scripts/import-claude.sh` ← `~/.claude/skills/`
- `./scripts/import-cursor.sh` ← `~/.cursor/skills/` (also imports `~/.cursor/rules/*.mdc` → `Cursor/rules/`, Cursor-only, no porting — rules have no established equivalent on the other three platforms yet)
- `./scripts/import-copilot.sh` ← `~/Library/Application Support/Code/User/prompts`
- `./scripts/import-opencode.sh` ← `~/.config/opencode/skills/`

The helpers read `description` with Ruby's YAML parser and quote it when writing (`yaml_quote` / `yaml_scalar` in `import-lib.sh`), so don't write frontmatter values with a bare `echo`. The canonical copy is `cp`'d verbatim and isn't validated. When hand-writing a `description` that contains double quotes, wrap it in single quotes and double any apostrophes.

Auto-generated ports are a first draft only — always hand-review for tone and the platform-specific exceptions noted above, then update `README.md` and this file.

## See Also
- Full project documentation: `.github/copilot-instructions.md`
- Usage examples & architecture: `README.md`
