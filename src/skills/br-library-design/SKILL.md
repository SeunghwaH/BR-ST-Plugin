---
name: br-library-design
description: >-
  Designs and implements custom B&R Automation Studio libraries (.lby, .fun, .typ,
  .var, .st), Function Blocks (FUNCTION_BLOCK), and Functions (FUNCTION) in Structured
  Text (ST) based on PLCopen and B&R guidelines (with B&R taking strict precedence)
  and structured Automation Studio formatting conventions. Use whenever creating reusable PLC libraries,
  defining .fun/.typ/.var interfaces, choosing Enable vs Execute, designing FB state
  machines, implementing 32-bit StatusID error handling, or adding redundancy pragmas.
---

# B&R & PLCopen Library Design Guidelines

Use this skill whenever designing or implementing reusable Function Blocks (`FUNCTION_BLOCK`), Functions (`FUNCTION`), or custom IEC libraries (`IEC.lby`, `Types.typ`, `Constants.var`, `<Lib>.fun`, `<FB>.st`) in B&R Automation Studio.

## 1. PLCopen vs. B&R Library Precedence Matrix

PLCopen defines the foundational behavioral state machines (Dormant / Executing / Done / Error / Aborting / Resetting, standard & 1-cycle quick handshakes, `TimeOut` / `TimeLimit`), **while B&R Library Design Guidelines strictly override interface naming, pin ordering, status combinations, internal storage, and error formats**:

| Design Area | PLCopen Base (`ETrig*` / `LCon*`) | B&R Precedence (USE THIS) |
| :--- | :--- | :--- |
| **Pin Naming** | `xExecute`, `xEnable`, `xAbort`, `xDone`, `xBusy`, `xAborted`, `xError`, `iErrorID`, `udiTimeOut` | **No Hungarian prefixes**: `Execute`, `Enable`, `Done`, `Busy`, `Active`, `CommandAborted`, `Error`, `StatusID`, `TimeOut`. |
| **Level-Controlled (`Enable`) Outputs** | `LCon` uses `xDone` (or `Valid`) + `xBusy` + `xError` | **`Done` and `InXxx` are FORBIDDEN on `Enable` FBs!** Use **`Active`** (mandatory) + `Busy` (optional, for async init/exit) + `Error` (mandatory). |
| **Abort Output** | `xAborted` | **`CommandAborted`**. |
| **Internal State Storage** | Separate local variables (`eState`, timers, flags) | Encapsulate all private state inside a single **`Internal : <FBName>InternalType`** variable. |
| **Error Code Type** | `iErrorID : INT` or `eErrorID` enum | **`StatusID : DINT`** (Errors + Warnings + Info) OR **`ErrorID : DINT`** (Errors only) using B&R's **32-bit bitfield**. Never mix both in one library. |
| **TimeLimit / TimeOut** | `udiTimeLimit`, `udiTimeOut` (mentions `BusyWait` option) | **Blocking `BusyWait` is FORBIDDEN**. Split heavy work across PLC cycles via `Internal` state/index; expose `TimeLimit` / `TimeOut` non-blockingly when needed. |

---

## 2. Library Layout & Naming Rules

- **Library File Structure (`IEC.lby`)**:
  - `Types.typ` (Exported data types — grouped with `(**)` + `(*Category*)`)
  - `Constants.var` (Exported `VAR CONSTANT` status/config constants)
  - `<LibName>.fun` (Exported Functions & Function Blocks, including AS toolbox tags `(*Description*) (*$GROUP=User,$CAT=User,$GROUPICON=User.png,$CATICON=User.png*)`)
  - `<FBName>.st` (ST implementation formatted with `(* ... *)` file header, Tab indentation, and trailing blank lines inside `IF`/`ELSIF`/`ELSE`/`CASE` branches)
