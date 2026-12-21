
			machine 68080
			;opt	d-
			
			output	ram:Radix080

			incdir	include:
			include	exec/exec.i
			include	exec/exec_lib.i
			include	dos/dos.i
			
			include	Macros.i
			
			section code,code	



			; --------------------------------------
			; _Start
			; --------------------------------------

_Start			movea.l	$4.w,a6
			lea	string_DosName,a1
			moveq	#0,d0
			LVO	OpenLibrary
			move.l	d0,ptr_DosBase
			beq.s	.dosError

			lea	string_TestInput,a0
			lea	data_RPNBuffer,a1
			bsr	_ConvertToRPN

			lea	data_RPNBuffer,a5
			bsr	_EvaluateRPN
			bne.s	.evalError

			; fp0 = result


.evalError		movea.l	$4.w,a6
			move.l	ptr_DosBase,a1
			LVO	CloseLibrary

.dosError		moveq	#0,d0
			rts



			section data,data

string_DosName		dc.b	"dos.library",0

string_TestInput	dc.b	"(5*4+3)-1",0		; 22

			cnop	0,4			

			section bss,bss


ptr_DosBase		ds.l	1
		


			include RPN.i
			include	RPN.s
