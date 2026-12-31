---
name: br-st-coding
description: >-
  Writes, formats, and refactors B&R Automation Studio Structured Text (ST) code,
  IEC Actions (Act*.st), variable declarations (.var), and user-defined types (.typ)
  based on B&R and PLCopen guidelines (with B&R taking precedence) and structured
  Automation Studio comment and line-breaking conventions. Use whenever generating or editing ST logic,
  naming PLC variables/types/constants, formatting blocks, or writing .var/.typ files.
---

# B&R Structured Text (ST) Coding Guidelines

Use this skill whenever writing, formatting, or refactoring Structured Text (`.st`), IEC Action files (`Act*.st`), variable declaration files (`.var`), or data type files (`.typ`) for B&R Automation Studio.

## 1. Standard Precedence (`User Style > B&R Guidelines > PLCopen Base`)

1. **PLCopen (IEC 61131-3)** provides the foundational programming and state-machine model.
2. **B&R Guidelines** strictly override PLCopen wherever naming, typing, or runtime rules overlap or conflict.
3. **Preferred Comment & Line-Breaking Style** (defined in Section 3 below) governs visual code layout across `.st`, `.var`, `.typ`, and `.fun` files.

| Topic | PLCopen Base | B&R Precedence (USE THIS) |
| :--- | :--- | :--- |
| **Type Prefixes** | Hungarian type prefixes (`xEnable`, `iErrorID`, `udiTimeOut`, `rSpeed`) | **Avoid data-type prefixes**. Use `UpperCamelCase` (`Enable`, `StatusID`, `TimeOut`, `SetSpeed`). |
| **Scope / IO Prefixes** | Varied scope prefixes | **Scope / IO prefixes only** in `lowerCamelCase`: `g` (Global & mapp Link), `di`, `do`, `ai`, `ao` (plus `vSI_` / `vSO_` when denoting virtual safety I/O channels). |
| **UDT Naming** | Prefix-based (`ST_...`, `E_...`) | **Suffix-based**: `...Type` for `STRUCT`, `...Enum` for enumerations (`Zone1InputsType`, `ValveStateEnum`). |
| **Standard Domain Libraries** | `MC_*`, `SF_*`, `UA_*` | Preserve official symbol names when calling standard PLCopen libraries shipped in Automation Studio. |

---

## 2. Naming Conventions

- **Meaningful Names**: Choose names that express engineering purpose without guesswork (`InfeedMotor`, `ValveConnector1`, not `M1`). Single-letter `i`, `k`, `l` are permitted as local `FOR` loop counters (`i : USINT; (*for loop*)`).
- **Length Limits**: Automation Studio hard-limits identifiers to **32 characters**; aim for **≤ 24 characters** on variables for readability.
- **Avoid Arbitrary Abbreviations**: Write full words (`MoveConveyor`, `SafetyDoorOpen`) unless listed in the B&R Allowed Abbreviations table (see [allowed-abbreviations-and-rules.md](./references/allowed-abbreviations-and-rules.md)) or documented in the project glossary (`Abbreviations.tmx`). Disambiguate `Pos` (`Position` vs. `Positive`) when unclear.
- **No Name Reuse Across Scopes**: Tasks, programs, FBs, functions, variables, and types must not share names within the same scope; never shadow a global variable with a local variable (AS Warning `5867`).
- **Casing, Prefixes & Suffixes**:

