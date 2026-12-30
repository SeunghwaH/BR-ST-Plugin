# B&R Automation ST — OpenAI Codex Plugin

An **OpenAI Codex** compatible plugin and Agent Skills bundle for IEC 61131-3 Structured Text (ST) development in B&R Automation Studio, based on **B&R** and **PLCopen** guidelines (with B&R taking precedence).

## Included Components

- `.codex-plugin/plugin.json` — Codex plugin manifest (portable Agent Plugins schema)
- `AGENTS.md` — Standing precedence & style rules for Codex sessions
- `assets/logo.png` — Plugin icon
- `skills/`
  - `br-st-coding/` — ST naming, formatting, comments, `.var`/`.typ` layout, and coding practices
  - `br-library-design/` — PLCopen + B&R `Enable`/`Execute` FB design, 32-bit `StatusID`, `{REDUND_*}` pragmas, and ST templates
  - `br-application-architecture/` — Automation Studio Logical/Configuration View layout, `Main.st` + `Act*.st`, `Cmd`/`Par`/`Status`, and mapp rules
  - `br-st-code-review/` — 4-tier ST code audit and PLCopen-to-B&R migration checklist

## Installation & Usage

### Option 1: Install Skills Globally for Codex (`~/.agents/skills`)
```bash
mkdir -p ~/.agents/skills
cp -R "./br-automation-st/skills/"* ~/.agents/skills/
```

### Option 2: Install Per-Repository (`.agents/skills` + `AGENTS.md`)
Copy `skills/*` into `<your-project>/.agents/skills/` and copy `AGENTS.md` to `<your-project>/AGENTS.md` so Codex discovers all four skills and applies the standing rules automatically for every contributor.

### Option 3: Register as a Codex Plugin Bundle
Point your Codex plugin directory or local marketplace entry to `./br-automation-st` (uses `.codex-plugin/plugin.json`).
