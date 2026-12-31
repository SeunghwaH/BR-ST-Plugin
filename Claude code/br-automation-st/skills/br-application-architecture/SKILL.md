---
name: br-application-architecture
description: >-
  Architects B&R Automation Studio applications, Main.st + Act*.st action programs,
  modular machine units, task classes, and mapp Technology integrations in Structured
  Text (ST) based on B&R and PLCopen guidelines and structured Automation Studio project conventions. Use
  whenever designing AS project layouts, creating Cmd/Par/Status module interfaces,
  configuring MpLink and mapp Motion/Services/View, or writing _INIT/_CYCLIC/_EXIT routines.
---

# B&R Automation Studio Application Architecture

Use this skill when designing Automation Studio (AS) project structures, `Main.st` + `Act*.st` IEC programs, modular machine interfaces, mapp Technology integrations, or `_INIT` / `_CYCLIC` / `_EXIT` lifecycle code.

## 1. Logical, Configuration & Physical View Structure

### A. Logical View & Task Action Organization
Organize productive code inside `Logical/Source` (with AS standard libraries grouped under `Libraries/_AS` and custom user/company libraries under `Libraries/Custom` or root `Libraries/`), and decompose each IEC Program into `Main.st` + focused `Act*.st` Action files:

```text
ProjectRoot (contains Project.apj & Readme.md)
└── Logical/
    ├── Documentation/             // Software overview, Alarms, Error IDs, Abbreviations.tmx
    ├── Simulation/                // External simulation models (if small)
    ├── UserFiles/                 // Default recipes/configs deployed to CF user partition
    ├── Source/
    │   ├── Libraries/
    │   │   ├── _AS/               // Standard B&R / PLCopen libraries (brsystem, MTBasics, MpBase, ...)
    │   │   └── Custom/            // Custom user/company libraries (IEC.lby, Types.typ, Constants.var, *.fun, *.st)
    │   ├── Global.typ             // Global types
    │   ├── Global.var             // Global variables (keep minimal)
    │   └── Modules/
    │       └── Mold/
    │           ├── MoldIF.typ     // Global-visibility module interface types ("(global visibility)" in desc)
    │           ├── MoldIF.var     // Global-visibility module interface variable (gMold)
    │           └── Mold/          // IEC Program (IEC.prg)
    │               ├── Types.typ      // Task-local types
    │               ├── Variables.var  // Task-local variables grouped with (**) + (*Section*)
    │               ├── Main.st        // Clean _INIT, _CYCLIC, _EXIT orchestrator calling Act*.st
    │               ├── ActComm.st     // Action code for I/O or fieldbus copy/paste mapping
    │               ├── ActMoldAxis.st // Action code for module state machine & FB calls
    │               └── ActAlarm.st    // Action code for interlocks & alarm signaling
    └── mappView/
        └── mappViewLink.url       // Quick browser shortcut (or configure default Visualization ID)
```
> **Preferred File Order (New Programs Only)**: When creating a new program or module from scratch, prefer placing files in the clean order `.typ` → `.var` → `Main.st` → `Act*.st` for readability. However, file ordering in Logical View is not a functional requirement—when refactoring or adding code to an existing program, **do not treat a different file order as a problem or bug**; keep the existing layout as-is.

### B. Configuration & Physical View Modularity (Git Merge-Conflict Prevention)
- **Physical View I/O Naming**: Name hardware I/O modules identically to the electrical schematic tag (`HV105`, `LV312`, or explicit hardware slot designators), avoiding ambiguous auto-generated suffixes (`AI4222a`, `DI4372c`).
- **Mirror Logical View in Configuration View**: Mirror the `Modules/<ModuleName>` folder hierarchy in Configuration View (`mappMotion/`, `mappControl/`, and task deployment). Give each module its own prefixed XML mapping files so `.br` target names remain unique (avoids AS Error `9222`):
  - `SwMold.sw` (task assignment), `IoMold.iom` (manual I/O mapping), `PvMold.vvm` (PV mapping).
- **OPC UA Mapping Exception**: Create one `<Module>.uad` file per module (`Mold.uad`, `Ejector.uad`), **but keep all `.uad` files in the default `Connectivity/OpcUA` folder** (moving `.uad` outside triggers AS compiler warnings).
- **mapp View Bindings**: Create separate `<ContentName>.binding` and `<ContentName>.eventbinding` files per `.content` file mirroring the Logical View page structure (delete unused `.eventbinding` files).

