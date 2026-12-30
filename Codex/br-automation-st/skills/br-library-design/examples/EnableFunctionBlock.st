(*********************************************************************************
 * Company: <Your company>
 * Author:  <Your name>
 * Created: <Date/Time>
 *********************************************************************************)

(*
==================================================================================
1. Constants.var (Facility = 16#020, Customer bit C = 1)
==================================================================================
VAR CONSTANT
	CTRL_OK : DINT := 0; (*No error*)
	CTRL_WRN_OUTPUT_CLAMPED : DINT := -1608515583; (*16#A020_0001: Output clamped at MaxLimit*)
	CTRL_ERR_INVALID_GAIN : DINT := -534773759; (*16#E020_0001: Gain <= 0.0 or MaxLimit <= 0.0*)
END_VAR

==================================================================================
2. Types.typ
==================================================================================
(**)
(*Controller state*)

TYPE
	SignalCtrlStateEnum :
		(
		CTRL_STATE_DISABLED := 0,
		CTRL_STATE_ACTIVE := 10,
		CTRL_STATE_ERROR := 20
		);
END_TYPE

(**)
(*Controller parameters and internal memory*)

TYPE
	SignalCtrlParType : STRUCT (*Signal controller parameters*)
		Gain : REAL := 1.0; (*[1] Proportional gain (> 0.0)*)
		MaxLimit : REAL := 100.0; (*[units] Symmetric output clamp limit (> 0.0)*)
	END_STRUCT;
	SignalCtrlInternalType : STRUCT (*Internal FB memory*)
		State : SignalCtrlStateEnum := CTRL_STATE_DISABLED;
		ActivePar : SignalCtrlParType;
		OldUpdate : BOOL := FALSE;
		OldErrorReset : BOOL := FALSE;
		OldApplyPreset : BOOL := FALSE;
		UpdateDonePendingReset : BOOL := FALSE;
		CommandDonePendingReset : BOOL := FALSE;
	END_STRUCT;
END_TYPE

==================================================================================
3. SignalCtrl.fun (Note: Done and InXxx are omitted on Enable FBs per B&R guidelines)
==================================================================================
{REDUND_OK} FUNCTION_BLOCK SignalCtrl (*Level-Controlled Signal Controller*) (*$GROUP=User,$CAT=User,$GROUPICON=User.png,$CATICON=User.png*)
	VAR_INPUT
		Enable : BOOL; (*Switches function block on (TRUE) or resets it (FALSE)*)
		Parameters : SignalCtrlParType; (*Applied on Enable or Update rising edge*)
		Update : BOOL; (*Applies new Parameters on rising edge*)
		ErrorReset : BOOL; (*Acknowledges parameter/recoverable errors on rising edge*)
		In : REAL; (*[units] Cyclic input signal*)
		Hold : BOOL; (*Level-sensitive command: freezes Out while TRUE*)
		PresetValue : REAL; (*[units] Value applied by ApplyPreset (placed directly above command)*)
		ApplyPreset : BOOL; (*Edge-sensitive command with CommandDone handshake*)
	END_VAR
	VAR_OUTPUT
		Busy : BOOL; (*FB is initializing or active*)
		Active : BOOL; (*Initialization complete; inputs are controlling Out*)
		Error : BOOL; (*Error state active*)
		StatusID : DINT; (*32-bit customer status/warning/error code*)
		UpdateDone : BOOL; (*Parameter update completed*)
		Out : REAL; (*[units] Controlled cyclic output*)
		CommandDone : BOOL; (*ApplyPreset command completed*)
		Clamped : BOOL; (*TRUE while Out is saturated at +/- MaxLimit*)
	END_VAR
	VAR
		Internal : SignalCtrlInternalType;
	END_VAR
END_FUNCTION_BLOCK
*)

FUNCTION_BLOCK SignalCtrl
	
	// Reset internal state and outputs immediately when Enable is FALSE
	IF NOT Enable THEN
		Busy := FALSE;
		Active := FALSE;
		Error := FALSE;
		StatusID := CTRL_OK;
		UpdateDone := FALSE;
		Out := 0.0;
		CommandDone := FALSE;
		Clamped := FALSE;
		
		Internal.State := CTRL_STATE_DISABLED;
		Internal.OldUpdate := FALSE;
		Internal.OldErrorReset := FALSE;
		Internal.OldApplyPreset := FALSE;
		Internal.UpdateDonePendingReset := FALSE;
		Internal.CommandDonePendingReset := FALSE;
		RETURN;
		
	END_IF;
	
	// Detect command rising edges
	UpdateEdge := Update AND NOT Internal.OldUpdate;
	ErrorResetEdge := ErrorReset AND NOT Internal.OldErrorReset;
	PresetEdge := ApplyPreset AND NOT Internal.OldApplyPreset;
	
	// Clear 1-cycle handshake flags when command inputs return to FALSE
	IF Internal.UpdateDonePendingReset AND NOT Update THEN
		UpdateDone := FALSE;
		Internal.UpdateDonePendingReset := FALSE;
		
	END_IF;
	
	IF Internal.CommandDonePendingReset AND NOT ApplyPreset THEN
		CommandDone := FALSE;
		Internal.CommandDonePendingReset := FALSE;
		
	END_IF;
	
	// Level-controlled state machine
	CASE Internal.State OF
		CTRL_STATE_DISABLED:
			IF (Parameters.Gain <= 0.0) OR (Parameters.MaxLimit <= 0.0) THEN
				Busy := FALSE;
				Active := FALSE;
				Error := TRUE;
				StatusID := CTRL_ERR_INVALID_GAIN;
				Internal.State := CTRL_STATE_ERROR;
				
			ELSE
				Internal.ActivePar := Parameters;
				Busy := TRUE;
				Active := TRUE;
				Error := FALSE;
				StatusID := CTRL_OK;
				Internal.State := CTRL_STATE_ACTIVE;
				
			END_IF;
			
		CTRL_STATE_ACTIVE:
			// Check online parameter Update
			IF UpdateEdge THEN
				UpdateDone := FALSE;
				
				IF (Parameters.Gain <= 0.0) OR (Parameters.MaxLimit <= 0.0) THEN
					Busy := FALSE;
					Active := FALSE;
					Error := TRUE;
					StatusID := CTRL_ERR_INVALID_GAIN;
					Out := 0.0;
					Internal.State := CTRL_STATE_ERROR;
					
				ELSE
					Internal.ActivePar := Parameters;
					UpdateDone := TRUE;
					Internal.UpdateDonePendingReset := TRUE;
					
				END_IF;
			END_IF;
			
			// Execute cyclic signal control and lower-zone commands
			IF Internal.State = CTRL_STATE_ACTIVE THEN
				IF PresetEdge THEN
					Out := PresetValue;
					CommandDone := TRUE;
					Internal.CommandDonePendingReset := TRUE;
					
				ELSIF NOT Hold THEN
					RawOut := In * Internal.ActivePar.Gain;
					
					IF RawOut > Internal.ActivePar.MaxLimit THEN
						Out := Internal.ActivePar.MaxLimit;
						Clamped := TRUE;
						StatusID := CTRL_WRN_OUTPUT_CLAMPED;
						
					ELSIF RawOut < -Internal.ActivePar.MaxLimit THEN
						Out := -Internal.ActivePar.MaxLimit;
						Clamped := TRUE;
						StatusID := CTRL_WRN_OUTPUT_CLAMPED;
						
					ELSE
						Out := RawOut;
						Clamped := FALSE;
						StatusID := CTRL_OK;
						
					END_IF;
				END_IF;
			END_IF;
			
		CTRL_STATE_ERROR:
			Busy := FALSE;
			Active := FALSE;
			
			IF ErrorResetEdge THEN
				IF (Parameters.Gain > 0.0) AND (Parameters.MaxLimit > 0.0) THEN
					Internal.ActivePar := Parameters;
					Error := FALSE;
					StatusID := CTRL_OK;
					Busy := TRUE;
					Active := TRUE;
					Internal.State := CTRL_STATE_ACTIVE;
					
				END_IF;
			END_IF;
	END_CASE;
	
	// Save previous input states
	Internal.OldUpdate := Update;
	Internal.OldErrorReset := ErrorReset;
	Internal.OldApplyPreset := ApplyPreset;
	
END_FUNCTION_BLOCK