| Element | Style | Example |
| :--- | :--- | :--- |
| **Constants** | `UPPER_SNAKE_CASE` | `MAX_BOX_CAPACITY`, `POS_TOLERANCE` |
| **Local / Package Variables** | `UpperCamelCase` | `ValveConnector1`, `GetAlarmData`, `SetSpeed` |
| **Global Variables & `MpLink`** | `g` + `UpperCamelCase` | `gAutomaticSequence`, `gMpAlarmXCore`, `gConveyor` |
| **Physical / Virtual I/O** | `di` / `do` / `ai` / `ao` + `UpperCamelCase` | `diSealerCloseSensor`, `doSealerOpen`, `aiChamberPressure` |
| **Structures (`STRUCT`)** | `UpperCamelCase` + `Type` | `ValveConnectType`, `SortingStationParameterType` |
| **Enumerations** | `UpperCamelCase` + `Enum` | `ValveStateEnum`, `SortingStationStateEnum` |
| **Enum Elements** | `UPPER_SNAKE_CASE` (or `<libPrefix>` + `UPPER_SNAKE_CASE`) | `VALVE_STATE_OPEN`, `mtLOOKUP_CONSTANT_END_VALUE` |
| **Functions & FB Instances** | Verb-first or clear functional `UpperCamelCase` | `ControlMoldAxis`, `CalculateAverageValue` |
| **Actions (`Act*.st`)** | `Act` + `UpperCamelCase` | `ActCommCopy`, `ActAnalogConvert`, `ActAlarmLED` |

- **No Context Duplication**: Do not repeat parent struct or project names in child items (`Conveyor.Cmd.Start`, NOT `Conveyor.Cmd.CmdStart`).
- **Structure Nesting Limit**: Maximum **4 levels** (`ModuleCtrl.Puller.PidPara.Kp`).

---

## 3. Preferred Comment, File Layout & Line-Breaking Style

Always follow these exact visual formatting rules when writing `.st`, `.var`, `.typ`, and `.fun` files:

### A. File Header Banner (All `.st`, `.var`, `.typ`, `.fun` Files)
Use Automation Studio's `(* ... *)` block header at the top of every source and declaration file:
```iecst
(*********************************************************************************
 * Company: <Your company>
 * Author:  <Your name>
 * Created: <Date/Time>
 *********************************************************************************)
```

### B. `.var` & `.typ` Section Grouping (`(**)` + `(*Category*)`)
In `.var` and `.typ` files, split declarations into **multiple domain-grouped `VAR ... END_VAR` or `TYPE ... END_TYPE` blocks** preceded by `(**)` (renders a blank separator row in the Automation Studio table editor) and `(*Category title*)`:

- **`.var` layout**:
  ```iecst
  (**)
  (*Analog scaling*)
  VAR
  	i : USINT; (*For loop index*)
  	ChOk : ARRAY[0..11] OF BOOL; (*Channel status*)
  	Voltage : ARRAY[0..11] OF REAL; (*[V] Scaled input voltage (0.0..10.0)*)
  	Scale : ARRAY[0..11] OF REAL; (*[Pa] Converted physical sensor value*)
  END_VAR
  (**)
  (*Alarm LED*)
  VAR
  	GetAlarmData : UDINT; (*Collect interlock status (used bitwise)*)
  	AlarmLED : BOOL; (*Aggregated alarm output state*)
  END_VAR
  ```
  *(Place `[unit]` in square brackets for physical quantities so unit metadata is immediately clear in the AS Description column.)*

- **`.typ` layout**:
  ```iecst
  (**)
  (*Valve state*)

  TYPE
  	ValveStateEnum :
  		(
  		VALVE_STATE_UNKNOWN := 0,
  		VALVE_STATE_CLOSE := 1,
  		VALVE_STATE_OPEN := 2
  		);
  END_TYPE

  (**)
  (*Valve handlers*)

  TYPE
  	ValveCommandType : STRUCT (*Valve command interface*)
  		Command : ValveStateEnum;
  	END_STRUCT;
  	ValveStatusType : STRUCT (*Valve diagnostic status*)
  		State : ValveStateEnum;
  		OpenDelay : TIME; (*[ms] Measured opening transition time*)
  		CloseDelay : TIME; (*[ms] Measured closing transition time*)
  	END_STRUCT;
  END_TYPE
  ```

