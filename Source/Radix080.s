
			machine 68080
			;opt	d-
			
			output	ram:Radix080

			incdir	include:
			include	exec/exec.i
			include	exec/exec_lib.i
			include	dos/dos.i
			include dos/dos_lib.i
			include	"lvo/mui_lib.i"
			include	"libraries/mui.i"
			include	"intuition/intuition.i"
			include	"intuition/intuition_lib.i"
			include	"intuition/classusr.i"
			
			include	Macros.i
			
			section code,code	



			; --------------------------------------
			; _Start
			; --------------------------------------

_Start		
			OPENLIB	Dos,0
			beq.w	.cleanup

			move.w	$dff016,d0
			andi.w	#$fe,d0
			beq.w	.noV4						; If no Apollo V4/SAGA Chipset is detected, exit

			OPENLIB	MUI,0
			beq.s	.cleanup

			OPENLIB Intuition,0
			beq.s	.cleanup
			
			lea	string_TestInput,a0
			lea	data_RPNBuffer,a1
			bsr	_ConvertToRPN
			bne.s	.evalError
			
			lea	data_RPNBuffer,a5
			bsr	_EvaluateRPN
			bne.s	.evalError

			; fp0 = result

			bsr	_BuildGui
			bsr	_CreateHooks
			bsr	_EventHandler

			; Close all MUI stuff
			movea.l	ptr_MUIBase,a6
			movea.l	ptr_MUI_Application,a0
			LVO	MUI_DisposeObject		

.evalError


.cleanup		CLOSELIB Intuition
			CLOSELIB MUI
			CLOSELIB Dos
			moveq	#0,d0
			rts

.noV4			movea.l	ptr_DosBase,a6
			move.l	#string_NoV4,d1
			LVO	PutStr
			bra.s	.cleanup



			;------------------------------------------------------------
			; _EventHandler
			;------------------------------------------------------------

_EventHandler		movem.l	d0,-(sp)

.loop			DOMETHOD ptr_MUI_Application, #MUIM_Application_NewInput,#ptr_Signals
			cmp.l	#MUIV_Application_ReturnID_Quit,d0
			beq.s	.exit
			bra.s	.loop

.exit			movem.l	(sp)+,d0
			rts



			;------------------------------------------------------------
			; _BuildGUI
			;------------------------------------------------------------
			; Result:
			; 	OK	d0 = 0
			;	Error 	d0 = 1

_BuildGui		movem.l	d2-d3/d5/a0-a2/a6,-(sp)

			movea.l	ptr_MUIBase,a6
			moveq	#1,d5

			bsr	_BuildMainWindow
			bne.w	.error

			; Create Application Object
			lea	MUIC_Application,a0
			INITSTACKTAG
			STACKADRTAG	string_ApplicationTitle, MUIA_Application_Title
			STACKADRTAG	string_AppBase, MUIA_Application_Base
			STACKREGTAG	ptr_MUI_MainWindow,MUIA_Application_Window
			CALLSTACKTAG	_LVOMUI_NewObjectA,a1				; Create MUI Application
			move.l	d0,ptr_MUI_Application
			beq.s	.error

			; *** Open Main window ***
			movea.l	ptr_IntuitionBase,a6
			movea.l	ptr_MUI_MainWindow,a0
			INITSTACKTAG
			STACKVALTAG	1,MUIA_Window_Open
			CALLSTACKTAG	_LVOSetAttrsA,a1

			moveq	#0,d5

.error			move.l	d5,d0
			movem.l	(sp)+,d2-d3/d5/a0-a2/a6
			tst.l	d0
			rts


			;------------------------------------------------------------
			; _BuildMainWindow
			;------------------------------------------------------------
			; Result:
			; 	OK	d0 = 0
			;	Error 	d0 = 1

_BuildMainWindow	movem.l	d2-d3/d5/a0-a2/a6,-(sp)

			movea.l	ptr_MUIBase,a6
			moveq	#1,d5
			

			CREATEMUILABEL	string_Decimal
			move.l	d0,ptr_MUI_MainWdwDecimal
			beq.w	.error

			; Create ButtonHGroup (Next, Stop, Play, Prev buttons)
			lea	MUIC_Group,a0
			INITSTACKTAG
			STACKREGTAG	ptr_MUI_MainWdwDecimal, MUIA_Group_Child
			STACKVALTAG	TRUE, MUIA_Group_Horiz
			CALLSTACKTAG	_LVOMUI_NewObjectA,a1
			move.l	d0,ptr_MUI_MainWdwHGroup
			beq.w	.error

			lea	MUIC_Window,a0
			INITSTACKTAG
			STACKREGTAG	d0,MUIA_Window_RootObject
			STACKVALTAG	1,MUIA_Window_ID
			STACKADRTAG	string_MainWindowTitle,MUIA_Window_Title
			STACKVALTAG	400, MUIA_Window_Width
			STACKVALTAG	300, MUIA_Window_Height
			STACKVALTAG	TRUE, MUIA_Window_CloseGadget
			STACKVALTAG	TRUE, MUIA_Window_AppWindow
			CALLSTACKTAG	_LVOMUI_NewObjectA,a1				; Create MUI Window
			move.l	d0,ptr_MUI_MainWindow
			beq	.error

			moveq	#0,d5

.error			move.l	d5,d0
			movem.l	(sp)+,d2-d3/d5/a0-a2/a6
			tst.l	d0
			rts



			;------------------------------------------------------------
			; _CreateHooks
			;------------------------------------------------------------

_CreateHooks		

			; Main window hooks
			DOMETHOD ptr_MUI_MainWindow, #MUIM_Notify, #MUIA_Window_CloseRequest, #TRUE, #MUIV_Notify_Application, #2, #MUIM_Application_ReturnID, #MUIV_Application_ReturnID_Quit

			rts



			section data,data

string_DosName		dc.b	"dos.library",0
string_MUIName		dc.b	"muimaster.library",0
string_IntuitionName	dc.b	"intuition.library",0
string_MainWindowTitle	dc.b	"Radix080",0
string_ApplicationTitle	dc.b	"Radix080",0
string_AppBase		dc.b	"RADIX080",0


string_TestInput	dc.b	"(5*4+3)-1",0		; 22
string_NoV4		dc.b	"No Apollo V4/68080 detected",10,0
string_Decimal		dc.b	"TEST OUTPUT",0
MUIC_Application	dc.b	"Application.mui",0
MUIC_Window		dc.b	"Window.mui",0
MUIC_Group		dc.b	"Group.mui",0
MUIC_Text		dc.b	"Text.mui",0


			cnop	0,4			

			section bss,bss


ptr_DosBase		ds.l	1
ptr_MUIBase		ds.l	1
ptr_IntuitionBase	ds.l	1

ptr_MUI_Application	ds.l	1
ptr_MUI_MainWindow	ds.l	1		
ptr_MUI_MainWdwHGroup	ds.l	1
ptr_MUI_MainWdwDecimal	ds.l	1
ptr_Signals		ds.l	1

			include RPN.i
			include	RPN.s