- **Library Name**: Max **10 characters** (SG4 target limit). Give the library a clear domain name (e.g., `ValveCtrl`, `Batch`, `SignalCtrl`). A short product-family prefix is optional if grouping multiple libraries, **but NEVER use B&R's reserved prefixes**: `Mp` (mapp), `MT` (Mechatronics), `Mc` (Motion/CNC/Robotics), `Ar` (Automation Runtime), `Co` (mapp Cockpit), `Vi` (mapp Vision).
- **Function & FB Names**: Max **32 characters**, composed of **`<LibraryName><FunctionName>`** (or clear domain FB name) in `UpperCamelCase` (e.g., `ValveCtrl`, `BatchProcess`, `SignalCtrl`).
- **Inputs & Outputs**: `UpperCamelCase` (`MpLink`, `Connect`, `Enable`, `Execute`, `ErrorReset`, `Update`, `UpdateDone`).
- **Library Constants & Status Codes**: Max **32 characters**, written in `UPPER_SNAKE_CASE` (with an optional lowercase family prefix only if part of a multi-library suite):
  - Status & error constants: `<LIBNAME>_ERR_<NAME>` / `_WRN_` / `_INF_` (e.g., `VALVE_ERR_TIMEOUT`, `CTRL_WRN_OUTPUT_CLAMPED`, `BATCH_ERR_INVALID_PAR`).
- **Structure & Enumeration Types**:
  - Structures (`Type` suffix):
    - Library / FB data types: `<LibraryOrFBName><Name>Type` (e.g., `ValveParType`, `ValveConnectType`, `SignalCtrlParType`)
    - FB internal memory: **`<FBName>InternalType`** (variable inside FB MUST be named `Internal`, e.g., `BatchProcessInternalType`)
  - Enumerations (`Enum` suffix): `<LibraryOrFBName><Name>Enum` (e.g., `ValveStateEnum`, `BatchStateEnum`).
  - Enum elements: Max **32 characters**, `UPPER_SNAKE_CASE` (or `<lowercasePrefix><UPPER_SNAKE_CASE>` if using a suite prefix), e.g., `VALVE_STATE_OPEN`, `BATCH_STATE_EXECUTING`.

---

## 3. Choosing `Enable` vs. `Execute`

### A. Level-Controlled (`Enable` Input)
- **When to use**: Switching continuous functionality on/off like a power supply (valve controllers, signal filters, communication handlers), OR when a new input value must be processed **every single PLC cycle** (edge detection requires 2 cycles, so `Execute` cannot re-trigger every scan).
- **Reset behavior**: When `Enable = FALSE`, reset all internal states (after any required async exit routine) and reinitialize all outputs to defaults.
- **Do NOT pause with `Enable = FALSE`**: Provide a dedicated `Hold` command in the lower zone instead.
- **Busy / Active behavior**:
  - *With async/hardware init or exit*: `Enable` rises -> `Busy := TRUE`, `Active := FALSE` (initializing) -> init complete -> `Busy := TRUE`, `Active := TRUE` (controlling process) -> `Enable` falls -> `Active := FALSE`, `Busy := TRUE` (shutting down) -> exit complete -> `Busy := FALSE`.
  - *Pure synchronous PLC logic*: `Busy` may be omitted; `Active` asserts immediately when enabled without error.
- **Error recovery**: Parameter validation errors (on `Enable` or `Update`) and hardware faults do not auto-clear; clear them via `Enable := FALSE` (full reset) or rising edge on `ErrorReset`.

### B. Edge-Triggered (`Execute` Input)
- **When to use**: Triggering a discrete command or finite process with a clear completion or target event (e.g., `BatchProcess`, `FileExport`).
- **Mutual Exclusivity**:
  - Using `Done`: Working state (`Busy` / `Active`) and terminal states (`Done`, `Error`, `CommandAborted`) are **mutually exclusive**. When finished, `Busy` and `Active` drop to `FALSE` on the exact cycle `Done`, `Error`, or `CommandAborted` becomes `TRUE`.
  - Using `InXxx` (`InVelocity`, `InPosition`, `InSync` — mutually exclusive with `Done` on the pinout): While operating at target without fault, `Busy := TRUE`, `Active := TRUE`, and `InXxx := TRUE` stay High together until aborted, faulted, or `Execute` drops.
