(*********************************************************************************
 * Company: <Your company>
 * Author:  <Your name>
 * Created: <Date/Time>
 *********************************************************************************)

(*
==================================================================================
1. MoldIF.typ (Placed ABOVE MoldIF.var — Description: "Mold interface types (global visibility)")
==================================================================================
(**)
(*Mold module public interface*)

TYPE
	MoldCmdType : STRUCT (*Mold commands from coordinator or HMI*)
		Enable : BOOL := TRUE; (*Activates or deactivates module execution*)
		Power : BOOL := FALSE; (*Switches axis drive power on while TRUE*)
		Home : BOOL := FALSE; (*Triggers homing on rising edge*)
		MoveClose : BOOL := FALSE; (*Moves mold to ClosePosition on rising edge*)
		Stop : BOOL := FALSE; (*Stops active movement*)
		ErrorReset : BOOL := FALSE; (*Acknowledges axis and module faults*)
	END_STRUCT;
	MoldParType : STRUCT (*Mold motion parameters*)
		ClosePosition : LREAL := 250.0; (*[mm] Target closed position (0.0..500.0)*)
		CloseVelocity : REAL := 120.0; (*[mm/s] Closing velocity (1.0..300.0)*)
		Acceleration : REAL := 1000.0; (*[mm/s^2] Closing acceleration*)
		Deceleration : REAL := 1000.0; (*[mm/s^2] Closing deceleration*)
	END_STRUCT;
	MoldStatusType : STRUCT (*Mold feedback status*)
		Enabled : BOOL := FALSE; (*Module cyclic logic active*)
		BeingDisabled : BOOL := FALSE; (*Controlled shutdown in progress*)
		ModuleOk : BOOL := FALSE; (*Hardware I/O slice healthy*)
		PoweredOn : BOOL := FALSE; (*Drive powered on*)
		Homed : BOOL := FALSE; (*Axis reference valid*)
		InPosition : BOOL := FALSE; (*Mold within POS_TOLERANCE of ClosePosition*)
		Busy : BOOL := FALSE; (*Motion currently active*)
		Error : BOOL := FALSE; (*Fault active*)
		StatusID : DINT := 0; (*Diagnostic status code*)
		ActPosition : LREAL := 0.0; (*[mm] Current mold position*)
	END_STRUCT;
	MoldCtrlType : STRUCT (*Top-level Mold module connector*)
		Cmd : MoldCmdType;
		Par : MoldParType;
		Status : MoldStatusType;
	END_STRUCT;
END_TYPE

==================================================================================
2. MoldIF.var (Visibility: Global — Description: "Mold interface variables (global visibility)")
==================================================================================
(**)
(*Mold public connector*)
VAR
	gMold : MoldCtrlType; (*Public interface for Mold module*)
END_VAR

==================================================================================
3. Mold/Types.typ (Placed ABOVE Variables.var) & Mold/Variables.var
==================================================================================
(**)
(*Mold sequence state*)

TYPE
	MoldStepEnum :
		(
		MOLD_STEP_DISABLED := 0,
		MOLD_STEP_WAIT_POWER := 10,
		MOLD_STEP_READY := 20,
		MOLD_STEP_CLOSING := 30,
		MOLD_STEP_ERROR := 99
		);
END_TYPE

(**)
(*Constants*)
VAR CONSTANT
	POS_TOLERANCE : LREAL := 0.05; (*[mm] Target position window*)
	ALARM_IO_MODULE_LOST : STRING[32] := 'MoldIoModuleLost'; (*Alarm name in mapp AlarmX*)
END_VAR
(**)
(*Module state and local interface copy*)
VAR
	LocalMold : MoldCtrlType; (*Task-local copy of gMold*)
	MoldStep : MoldStepEnum := MOLD_STEP_DISABLED; (*Current state machine step*)
	OldMoveClose : BOOL := FALSE; (*Previous scan state for rising edge*)
END_VAR
(**)
(*Hardware I/O*)
VAR
	diDriveModuleOk : BOOL := FALSE; (*Hardware ModuleOk flag from IoMold.iom*)
	diSafetyDoorClosed : BOOL := FALSE; (*Mold safety gate closed interlock*)
END_VAR
(**)
(*mapp Function blocks*)
VAR
	ControlMoldAxis : MpAxisBasic; (*mapp Motion axis controller*)
	MoldAxisPar : MpAxisBasicParType; (*mapp Motion parameter structure*)
	ManageMoldAlarms : MpAlarmXCore; (*mapp Services alarm core*)
END_VAR
*)

//================================================================================
// File: Main.st
//================================================================================
PROGRAM _INIT
	
	// Touch globals so they appear in this task's Watch window
	gMold;
	gMpAxisMold;
	gMpAlarmXMold;
	
	// Bind mapp Motion and mapp Services handles
	ControlMoldAxis.MpLink := ADR(gMpAxisMold);
	ControlMoldAxis.Parameters := ADR(MoldAxisPar);
	ControlMoldAxis.Enable := TRUE;
	
	ManageMoldAlarms.MpLink := ADR(gMpAlarmXMold);
	ManageMoldAlarms.Enable := TRUE;
	
END_PROGRAM

PROGRAM _CYCLIC
	
	// Action_ Copy global command and parameter interface to local buffer
	ActCommCopy;
	
	// Guard runtime module deactivation
	IF NOT LocalMold.Cmd.Enable AND NOT LocalMold.Status.BeingDisabled THEN
		LocalMold.Status.Enabled := FALSE;
		gMold.Status := LocalMold.Status;
		RETURN;
		
	END_IF;
	
	// Action_ Monitor hardware health and interlocks
	ActAlarmCheck;
	
	// Action_ Execute mold axis state machine
	ActMoldAxis;
	
	// Action_ Publish local status to global interface
	ActCommPaste;
	