### C. `.st` Indentation & Line-Breaking Rules (코드 줄바꿈 스타일)
1. **Tab Indentation**: Indent with **1 Tab (`\t`) per level** (standard AS 4-column tab width), keeping maximum line width ≤ **120 characters**.
2. **Outer Block Padding**: Always place **1 empty line right after** `PROGRAM _INIT`, `PROGRAM _CYCLIC`, `PROGRAM _EXIT`, `ACTION <Name>:`, `FUNCTION_BLOCK <Name>`, and **1 empty line right before** `END_PROGRAM`, `END_ACTION`, `END_FUNCTION_BLOCK`.
3. **Trailing Blank Line Inside `IF / ELSIF / ELSE`, `CASE`, and `FOR` Branches**:
   - Place **1 empty line at the end of every `IF`, `ELSIF`, and `ELSE` branch body** (immediately before `ELSIF`, `ELSE`, or `END_IF;`), and at the end of each `CASE` step!
   - When nested blocks close consecutively (`END_IF;` followed directly by an outer `END_IF;` or `END_FOR;`), keep consecutive `END_*` lines adjacent without inserting an extra blank line between them.
   - When a `FOR` loop ends with normal statements (rather than an inner `END_IF;`), leave **1 empty line before `END_FOR;`**.
   ```iecst
   ACTION ActAnalogConvert1:
   	
   	// Convert raw ADC counts to voltage
   	FOR i := 0 TO MAX_AI_CHANNEL_IDX DO // Loop for 12 channels
   		IF ChOk[i] THEN // ChOk = 1: Error
   			Voltage[i] := 0.0; // Return error value (0V)
   			
   		ELSE // ChOk = 0: No error
   			Voltage[i] := INT_TO_REAL(Internal.AnalogInput[i]) / ADC_COUNTS_PER_VOLT; // Convert to voltage
   			
   		END_IF;
   	END_FOR;
   	
   END_ACTION
   ```
4. **`Main.st` Action Orchestration & Step Comments**:
   - Keep `Main.st` clean as a top-level flow dispatcher calling IEC Actions (`Act*.st`), placing `// Action_ <Description>` above each action group:
     ```iecst
     PROGRAM _CYCLIC
     	
     	// Action_ Update communication output data
     	ActCommCopy;
     	
     	// Action_ Valve control
     	ActValveCtrl;
     	
     	// Action_ Alarm LED control
     	ActAlarmLED;
     	
     END_PROGRAM
     ```
   - Inside Actions and Function Blocks, use `//` comments exclusively (never `(* ... *)` inside `.st` logic bodies). Separate logical steps (`// Set function block`, `// Call function block`, `// Copy function block output`) with **1 empty line** and a concise `//` comment above each step. Delete commented-out dead logic before release unless intentionally documenting reserved hardware channels (e.g., `//Internal.DigitalOutput[0] := ... // Reserved for Valve1`).
5. **Whitespaces & Tabular Alignment Exception**:
   - Normal expressions: 1 space around `:=` and operators (`a := b + c;`), no spaces inside `(` `)`, no space before `;`, 1 space after `,`. Use explicit parentheses for complex Boolean conditions.
   - **Hardware / Bitwise Mapping & Lookup Table Alignment**: For contiguous bit-mappings, hardware I/O channel copies (grouped by 8/16 channels or hardware module), and lookup node presets:
     - Tab-align `:=` vertically and add concise right-hand inline `//` hardware/interlock labels:
       ```iecst
       	// Bitwise interlock status
       	GetAlarmData.0	:= NOT(Internal.SafetyInput[0]);	// Flame detector
       	GetAlarmData.1	:= NOT(Internal.SafetyInput[1]);	// Canister box door sensor#1
       	GetAlarmData.16	:= Internal.SafetyInput[16];		// G.MC#1 safety relay status
       ```
     - Paired X/Y lookup points may sit on one tab-separated line under a channel scaling header (`// AI-01 : 1-5V -> 0.5-4[L/min]`):
       ```iecst
       	// AI-01 : 1-5V -> 0.5-4[L/min]
       	LookUp[1].NumberOfNodes := 2;
       	LookUp[1].NodeVectorX[0] := 1.0;	LookUp[1].FcnValues[0] := 0.5;
       	LookUp[1].NodeVectorX[1] := 5.0;	LookUp[1].FcnValues[1] := 4.0;
       ```