---

## 2. Modular Software Architecture & Interfaces

1. **Strict Top-Down Dependency Hierarchy**:
   - Higher-level coordinators (`ModeChange` -> `Automatic` / `Manual`) send commands & parameters down to lower-level machine modules (`Mold`, `Valve`, `Conveyor`) and read their status up.
   - **FORBIDDEN (Bottom-Up Dependency)**: Lower-level modules must **never** inspect higher-level coordinator states (`gAutomatic.State`).
2. **Encapsulated `Cmd` / `Par` / `Status` Interface**:
   - Expose **one** public interface structure per module (`gMold : MoldCtrlType`) containing `Cmd`, `Par`, and `Status`.
   - Upper sequences, Watch testing, and HMI bindings all operate strictly through this single interface structure—never bind HMI widgets directly to task-private variables.
   - Always write `Par.*` fields **before** setting `Cmd.* := TRUE`.
3. **Runtime Module `Enable` Guard**: Support commissioning isolation and machine variants by allowing runtime activation/deactivation via `Cmd.Enable` (waiting for `Status.BeingDisabled` to clear during controlled shutdown).
4. **Local Cyclic Copy of Interface Structure**: Copy `gModule.Par` and `gModule.Cmd` into a task-local structure at the start of `_CYCLIC`, run all `Act*.st` actions on the local copy, and publish `gModule.Status := LocalModule.Status;` at the end of `_CYCLIC` to prevent multi-task preemption races.

---

## 3. mapp Technology & `_INIT` / `_EXIT` Lifecycle Rules

- **`MpLink` Naming**: Always start with `g`; use one consistent project-wide pattern such as `gMp<Component>[Suffix]` (`gMpAxisMold`, `gMpAlarmXMold` — recommended for `Ctrl+Space` discovery and 32-char limits) or `g<DefaultName>`.
- **mapp Configuration File Names**: **Max 10 characters** (AR `.br` module name limit) and unique project-wide (`AxMold.axis`, `AlmMain.mpalarmxcore`, `RcpXMain.mprecipexml`).
- **Watch Window Visibility in `_INIT`**: Reference global variables once in `_INIT` (`gMold;`) when mapped indirectly so engineers can monitor them directly in the task's Watch window.
- **`_EXIT` Resource Cleanup vs. mapp Motion Prohibition**:
  - **DO release in `_EXIT`**: Dynamically allocated memory (`TMP_free`), file/device handles (`FileClose`, `DevUnlink`), and **mapp Services / mapp Control** FBs (`ManageAlarms.Enable := FALSE; ManageAlarms();`).
  - **NEVER disable in `_EXIT`**: **mapp Motion (`MpAxisBasic`, etc.) and ACP10 / ARNC0 FBs MUST NOT be disabled or called in `_EXIT`!** Calling motion FBs in `_EXIT` stalls "Consistent installation" online downloads.

---

## 4. PLC Performance, Testing & Diagnostics

- **Task Classes & I/O Bus Synchronization**:
  - Synchronize the CPU System Timer with the POWERLINK / X2X / EtherCAT cycle clock and configure task classes as integer multiples of the bus cycle.
  - Run critical motion/valve control and the main `Automatic` state machine in fast task classes with tight tolerance; place HMI/service tasks (`Recipe`, `Alarm`, `User`) in slower task classes (~50–200 ms) with high tolerance. Verify CPU headroom with the AS Profiler.
- **I/O Module Supervision**: Turn `Module supervised = off` on non-critical I/O modules and monitor each module's `ModuleOk` / channel health (`ChOk`) status in ST so a disconnected sensor triggers an alarm/safe fallback value (`0.0`) instead of dropping the PLC into Service Mode.
- **IEC Check Library**: Enable `IecCheck` during development/testing to catch array-bound and divide-by-zero faults early; suppress in critical non-stop production via CPU Build `Additional build options: -D _IGNORE_CHECKLIB`.
- **System Diagnostics Manager (SDM)**: Provide SDM (`WebViewer` + `WebXs`) on the HMI for browser-based diagnostics.

## Complete ST Template
- Modular machine unit organized with `MoldIF.typ`, `MoldIF.var`, `Types.typ`, `Variables.var`, `Main.st` (`// Action_ ...`), and `Act*.st` actions: [ModularMachineTask.st](./examples/ModularMachineTask.st)
