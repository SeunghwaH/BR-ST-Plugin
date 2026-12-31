# B&R ST Plugin (Multi-LLM Distribution)

A shareable **IEC 61131-3 Structured Text (ST)** engineering skillset for **B&R Automation Studio**, built on **PLCopen** foundations with **B&R Coding, Library Design, and Application Design guidelines** taking strict precedence.

Packaged for **Antigravity**, **Claude Code**, and **OpenAI Codex**.

## Directory Structure

```text
BR-ST-Plugin/
├── src/                      # Single Source of Truth (edit skills, rules, and logo here)
│   ├── rules/AGENTS.md
│   ├── assets/logo.png
│   └── skills/
├── scripts/
│   ├── sync.ps1              # Windows PowerShell sync & verification script
│   └── sync.sh               # macOS/Linux Bash sync & verification script
├── .github/workflows/
│   └── verify-sync.yml       # CI check ensuring all 3 targets stay in sync with src/
├── Antigravity/
│   └── br-automation-st/     # plugin.json + synced rules/AGENTS.md, assets/logo.png, skills/
├── Claude code/
│   └── br-automation-st/     # .claude-plugin/plugin.json + synced CLAUDE.md, skills/
└── Codex/
    └── br-automation-st/     # .codex-plugin/plugin.json + synced AGENTS.md, assets/logo.png, skills/
```

## Development & Sync Workflow

Always edit shared skills, rules, or assets under `src/` (only tool-specific `plugin.json` and `README.md` files are edited directly in each distribution folder), then run the sync script to update all three targets:

```powershell
# Windows (PowerShell)
.\scripts\sync.ps1
.\scripts\sync.ps1 -Check
```

```bash
# macOS / Linux
./scripts/sync.sh
./scripts/sync.sh --check
```

The `--check` / `-Check` mode verifies that `Antigravity/`, `Claude code/`, and `Codex/` match `src/` byte-for-byte with no stale files and share the same `version` across all three `plugin.json` manifests. GitHub Actions runs this check automatically on every push and pull request.

## Bundled Skills (Identical Across All 3 Tools)

| Skill | Focus |
| :--- | :--- |
| `br-st-coding` | ST naming, casing, allowed abbreviations, `(* ... *)` file headers, `(**)` `.var`/`.typ` grouping, tab & branch line-breaking style, and clean ST practices. |
| `br-library-design` | PLCopen + B&R `Enable`/`Execute` Function Block design, 3-zone pin ordering, `Internal` state structs, 32-bit customer `StatusID`, `{REDUND_*}` pragmas, and ST templates. |
| `br-application-architecture` | Automation Studio Logical/Configuration View layout, `Main.st` + `Act*.st` decomposition, `Cmd`/`Par`/`Status` interfaces, task classes, and mapp Technology rules. |
| `br-st-code-review` | 4-tier ST audit checklist and PLCopen-to-B&R refactoring guide. |

## Quick Install by Tool

### 1. Antigravity
Copy `Antigravity/br-automation-st/` into your global plugins folder (or `<workspace>/.agents/plugins/`):
```bash
cp -R "./Antigravity/br-automation-st" ~/.gemini/config/plugins/
```

### 2. Claude Code
Load directly as a plugin or copy the skills globally:
```bash
# Run directly with plugin
claude --plugin-dir "./Claude code/br-automation-st"

# Or install skills globally
mkdir -p ~/.claude/skills
cp -R "./Claude code/br-automation-st/skills/"* ~/.claude/skills/
```

### 3. OpenAI Codex
Install into Codex's standard `.agents/skills` directory (globally or per-repo), or load `./Codex/br-automation-st` via `.codex-plugin/plugin.json`:
```bash
mkdir -p ~/.agents/skills
cp -R "./Codex/br-automation-st/skills/"* ~/.agents/skills/
```

---
Developer: **Seunghwa Hyun**

## License

MIT License. See [LICENSE](./LICENSE).