- **Standard vs. Quick Handshake**:
  - *Standard Handshake*: `Execute` stays `TRUE` until `Done` / `Error` / `CommandAborted` asserts; outputs hold until `Execute` becomes `FALSE`, then reset all outputs and `Internal`.
  - *Quick Handshake (1-Cycle Rule)*: If `Execute` drops to `FALSE` **before** completion, the FB finishes the job, pulses `Done` / `Error` / `CommandAborted` `TRUE` for **exactly one PLC cycle**, and resets to Dormant on the next scan.

---

## 4. 3-Zone Function Block Interface Structure

Declare `VAR_INPUT` and `VAR_OUTPUT` in `.fun` strictly in this **top-to-bottom 3-zone order**:

```text
┌───────────────────────────────────────────────────────────┐
│ UPPER ZONE (Configuration & Standard Control)             │
│  Inputs:                        Outputs (STRICT ORDER!):  │
│   1. Identifier/Handle (MpLink,  1. IdentifierOut         │
│      Connect : REFERENCE TO...)  2. Done OR InXxx (Exec!) │
│   2. Enable OR Execute           3. Busy                  │
│   3. Parameters (Struct/Scalars) 4. Active                │
│   4. Update (acts on Par above)  5. CommandAborted        │
│   5. ErrorReset                  6. Error                 │
│   6. Optional Config Parameters  7. StatusID (or ErrorID) │
│                                  8. UpdateDone            │
├───────────────────────────────────────────────────────────┤
│ MIDDLE ZONE (Cyclic Process Data)                         │
│   In1, In2 (processed every scan) | Out1, Out2 (every scan│
├───────────────────────────────────────────────────────────┤
│ LOWER ZONE (User-Specific Commands & Info)                │
│   CmdValue1 (directly above Cmd1) | CommandDone           │
│   Cmd1 (Power/Hold/Home/Reset/    | Info1..N / InfoStruct │
│         Stop/QuickStop/...)       |                       │
└───────────────────────────────────────────────────────────┘
  VAR (Internal):
    Internal : <FBName>InternalType;
```

### Standard Status Output Matrix

| Output (Top-to-Bottom Order) | `Enable` FB | `Execute` FB |
| :--- | :---: | :---: |
| `Done` | **FORBIDDEN** | **Mandatory** (unless `InXxx` used) |
| `InXxx` (`InVelocity`, `InPosition`, ...) | **FORBIDDEN** | Optional (replaces `Done`) |
| `Busy` | Optional | **Mandatory** |
| `Active` | **Mandatory** | Optional |
| `CommandAborted` | Optional | Optional |
| `Error` | **Mandatory** | **Mandatory** |
| `StatusID` (or `ErrorID`, `DINT`) | **Mandatory** | **Mandatory** |

### Parameter & Command Rules
- **Optional Parameters**: Provide safe default values so the FB works without error even if optional inputs are left unwired.
- **Structures & References as Inputs**: Direct `STRUCT` integration (`Parameters : SignalCtrlParType`) is preferred for configuration snapshots; `REFERENCE TO <ConnectType>` (bound via `ADR(...)` in `_INIT`) or pointers are permitted for bidirectional module/connector handles.
- **Parameter Latching & `Update`**: Latch upper-zone parameters into `Internal` **only** on rising `Enable`/`Execute` or rising `Update` (which applies only to parameters directly above `Update`). `UpdateDone` also obeys the 1-cycle quick-handshake rule if `Update` drops early.
- **User-Specific Commands**: Prefer standard names (`Power`, `Hold`, `Home`, `Reset`, `Stop`, `QuickStop`). Place command arguments directly above their command pin. Choose one of 3 command classes:
  1. *Edge-sensitive*: Immediate/fixed-duration action on rising edge, no completion pin.
  2. *Level-sensitive*: Active while command pin is `TRUE` (e.g., `Hold`).
  3. *Edge-sensitive with handshake*: Multi-cycle action asserting `CommandDone` (`CmdDone`) with standard + 1-cycle quick handshake.

