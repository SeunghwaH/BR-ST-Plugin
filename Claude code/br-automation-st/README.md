# B&R Automation ST — Claude Code Plugin

A **Claude Code** plugin providing IEC 61131-3 Structured Text (ST) coding, Function Block library design, Automation Studio application architecture, and code review skills based on **B&R** and **PLCopen** guidelines (with B&R taking precedence).

## Included Components

- `.claude-plugin/plugin.json` — Claude Code plugin manifest
- `CLAUDE.md` — Scoped standing precedence & style rules (optional copy to your project root or `~/.claude/CLAUDE.md`)
- `skills/`
  - `br-st-coding/` — ST naming, formatting, comments, `.var`/`.typ` layout, and coding practices
  - `br-library-design/` — PLCopen + B&R `Enable`/`Execute` FB design, 32-bit `StatusID`, `{REDUND_*}` pragmas, and ST templates
  - `br-application-architecture/` — Automation Studio Logical/Configuration View layout, `Main.st` + `Act*.st`, `Cmd`/`Par`/`Status`, and mapp rules
  - `br-st-code-review/` — 4-tier ST code audit and PLCopen-to-B&R migration checklist

## Installation & Usage

### Option 1: Load directly as a Claude Code Plugin
```bash
# Validate the plugin layout
claude plugin validate "./br-automation-st"

# Launch Claude Code with this plugin enabled
claude --plugin-dir "./br-automation-st"
```

### Option 2: Install Skills Globally (User Scope)
```bash
mkdir -p ~/.claude/skills
cp -R "./br-automation-st/skills/"* ~/.claude/skills/
```
Optionally append or copy `CLAUDE.md` into your Automation Studio project repository root so Claude Code applies the `B&R > PLCopen` precedence rule automatically in every session.
