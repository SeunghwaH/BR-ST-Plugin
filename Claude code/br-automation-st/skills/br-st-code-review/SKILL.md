---
name: br-st-code-review
description: >-
  Audits, reviews, and refactors IEC 61131-3 Structured Text (ST) programs, IEC Actions
  (Act*.st), Function Block libraries, and B&R Automation Studio projects against PLCopen
  and B&R guidelines (with B&R taking strict precedence) and structured Automation Studio formatting conventions.
  Use when the user asks for a code review, guideline compliance check, bug hunt, or
  migration of generic IEC/PLCopen ST code to B&R standards.
---

# B&R Structured Text (ST) Code Review & Migration Audit

Use this skill whenever reviewing, auditing, or refactoring ST code (`.st`, `Act*.st`, `.var`, `.typ`, `.fun`) or Automation Studio project structures.

## 1. Review Principles

- **Focused Scope**: Review in ~200–400 LOC logical units when auditing large programs.
- **Constructive & Actionable**: Explain *why* each finding matters on a real PLC target (scan determinism, online download safety, multi-task preemption, maintainability) and provide drop-in compliant ST replacement code formatted in the user's preferred style.
- **Pragmatic**: Prioritize runtime bugs and clear B&R / PLCopen guideline violations; avoid unnecessary churn on clear, working domain logic. Do **not** flag Logical View file ordering (`.typ`, `.var`, `Main.st`, `Act*.st`) as an issue when reviewing, refactoring, or extending existing programs (prefer `.typ` → `.var` → `Main.st` → `Act*.st` only when scaffolding new programs).

---

## 2. 4-Tier Audit Checklist

### Tier 1 — Critical PLC Runtime & Determinism Bugs (Blocker)
- [ ] **Multiple or Conditional FB Calls**: Are stateful/asynchronous FBs (`TON`, `Mp*`, `MC_*`, `MT*`, custom `Enable`/`Execute` FBs) called inside `IF` or `CASE` branches, or called more than once per scan? *(Fix: Configure inputs in `CASE`, invoke `FbInstance();` unconditionally once below `END_CASE`.)*
- [ ] **Unsafe Edge Functions**: Are `EDGE`, `EDGEPOS`, or `EDGENEG` used inside `IF`/`CASE`/`FOR` blocks (or at all)? *(Fix: Replace with `Signal AND NOT OldSignal` + `OldSignal := Signal;` or cyclically called `R_TRIG`/`F_TRIG`.)*
- [ ] **`_EXIT` Lifecycle Hazards**:
  - Are **mapp Motion / ACP10 / ARNC0** FBs disabled or called in `_EXIT`? *(Blocker: stalls "Consistent installation" online download — remove from `_EXIT`!)*
  - Conversely, are **mapp Services** FBs (`MpAlarmX*`, `MpRecipe*`, `MpUserX*`), `TMP_alloc` memory, `FileOpen`, or `DevLink` handles left unreleased in `_EXIT`? *(Resource leak — release in `_EXIT`!)*
- [ ] **Multi-Task Global Write Race**: Is the same `g...` global variable written from more than one program/task?
- [ ] **Numeric & Floating-Point Pitfalls**:
  - Implicit integer/float division (`RealVar := UintVar / 2;`) or signed/unsigned mix (`Warning 1281`/`1292`)? *(Use explicit casts `INT_TO_REAL(...)`, `TIME_TO_UINT(...)`.)*
  - Direct `REAL`/`LREAL` equality `=` or `<>` comparison? *(Use `ABS(A - B) < TOLERANCE`.)*
- [ ] **Cycle-Time / Memory Fragmentation**: Any blocking `BusyWait` loops, blocking device opens, or cyclic `malloc`/`TMP_alloc` inside `_CYCLIC` or a cyclic FB?

### Tier 2 — PLCopen-to-B&R Precedence Overrides (High)
Check for generic IEC 61131-3 / PLCopen patterns that conflict with B&R guidelines:
- [ ] **Hungarian Notation Removal**: Strip data-type prefixes (`xExecute` -> `Execute`, `bEnable` -> `Enable`, `bIn`/`bOut` on standard pins -> `In`/`Out`, `iErrorID` -> `StatusID`, `udiTimeOut` -> `TimeOut`, `rSpeed` -> `Speed`). Keep **only** scope/IO prefixes: `g`, `di`, `do`, `ai`, `ao` (and virtual safety tags like `vSI_` where hardware-mandated).
- [ ] **`Enable` vs `Execute` Status Pins**:
  - Does an `Enable` (level-controlled) FB erroneously expose `Done`, `Valid`, or `InXxx`? *(Remove `Done`/`Valid`; use `Active` [mandatory], `Busy` [optional], `Error` [mandatory].)*
  - Does an `Execute` (edge-triggered) FB use `xAborted` instead of `CommandAborted`, violate top-to-bottom pin order (`Done`/`InXxx` -> `Busy` -> `Active` -> `CommandAborted` -> `Error` -> `StatusID`), or allow `Busy`/`Active` to stay `TRUE` simultaneously with `Done`/`Error`/`CommandAborted`?
  - Do `Execute`, `Update`, and handshake `Command` inputs handle **both** standard handshake and **1-cycle quick handshake** when reset early?
