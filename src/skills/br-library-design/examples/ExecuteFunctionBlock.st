(*********************************************************************************
 * Company: <Your company>
 * Author:  <Your name>
 * Created: <Date/Time>
 *********************************************************************************)

(*
==================================================================================
1. Constants.var (Facility = 16#010, Customer bit C = 1 -> 16#E010_xxxx)
==================================================================================
VAR CONSTANT
	BATCH_OK : DINT := 0; (*Operation successful*)
	BATCH_ERR_INVALID_PAR : DINT := -535822335; (*16#E010_0001: ItemCount or MaxItemsPerCycle is 0*)
	BATCH_ERR_TIMEOUT : DINT := -535822334; (*16#E010_0002: Operation exceeded TimeOut*)
END_VAR

==================================================================================
2. Types.typ
==================================================================================
(**)
(*Batch state*)

TYPE
	BatchStateEnum :
		(
		BATCH_STATE_DORMANT := 0,
		BATCH_STATE_EXECUTING := 10,
		BATCH_STATE_ABORTING := 20,
		BATCH_STATE_DONE := 30,
		BATCH_STATE_ABORTED := 40,
		BATCH_STATE_ERROR := 50
		);
END_TYPE

(**)
(*Batch parameters and internal memory*)

TYPE
	BatchParType : STRUCT (*Batch execution parameters*)
		ItemCount : UDINT := 100; (*[items] Total items to process (1..100000)*)
		MaxItemsPerCycle : UDINT := 25; (*[items] Non-blocking cycle slice limit*)
		TimeOut : TIME := T#5s; (*[ms] Max allowed Busy duration (T#0s = disabled)*)
	END_STRUCT;
	BatchProcessInternalType : STRUCT (*Internal FB memory*)
		State : BatchStateEnum := BATCH_STATE_DORMANT;
		OldExecute : BOOL := FALSE;
		OldAbort : BOOL := FALSE;
		LatchedPar : BatchParType;
		ProcessedItems : UDINT := 0;
		TimeoutTimer : TON;
	END_STRUCT;
END_TYPE

==================================================================================
3. Batch.fun
==================================================================================
{REDUND_OK} FUNCTION_BLOCK BatchProcess (*Batch Process Controller*) (*$GROUP=User,$CAT=User,$GROUPICON=User.png,$CATICON=User.png*)
	VAR_INPUT
		Execute : BOOL; (*Starts batch process on rising edge*)
		Parameters : BatchParType; (*Latched on rising edge of Execute*)
		ProcessReady : BOOL := TRUE; (*Cyclic downstream permissive*)
		Abort : BOOL; (*Aborts active execution on rising edge*)
	END_VAR
	VAR_OUTPUT
		Done : BOOL; (*Execution completed successfully*)
		Busy : BOOL; (*Function block is currently working*)
		Active : BOOL; (*Parameters validated and cyclic processing active*)
		CommandAborted : BOOL; (*Execution aborted via Abort command*)
		Error : BOOL; (*Error detected; check StatusID*)
		StatusID : DINT; (*32-bit customer status/error code*)
		ProgressPercent : REAL; (*[%] Completion percentage (0.0..100.0)*)
		ProcessedCount : UDINT; (*[items] Total items processed*)
	END_VAR
	VAR
		Internal : BatchProcessInternalType;
	END_VAR
END_FUNCTION_BLOCK
*)

FUNCTION_BLOCK BatchProcess
	
	// Detect command rising edges
	ExecuteEdge := Execute AND NOT Internal.OldExecute;
	AbortEdge := Abort AND NOT Internal.OldAbort;
	
	// Batch execution state machine
	CASE Internal.State OF
		BATCH_STATE_DORMANT:
			Done := FALSE;
			Busy := FALSE;
			Active := FALSE;
			CommandAborted := FALSE;
			Error := FALSE;
			StatusID := BATCH_OK;
			Internal.TimeoutTimer.IN := FALSE;
			
			IF ExecuteEdge THEN
				Internal.LatchedPar := Parameters;
				Internal.ProcessedItems := 0;
				ProcessedCount := 0;
				ProgressPercent := 0.0;
				
				IF (Internal.LatchedPar.ItemCount = 0) OR (Internal.LatchedPar.MaxItemsPerCycle = 0) THEN
					Error := TRUE;
					StatusID := BATCH_ERR_INVALID_PAR;
					Internal.State := BATCH_STATE_ERROR;
					
				ELSE
					Busy := TRUE;
					Active := TRUE;
					Internal.TimeoutTimer.PT := Internal.LatchedPar.TimeOut;
					Internal.TimeoutTimer.IN := (Internal.LatchedPar.TimeOut > T#0s);
					Internal.State := BATCH_STATE_EXECUTING;
					
				END_IF;
			END_IF;
			
		BATCH_STATE_EXECUTING:
			IF AbortEdge THEN
				Active := FALSE;
				Internal.TimeoutTimer.IN := FALSE;
				Internal.State := BATCH_STATE_ABORTING;
				
			ELSIF Internal.TimeoutTimer.Q THEN
				Busy := FALSE;
				Active := FALSE;
				Error := TRUE;
				StatusID := BATCH_ERR_TIMEOUT;
				Internal.TimeoutTimer.IN := FALSE;
				Internal.State := BATCH_STATE_ERROR;
				
			ELSIF ProcessReady THEN
				RemainingItems := Internal.LatchedPar.ItemCount - Internal.ProcessedItems;
				
				IF RemainingItems > Internal.LatchedPar.MaxItemsPerCycle THEN
					StepItems := Internal.LatchedPar.MaxItemsPerCycle;
					
				ELSE
					StepItems := RemainingItems;
					
				END_IF;
				
				Internal.ProcessedItems := Internal.ProcessedItems + StepItems;
				ProcessedCount := Internal.ProcessedItems;
				ProgressPercent := (UDINT_TO_REAL(Internal.ProcessedItems) / UDINT_TO_REAL(Internal.LatchedPar.ItemCount)) * 100.0;
				
				IF Internal.ProcessedItems >= Internal.LatchedPar.ItemCount THEN
					Busy := FALSE;
					Active := FALSE;
					Done := TRUE;
					StatusID := BATCH_OK;
					Internal.TimeoutTimer.IN := FALSE;
					Internal.State := BATCH_STATE_DONE;
					
				END_IF;
			END_IF;
			
		BATCH_STATE_ABORTING:
			Busy := FALSE;
			Active := FALSE;
			CommandAborted := TRUE;
			StatusID := BATCH_OK;
			Internal.State := BATCH_STATE_ABORTED;
			
		BATCH_STATE_DONE,
		BATCH_STATE_ABORTED,
		BATCH_STATE_ERROR:
			// Standard & 1-cycle quick handshake reset when Execute is FALSE
			IF NOT Execute THEN
				Done := FALSE;
				Busy := FALSE;
				Active := FALSE;
				CommandAborted := FALSE;
				Error := FALSE;
				StatusID := BATCH_OK;
				ProgressPercent := 0.0;
				ProcessedCount := 0;
				Internal.ProcessedItems := 0;
				Internal.State := BATCH_STATE_DORMANT;
				
			END_IF;
	END_CASE;
	
	// Call internal timer function block
	Internal.TimeoutTimer();
	
	// Save previous input states
	Internal.OldExecute := Execute;
	Internal.OldAbort := Abort;
	
END_FUNCTION_BLOCK