---

## 5. Functions (`FUNCTION`)

- **Stateless & Immediate**: Functions have **no** `Enable`/`Execute` input, **no** `Internal` memory, and execute in one call. If state or >1 output (e.g., result + error code) is required, build a `FUNCTION_BLOCK` instead.
- **Return Value**:
  - If the function has no natural data output, return `StatusID : DINT` (`0` = OK, non-zero = status constant).
  - If the function computes a useful value, return that value directly and omit `StatusID`.

---

## 6. 32-Bit `StatusID` / `ErrorID` Format

- Standardize each library on either `StatusID : DINT` (Errors, Warnings, Info — **recommended**) or `ErrorID : DINT` (Errors only). **Never mix them.**
- **Unique Error Numbers**: Never forward an inner library's `StatusID` (such as `RTInfo.status` or `FileOpen.status`) raw to your FB's `StatusID`. Map failures to your library's own documented constants.
- **32-Bit `DINT` Bitfield Layout** — Custom libraries MUST set **Customer Bit 29 (`C = 1`)** and Reserve Bit 28 (`R = 0`):

```text
Bits:  31..30 (Sev) | 29 (C) | 28 (R) | 27..16 (Facility: 12-bit) | 15..0 (Code: 16-bit)
```

| Severity (`Sev`) | Binary `31..28` (`C=1, R=0`) | Hex Prefix | Example (`Facility = 16#001`, `Code = 16#0001`) | Signed `DINT` Decimal |
| :--- | :---: | :---: | :---: | :---: |
| **Success** (`00`) | `0000` (standard `0`) | `0` | `16#0000_0000` | `0` |
| **Informational** (`01`) | `0110` | `16#6...` | `16#6001_0001` | `1610678273` |
| **Warning** (`10`) | `1010` | `16#A...` | `16#A001_0001` | `-1610547199` |
| **Error** (`11`) | `1110` | `16#E...` | `16#E001_0001` | `-536805375` |

- Set `Error := TRUE` **only** when Severity is `11` (Error). For Warnings (`10`) or Info (`01`), `Error` stays `FALSE`.

---

## 7. Library Safety, Memory, Redundancy & Versioning

- **Strings & Buffers**: Strings must be null-terminated. When a user-supplied output buffer (`pBuffer`, `BufferSize`) is too small, output a buffer-size error on `StatusID` AND indicate the needed size via an output variable (`RequiredBufferSize : UDINT`).
- **Cycle-Time & Memory Safety**: Never lock the CPU (`BusyWait`, blocking `DevOpen`) or allocate/free heap memory (`TMP_alloc` / `malloc`) in cyclic execution. Read task cycle time once on startup via `RTInfo` if elapsed-time integration is needed, or use IEC `TON` timers.
- **Redundancy Pragmas in `.fun`**:
  - Label FBs/Functions with `{REDUND_OK}`, `{REDUND_CONTEXT}`, or `{REDUND_ERROR}`.
  - Tag local pointers, references, handles, hardware inputs, or controller-local IDs that should not be synchronized across redundant CPUs with **`{REDUND_UNREPLICABLE}`**.
- **Versioning**:
  - `V 0.xx.x`: Pre-release | `V x.xx.9`: Unofficial test version.
  - `V x.xx.X`: Bug fixes (compatible) | `V x.xX.x`: Functional additions (compatible).
  - `V x.Xx.x` / `V X.xx.x`: Potentially incompatible changes (renaming pins/types/constants, changing constant values, or altering `Internal` struct layout).

## Complete ST Templates
- Edge-Triggered (`Execute`) Function Block with Abort, `TimeOut`, and Quick/Standard Handshake: [ExecuteFunctionBlock.st](./examples/ExecuteFunctionBlock.st)
- Level-Controlled (`Enable`) Function Block with `Busy`/`Active`, `Update`/`UpdateDone`, `ErrorReset`, and User Commands: [EnableFunctionBlock.st](./examples/EnableFunctionBlock.st)