- [ ] **3-Zone FB Interface & `Internal` Encapsulation**:
  - Are FB pins grouped into Upper (Config/Control), Middle (Cyclic I/O), and Lower (User Commands with parameter directly above command)?
  - Are private FB variables encapsulated in `Internal : <FBName>InternalType`?
- [ ] **32-Bit `StatusID` Error Handling**:
  - Is `StatusID` (or `ErrorID`) a 32-bit `DINT` with **Customer bit 29 = `1`** (`16#E...` Error, `16#A...` Warning, `16#6...` Info), setting `Error := TRUE` **only** on Error severity (`11`)?
  - Are `StatusID` and `ErrorID` never mixed in the same library, and are inner library error codes mapped to the library's own constants rather than forwarded raw?
- [ ] **Library Naming & Redundancy**: Is library name ≤ 10 chars without reserved B&R prefixes (`Mp`, `MT`, `Mc`, `Ar`, `Co`, `Vi`), FB name `<LibName><FuncName>` ≤ 32 chars, and `.fun` annotated with `{REDUND_*}` + `{REDUND_UNREPLICABLE}` on pointers/references/handles?

### Tier 3 — Modularity & Application Architecture (Medium)
- [ ] **Action Decomposition (`Main.st` + `Act*.st`)**: Is `Main.st` kept clean as a high-level dispatcher (`// Action_ ...`) delegating domain subtasks to `Act*.st` files?
- [ ] **Top-Down Dependencies**: Does any lower-level module read state from a higher-level sequence (`gAutomatic.State`)?
- [ ] **Command Ordering**: Are parameters (`Par.*`) always assigned **before** `Cmd.* := TRUE`?
- [ ] **Module Interface & Local Copy**: Is inter-task/HMI communication encapsulated in a single `<Module>CtrlType` (`Cmd`, `Par`, `Status`) copied locally at the start/end of `_CYCLIC`, with a `Cmd.Enable` guard?
- [ ] **AS Project Hygiene**: `gMp*` `MpLink` naming, ≤ 10-char mapp config filenames (`AxMold.axis`), per-module `Sw*.sw`/`Io*.iom`/`Pv*.vvm`, `.uad` per module inside `Connectivity/OpcUA`, and `Module supervised = off` + `ModuleOk`/`ChOk` monitoring.

### Tier 4 — Preferred Comment, Line-Break & ST Expression Style (Polish)
- [ ] **File Headers & `.var`/`.typ` Grouping**:
  - `(* ... *)` file header banner present on `.st`, `.var`, `.typ`, `.fun` files.
  - `.var` and `.typ` declarations grouped by domain using `(**)` + `(*Section*)` blocks, `Type`/`Enum` suffixes, and inline `(*[unit] Description*)` comments.
- [ ] **Line-Breaking & Indentation**:
  - Tab (`\t`) indentation, ≤ 120 chars/line.
  - 1 blank line after `PROGRAM`/`ACTION`/`FUNCTION_BLOCK` headers and before `END_PROGRAM`/`END_ACTION`/`END_FUNCTION_BLOCK`.
  - **1 blank line at the end of every `IF` / `ELSIF` / `ELSE` / `CASE` branch body** (before `ELSIF`, `ELSE`, `END_IF;`), with consecutive closing `END_*` lines kept adjacent.
- [ ] **Comments & Clean Expressions**:
  - `//` comments above logical steps in `.st` (with tab-aligned `:=` and inline `//` channel labels reserved for hardware/bitwise mapping tables and lookup presets).
  - Max 4 levels of `IF` or `STRUCT` nesting, `AND` instead of nested `IF`s, direct Boolean assignments, no `= TRUE` / `= FALSE` in `IF` conditions, no magic numbers or dead/unexplained commented-out code.

---

## 3. Recommended Review Output Format

Group findings by severity (`Critical`, `B&R vs PLCopen Precedence`, `Architecture`, `Style & Formatting`), listing for each item:
1. **Location & Category** (e.g., `ActMoldAxis.st` — **Single Cyclic FB Call & Parameter Ordering**)
2. **Issue**: Concise explanation of the violation and runtime/maintenance impact.
3. **Fix**: Drop-in ST snippet formatted with the preferred line-breaking and commenting style.
