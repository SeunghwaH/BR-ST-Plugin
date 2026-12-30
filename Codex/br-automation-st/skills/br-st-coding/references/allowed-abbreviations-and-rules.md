# B&R Allowed Abbreviations & Compiler Warning Reference

## 1. Allowed Abbreviations (B&R Coding Guidelines)

Only the abbreviations below should be used without project-specific glossary entries (all project-specific abbreviations should be listed in `Documentation/Abbreviations.tmx`).

> **Ambiguity Note**: `Pos` represents both `Position` and `Positive`. Only use `Pos` when unambiguous from context; otherwise spell out `Position` or `Positive` in full.

| Full Term | Abbreviation | Full Term | Abbreviation |
| :--- | :--- | :--- | :--- |
| Absolute | `Abs` | Length | `Len` |
| Acceleration | `Acc` | Manager | `Mgr` |
| Actual | `Act` | Maximum | `Max` |
| Additive / Additional | `Add` | Memory | `Mem` |
| Address | `Adr` | Message | `Msg` |
| Advanced | `Adv` | Minimum | `Min` |
| Backward | `Bwd` | Negative | `Neg` |
| Column | `Col` | Number | `Nr` |
| Command | `Cmd` | Numerator | `Num` |
| Compensation | `Comp` | Object | `Obj` |
| Configuration | `Cfg` | Parameter | `Par` |
| Continuous | `Cont` | Password | `Pw` |
| Controller | `Ctrl` | Position | `Pos` |
| Count | `Cnt` | Positive | `Pos` |
| Cyclic | `Cyc` | POWERLINK | `PLK` |
| Deceleration | `Dec` | Reference | `Ref` |
| Device | `Dev` | Relative | `Rel` |
| Estimation | `Est` | Source | `Src` |
| Extended | `Ext` | Standard | `Std` |
| Forward | `Fwd` | Velocity | `Vel` |
| Function | `Fcn` | | |
| Group | `Grp` | | |
| Identifier | `Ident` | | |
| Index | `Idx` | | |
| Interface | `If` | | |
| Interpolation | `Ipl` | | |

---

## 2. Frequent Automation Studio Compiler Errors & Warnings

Release code with **zero errors and zero warnings**:

| Code | Message Summary | Root Cause & ST Fix |
| :--- | :--- | :--- |
| **Error 1285** | `Variable <Name> not used.` | Unused variable, FB parameter, or local variable. Delete the unused declaration. |
| **Warning 1281** | `<Name> signed/unsigned mismatch.` | Mixing signed (`INT`, `DINT`) and unsigned (`UINT`, `UDINT`) operands in `*`, `/`, `MOD`, or comparisons. Add explicit IEC conversion (`UDINT_TO_DINT(...)`, etc.). |
| **Warning 1292** | `Implicit conversion from <Type1> to <Type2>: Possible data loss` | Implicit narrowing or int/float conversion. Use explicit cast (`DINT_TO_INT(...)`, `INT_TO_REAL(...)`) after verifying range. |
| **Warning 5867** | `The PV "xxx" is declared locally as well as globally (local favored).` | Local variable shadows a global variable. Ensure globals start with `g` and rename the colliding variable. |
| **Warning 5874** | `Variable name is declared but not used in the current configuration.` | Global/package variable unused in ST tasks (e.g., accessed only via HMI/OPC UA). Either delete if obsolete or reference it once in `_INIT`. |
| **Warning 447** | `The project contains components that require licensing.` | Technology Guarding notice when unlicensed during development; may be suppressed in CPU Build properties (`Additional build options: -W 447`) only when unavoidable. |
| **Warning 9232 / 9233** | `Additional file <Name> found, which is not part of the project.` | Unreferenced file in directory. Remove stray file, add it to Logical View, or list intentional external files in `Objects ignored for build warnings 9232 and 9233`. |
| **Error 9222** | Duplicate `.br` object name on target | Occurs when modular `.iom` or `.vvm` files share a task's exact name. Prefix mapping files (`IoMold.iom`, `PvMold.vvm`, `SwMold.sw`). |