---

## 4. Clean ST Coding Practices

1. **Initialize Variables & Types**: Provide explicit safe initial values in `.var` and `.typ` (`STRUCT` fields, enums, FB configs). Variables defaulting naturally to `0`/`FALSE`, `RETAIN` variables, and physical I/O mappings need not be redundantly initialized.
2. **Zero Unused Items, Dead Code & Warnings**: Delete unused variables/types (AS Error `1285` / Warning `5874`) and unreachable code. Release with **0 compiler errors and 0 warnings**.
3. **Minimize Globals & Single-Writer Rule**: Prefer local scope -> package scope -> global (`g...`) only when required. **A global variable may be written by ONLY ONE program/task.**
4. **Call Function Block Instances Only Once Per Cycle**:
   - Never call stateful/asynchronous FBs (`Mp*`, `MC_*`, `MT*`, timers) conditionally inside `IF` or `CASE` state-machine branches (calling an array of distinct FB instances `fbLookUp[i]()` once each in a fixed `0..N` loop is valid because each instance executes once per scan; calling `ReadCycle` once at startup before `CycleTime` is cached is an initialization exception).
   - In state machines, configure FB parameters and command inputs inside `CASE` steps, then invoke `FbInstance();` **unconditionally once** outside `END_CASE`:
     ```iecst
     	// Set function block
     	PwmAlarmLed.Enable := AlarmLED;
     	PwmAlarmLed.Period := 1.0;
     	PwmAlarmLed.DutyCycle := 50.0;
     	
     	// Call function block
     	PwmAlarmLed();
     	
     	// Copy function block output
     	Internal.DigitalOutput[2] := PwmAlarmLed.Out;
     ```
5. **DRY Principle**: Extract repeated logic into IEC Actions (`Act*.st`), Functions, or Function Blocks (e.g., an array of FBs or parameterized FB instead of copy-pasting blocks).
6. **Explicit Type Conversions**: Always use explicit IEC conversion functions (`INT_TO_REAL(...)`, `TIME_TO_UINT(...)`, `UDINT_TO_BOOL(...)`) to prevent truncation bugs and compiler warnings (`1281`, `1292`).
7. **Floating-Point Comparisons**: Never compare `REAL` or `LREAL` with `=` or `<>`. Use `ABS(Actual - Setpoint) < TOLERANCE` (`>` and `<` are allowed).
8. **Limit Complexity & Flatten Nested `IF`s**: Keep `IF` nesting ≤ **4 levels**. Merge nested `IF`s without `ELSE` using `AND`.
9. **Clean Boolean Expressions**:
   - Avoid `= TRUE` / `= FALSE` in `IF` conditions (`IF Enable THEN`, `IF NOT Ready THEN`).
   - Replace `IF Cond THEN Out := TRUE; ELSE Out := FALSE; END_IF;` with direct Boolean assignment (`Out := Cond;`, `AlarmActive := (PendingAlarms > 0);`).
10. **Safe Edge Detection**: Avoid hidden-state `EDGE`, `EDGEPOS`, and `EDGENEG` functions (if placed inside `IF`/`CASE`/`FOR`, their hidden old state freezes). Use explicit `Signal AND NOT OldSignal` + `OldSignal := Signal;` or cyclically called `R_TRIG` / `F_TRIG`.
11. **Avoid Magic Numbers & Hard-Coded Runtime Literals**: Use named `UPPER_SNAKE_CASE` constants for fixed physical/array constants, and variables/parameters for runtime-tunable values (such as timer `PT`) so they can be tuned via Watch/HMI without recompiling.
12. **Set Parameters Before Command**: Always write all parameter inputs **before** setting `Execute := TRUE` or `Cmd.* := TRUE`.

## References
- Allowed Abbreviations table and Automation Studio compiler error/warning solutions: [allowed-abbreviations-and-rules.md](./references/allowed-abbreviations-and-rules.md)