END_PROGRAM

PROGRAM _EXIT
	
	// Release mapp Services resources on task unload
	ManageMoldAlarms.Enable := FALSE;
	ManageMoldAlarms();
	
	// IMPORTANT: Never disable or call mapp Motion FBs (ControlMoldAxis) in _EXIT
	
END_PROGRAM

//================================================================================
// File: ActComm.st
//================================================================================
ACTION ActCommCopy:
	
	// Copy inputs from public module interface
	LocalMold.Par := gMold.Par;
	LocalMold.Cmd := gMold.Cmd;
	
END_ACTION

ACTION ActCommPaste:
	
	// Publish module status atomically at end of scan
	gMold.Status := LocalMold.Status;
	
END_ACTION

//================================================================================
// File: ActAlarm.st
//================================================================================
ACTION ActAlarmCheck:
	
	// Check I/O module communication status
	LocalMold.Status.ModuleOk := diDriveModuleOk;
	
	IF NOT diDriveModuleOk THEN
		MpAlarmXSet(gMpAlarmXMold, ALARM_IO_MODULE_LOST);
		
	ELSE
		MpAlarmXReset(gMpAlarmXMold, ALARM_IO_MODULE_LOST);
		
	END_IF;
	
	// Call mapp AlarmX function block
	ManageMoldAlarms();
	
END_ACTION

//================================================================================
// File: ActMoldAxis.st
//================================================================================
ACTION ActMoldAxis:
	
	// Detect rising edge on MoveClose command
	MoveCloseEdge := LocalMold.Cmd.MoveClose AND NOT OldMoveClose;
	
	// Map common commands
	ControlMoldAxis.ErrorReset := LocalMold.Cmd.ErrorReset;
	ControlMoldAxis.Stop := LocalMold.Cmd.Stop;
	
	// Mold motion state machine
	CASE MoldStep OF
		MOLD_STEP_DISABLED:
			LocalMold.Status.Enabled := TRUE;
			LocalMold.Status.BeingDisabled := FALSE;
			MoldStep := MOLD_STEP_WAIT_POWER;
			
		MOLD_STEP_WAIT_POWER:
			ControlMoldAxis.Power := LocalMold.Cmd.Power AND diDriveModuleOk AND diSafetyDoorClosed;
			
			IF ControlMoldAxis.Error THEN
				MoldStep := MOLD_STEP_ERROR;
				
			ELSIF ControlMoldAxis.PowerOn THEN
				MoldStep := MOLD_STEP_READY;
				
			END_IF;
			
		MOLD_STEP_READY:
			ControlMoldAxis.Power := LocalMold.Cmd.Power AND diDriveModuleOk AND diSafetyDoorClosed;
			ControlMoldAxis.MoveAbsolute := FALSE;
			ControlMoldAxis.Home := LocalMold.Cmd.Home;
			
			IF NOT LocalMold.Cmd.Enable THEN
				LocalMold.Status.BeingDisabled := TRUE;
				ControlMoldAxis.Power := FALSE;
				
				IF NOT ControlMoldAxis.PowerOn THEN
					LocalMold.Status.BeingDisabled := FALSE;
					MoldStep := MOLD_STEP_DISABLED;
					
				END_IF;
				
			ELSIF ControlMoldAxis.Error THEN
				MoldStep := MOLD_STEP_ERROR;
				
			ELSIF MoveCloseEdge AND ControlMoldAxis.IsHomed THEN
				// Set parameters before triggering MoveAbsolute command
				MoldAxisPar.Position := LocalMold.Par.ClosePosition;
				MoldAxisPar.Velocity := LocalMold.Par.CloseVelocity;
				MoldAxisPar.Acceleration := LocalMold.Par.Acceleration;
				MoldAxisPar.Deceleration := LocalMold.Par.Deceleration;
				ControlMoldAxis.MoveAbsolute := TRUE;
				MoldStep := MOLD_STEP_CLOSING;
				
			END_IF;
			
		MOLD_STEP_CLOSING:
			IF ControlMoldAxis.Error THEN
				ControlMoldAxis.MoveAbsolute := FALSE;
				MoldStep := MOLD_STEP_ERROR;
				
			ELSIF ControlMoldAxis.MoveDone OR ControlMoldAxis.CommandAborted THEN
				ControlMoldAxis.MoveAbsolute := FALSE;
				MoldStep := MOLD_STEP_READY;
				
			END_IF;
			
		MOLD_STEP_ERROR:
			ControlMoldAxis.MoveAbsolute := FALSE;
			ControlMoldAxis.Home := FALSE;
			
			IF NOT ControlMoldAxis.Error THEN
				MoldStep := MOLD_STEP_WAIT_POWER;
				
			END_IF;
	END_CASE;
	
	// Call mapp Motion function block once per cycle outside CASE
	ControlMoldAxis();
	
	// Copy axis status outputs
	LocalMold.Status.PoweredOn := ControlMoldAxis.PowerOn;
	LocalMold.Status.Homed := ControlMoldAxis.IsHomed;
	LocalMold.Status.Busy := ControlMoldAxis.MoveActive OR ControlMoldAxis.CommandBusy;
	LocalMold.Status.Error := ControlMoldAxis.Error OR NOT diDriveModuleOk;
	LocalMold.Status.StatusID := ControlMoldAxis.StatusID;
	LocalMold.Status.ActPosition := ControlMoldAxis.Position;
	LocalMold.Status.InPosition := ControlMoldAxis.IsHomed
		AND (ABS(ControlMoldAxis.Position - LocalMold.Par.ClosePosition) < POS_TOLERANCE);
	
	// Save previous command state
	OldMoveClose := LocalMold.Cmd.MoveClose;
	
END_ACTION
