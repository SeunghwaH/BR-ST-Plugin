# B&R Automation Structured Text (ST) Precedence & Style Rules

Apply these rules **only** when working on PLC, IEC 61131-3, PLCopen, or B&R Automation Studio tasks (files such as `.st`, `.var`, `.typ`, `.fun`, `.apj`, `.pkg`, `.prg`, `.lby`, `.sw`, `.iom`, `.vvm`, `.uad`, `.binding`, `.axis`, or user requests about PLC programming).

1. **Standard Precedence (`B&R > PLCopen`)**:
   - Use **IEC 61131-3 / PLCopen** guidelines as the foundational execution and state-machine standard.
   - Whenever **B&R Coding, Library Design, or Application Design guidelines** overlap or conflict with PLCopen, **B&R guidelines strictly take precedence** (e.g., no Hungarian type prefixes like `xExecute`/`iErrorID`; use `UpperCamelCase` + scope/IO prefixes `g`/`di`/`do`/`ai`/`ao`; `Type`/`Enum` suffixes; `Active` instead of `Done`/`Valid` on `Enable` FBs; 32-bit `DINT` `StatusID`/`ErrorID` instead of `INT`).
   - Standard PLCopen domain libraries shipped in Automation Studio (e.g., `MC_*` motion control, safety, OPC UA) keep their official library names when called.
2. **Language & Preferred Formatting Style**:
   - Default all PLC code and examples to **Structured Text (ST)**.
   - Follow the user's preferred Automation Studio file layout: `(* ... *)` file header banner, `(**)` + `(*Section*)` grouped `VAR` / `TYPE` blocks in `.var` / `.typ`, tab indentation, blank lines after POU/Action headers, before `END_PROGRAM`/`END_ACTION`/`END_FUNCTION_BLOCK`, and at the end of `IF`/`ELSIF`/`ELSE` branch bodies, plus `Main.st` + `Act*.st` Action decomposition.
3. **Skill Activation**:
   - Activate `br-st-coding` when writing or formatting ST code, `.var`, or `.typ` declarations.
   - Activate `br-library-design` when designing Function Blocks (`FUNCTION_BLOCK`), Functions (`FUNCTION`), or custom libraries (`.fun`, `.lby`).
   - Activate `br-application-architecture` when structuring Automation Studio projects, `Main.st`/`Act*.st` tasks, machine modules (`Cmd`/`Par`/`Status`), or mapp components.
   - Activate `br-st-code-review` when auditing, reviewing, or refactoring existing PLC/ST code.
