

			section code,code	


			; --------------------------------------
			; _ConvertToRPN
			; --------------------------------------
			; Input:	a0 = String to parse
			;		a1 = Buffer to fill RPN
			; Output:	d0 = 0 (Success), otherwise error number

_ConvertToRPN		movem.l	d1-d4/a0-a2,-(sp)
			lea	data_OperatorStack,a2
			move.b	#' ',-(a2)			; For safety, push space on top of OP stack
			moveq	#1,d4				; d4 = 1: expecting operand (for unary '-')

.nextByte		move.b	(a0)+,d0
			beq.s	.flushStack

			cmp.b	#' ',d0
			beq.s	.writeSpace
			cmp.b	#9,d0				; Tab
			beq.s	.writeSpace

			bsr	.checkOperator
			move.l	d0,d2				; d2 = Current token
			move.l	d1,d3				; d3 = Current priority

			cmp.l	#0,d3
			bne.s	.operatorStack

			move.b	d2,(a1)+			; Write non-operator to output
			moveq	#0,d4				; Just saw operand
			bra.s	.nextByte

.writeSpace		move.b	#' ',(a1)+
			bra.s	.nextByte

.flushStack		move.b	(a2)+,d0
			cmp.b	#' ',d0				; Hit safety space -> finished
			beq.s	.done
			cmp.b	#'(',d0				; Leftover '(' -> syntax error
			beq.s	.syntaxError
			move.b	#' ',(a1)+
			move.b	d0,(a1)+
			bra.s	.flushStack

.done			clr.b	(a1)				; Null-terminate output
			moveq	#RESULT_Success,d0
.exit			movem.l	(sp)+,d1-d4/a0-a2
			tst.l	d0
			rts

.syntaxError		clr.b	(a1)
			moveq	#RESULT_SyntaxError,d0
			bra.s	.exit

.operatorStack		cmp.b	#1,d3
			beq.s	.pri1
			cmp.b	#4,d3
			beq.s	.endParentesis

			cmp.b	#'-',d2				; Unary '-' if expecting operand
			bne.s	.binaryOp
			tst.b	d4
			beq.s	.binaryOp
			move.b	d2,(a1)+			; Write '-' directly before number
			bra.s	.nextByte

.binaryOp		move.b	#' ',(a1)+			; Write seperator to output
			moveq	#1,d4				; Expect operand after binary op
			cmp.b	#2,d3
			beq.s	.pri2
			cmp.b	#3,d3
			beq.s	.pri3

.pushOperator		move.b	d2,-(a2)			; Write operator to stack
			bra.w	.nextByte

.popOperator		move.b	(a2)+,(a1)+			; Previous operator to output
			move.b	#' ',(a1)+			; Seperator after popped op
			bra.s	.pri2				; Loop to check next operator on stack

.pri1			moveq	#1,d4				; '(' -> expect operand & push
			bra.s	.pushOperator

.pri2
.pri3			move.b	(a2),d0				; d0 = Previous operator
			bsr	.checkOperator			; d1 = Previous priority
			cmp.b	d3,d1
			bge.s	.popOperator
			bra.s	.pushOperator

.endParentesis		move.b	#' ',(a1)+			; Seperator after number
			moveq	#0,d4				; Finished an operand
.endParenLoop		move.b	(a2)+,d0
			cmp.b	#'(',d0
			beq.w	.nextByte			; Discard '(' and continue
			cmp.b	#' ',d0
			beq.w	.syntaxError			; Unmatched ')'
			move.b	d0,(a1)+
			move.b	#' ',(a1)+
			bra.s	.endParenLoop


			; Inline routine
			; Input: d0 = byte to check
			; Result d1=0 (not an operator) or operator priority

.checkOperator		moveq	#0,d1

			cmp.b	#'(',d0
			beq.s	.checkOpSetPri1
			cmp.b	#'+',d0
			beq.s	.checkOpSetPri2
			cmp.b	#'-',d0
			beq.s	.checkOpSetPri2
			cmp.b	#'*',d0
			beq.s	.checkOpSetPri3
			cmp.b	#'/',d0
			beq.s	.checkOpSetPri3
			cmp.b	#')',d0
			beq.s	.checkOpSetEnd

			bra.s	.checkOpExit

.checkOpSetPri1		moveq	#1,d1
			bra.s	.checkOpExit

.checkOpSetPri2		moveq	#2,d1
			bra.s	.checkOpExit

.checkOpSetPri3		moveq	#3,d1
			bra.s	.checkOpExit

.checkOpSetEnd		moveq	#4,d1

.checkOpExit		rts



			; --------------------------------------
			; _EvaluateRPN
			; --------------------------------------
			; Input:	a5 = String to parse
			; Output:	d0 = 0 (Success), otherwise error number
			;		fp0 = Calculated result

_EvaluateRPN		movem.l	d4-d5/a0/a3-a4,-(sp)
			fmovem.x fp4-fp5,-(sp)

			moveq	#0,d4					; d4 = Positive number
			lea	data_CalcStack,a4			; Prepare calculation stack
			fmove.l	#0,fp0					; Push a 0 for safety
			fmove.d fp0,-(a4)

			movea.l	a5,a0
			bsr	_UpperCase

			moveq	#RESULT_Success,d5			; Return success unless specified error

.next			bsr	_NextToken
			cmp.b	#TOK_End,d0
			beq.w	.done
			cmp.b	#TOK_Error,d0
			beq.w	.invalidChar

			cmp.b	#TOK_Number,d0
			bne.s	.noNumber
.getDecimal		suba.l	#1,a5
			lea	data_TempBuffer,a0
			bsr	_GetDecimalString
			bsr	_DecStringToFloat
			bra.w	.pushFloat

.noNumber		cmp.b	#TOK_Decimal,d0
			bne.s	.noDecimal
			lea	data_TempBuffer,a0
			bsr	_GetDecimalString
			bsr	_DecStringToFloat
			bra.w	.pushFloat
			
.noDecimal		cmp.b	#TOK_Hex,d0
			bne.s	.noHex
			lea	data_TempBuffer,a0
			bsr	_GetHexString
			bsr	_HexStringToFloat
			bra.w	.pushFloat

.noHex			cmp.b	#TOK_Binary,d0
			bne.s	.noBinary
			lea	data_TempBuffer,a0
			bsr	_GetBinaryString
			bsr	_BinaryStringToFloat
			bra.w	.pushFloat

.noBinary		cmp.b	#TOK_Octal,d0
			bne.s	.noOctal
			lea	data_TempBuffer,a0
			bsr	_GetOctalString
			bsr	_OctalStringToFloat
			bra.w	.pushFloat

			; Pluss operator
.noOctal		cmp.b	#TOK_Pluss,d0
			bne.s	.noPluss
			
			lea	data_CalcStack-16,a3
			cmpa.l	a3,a4
			bhs.w	.stackUnderflow
			
			fmove.d (a4)+,fp4
			fmove.d (a4)+,fp5
			fadd	fp4,fp5
			fmove.d fp5,-(a4)
			bra.w	.next	

			; Minus operator or negative number
.noPluss		cmp.b	#TOK_Minus,d0
			bne.s	.noMinus

			move.b	(a5),d0
			cmp.b	#'#',d0
			beq.s	.negative
			cmp.b	#'$',d0
			beq.s	.negative
			cmp.b	#'%',d0
			beq.s	.negative
			cmp.b	#'@',d0
			beq.s	.negative
			cmp.b	#'0',d0
			blo.s	.minusOperator
			cmp.b	#'9',d0
			bhi.s	.minusOperator

.negative		moveq	#1,d4				; - next number is negative
			bra.w	.next

.minusOperator		lea	data_CalcStack-16,a3
			cmpa.l	a3,a4
			bhs.w	.stackUnderflow

			fmove.d (a4)+,fp4
			fmove.d	(a4)+,fp5
			fsub	fp4,fp5
			fmove.d fp5,-(a4)
			bra.w	.next	

			; Multiply operator
.noMinus		cmp.b	#TOK_Multiply,d0
			bne.s	.noMultiply

			lea	data_CalcStack-16,a3
			cmpa.l	a3,a4
			bhs.w	.stackUnderflow
			
			fmove.d	(a4)+,fp4
			fmove.d	(a4)+,fp5
			fmul	fp4,fp5
			fmove.d	fp5,-(a4)
			bra.w	.next	

			; Smooth operator
.noMultiply		cmp.b	#TOK_Divide,d0
			bne.s	.noDivide

			lea	data_CalcStack-16,a3
			cmpa.l	a3,a4
			bhs.w	.stackUnderflow
			
			fmove.d	(a4)+,fp4
			fmove.d	(a4)+,fp5

			fmove.l	#0,fp0
			fcmp	fp0,fp4
			fbeq	.divByZero

			fdiv	fp4,fp5
			fmove.d	fp5,-(a4)
			bra.w	.next	

.noDivide		bra.w	.syntaxError

.done			fmove.d	(a4)+,fp0
			lea	data_CalcStack-8,a3
			cmpa.l	a3,a4
			bne.s	.stackError

.exit			move.l	d5,d0
			fmovem.x (sp)+,fp4-fp5
			movem.l	(sp)+,d4-d5/a0/a3-a4
			tst.l	d0
			rts
			
.pushFloat		lea	data_CalcStackStart,a3
			cmpa.l	a3,a4
			bls.s	.stackOverflow
			tst.l	d4
			beq.s	.pfNoNeg
			fneg	fp0
			moveq	#0,d4
.pfNoNeg		fmove.d	fp0,-(a4)
			bra.w	.next
			
.syntaxError		moveq	#RESULT_SyntaxError,d5
			bra.s	.exit

.invalidChar		moveq	#RESULT_InvalidChar,d5
			bra.s	.exit

.stackOverflow		moveq	#RESULT_StackOverflow,d5
			bra.s	.exit
			
.stackUnderflow		moveq	#RESULT_StackUnderflow,d5
			bra.s	.exit

.stackError		moveq	#RESULT_StackError,d5
			bra.s	.exit

.divByZero		moveq	#RESULT_DivideByZero,d5
			bra.s	.exit



			; -------------------------------------------------------
			; _GetDecimalString - Integer and floating point decimals
			; -------------------------------------------------------
			; Input:	a0 = buffer to fill
			;		a5 = String to parse
			; Output:	a0 = Decimal Number as string in buffer
			;		a5 = Advanced to next item

_GetDecimalString	movem.l	d0-d1/a0,-(sp)

			moveq	#0,d1			; d1 = dot-seen flag

			cmp.b	#'-',(a5)		; Leading '-' only
			bne.s	.nextByte
			move.b	(a5)+,(a0)+

.nextByte		move.b	(a5)+,d0

			cmp.b	#'0',d0
			blo.s	.noNumber
			cmp.b	#'9',d0
			bhi.s	.noNumber
			move.b	d0,(a0)+
			bra.s	.nextByte

.noNumber		cmp.b	#'.',d0
			bne.s	.done
			tst.b	d1			; No second '.'
			bne.s	.done
			moveq	#1,d1
			move.b	d0,(a0)+
			bra.s	.nextByte

.done			move.b	#0,(a0)
			suba.l	#1,a5
			movem.l	(sp)+,d0-d1/a0
			rts


			; ------------------------------------------------------
			; _GetHexString - We only support whole numbers with Hex
			; ------------------------------------------------------
			; Input:	a0 = buffer to fill
			;		a5 = String to parse
			; Output:	a0 = Hex Number as string in buffer
			;		a5 = Advanced to next item

_GetHexString		movem.l	d0/a0-a1,-(sp)

.nextByte		move.b	(a5)+,d0

			cmp.b	#'0',d0
			blo.s	.done
			cmp.b	#'F',d0
			bhi.s	.done
			cmp.b	#58,d0
			blo.s	.isHex
			cmp.b	#64,d0
			bhi.s	.isHex
			bra.s	.done

.isHex			move.b	-1(a5),(a0)+
			bra.s	.nextByte

.done			move.b	#0,(a0)
			suba.l	#1,a5
			movem.l	(sp)+,d0/a0-a1
			rts



			; ------------------------------------------------------------
			; _GetBinaryString - We only support whole numbers with Binary
			; ------------------------------------------------------------
			; Input:	a0 = buffer to fill
			;		a5 = String to parse
			; Output:	a0 = Binary Number as string in buffer
			;		a5 = Advanced to next item

_GetBinaryString	movem.l	d0/a0-a1,-(sp)

.nextByte		move.b	(a5)+,d0

			cmp.b	#'0',d0
			blo.s	.done
			cmp.b	#'1',d0
			bhi.s	.done

			move.b	-1(a5),(a0)+
			bra.s	.nextByte

.done			move.b	#0,(a0)
			suba.l	#1,a5
			movem.l	(sp)+,d0/a0-a1
			rts



			; ------------------------------------------------------------
			; _GetOctalString - We only support whole numbers with Octal
			; ------------------------------------------------------------
			; Input:	a0 = buffer to fill
			;		a5 = String to parse
			; Output:	a0 = Binary Number as string in buffer
			;		a5 = Advanced to next item

_GetOctalString		movem.l	d0/a0-a1,-(sp)

.nextByte		move.b	(a5)+,d0

			cmp.b	#'0',d0
			blo.s	.done
			cmp.b	#'7',d0
			bhi.s	.done

			move.b	-1(a5),(a0)+
			bra.s	.nextByte

.done			move.b	#0,(a0)
			suba.l	#1,a5
			movem.l	(sp)+,d0/a0-a1
			rts



			; --------------------------------------
			; _DecStringToFloat
			; --------------------------------------
			; Input:	a0 = Pointer to string
			; Output:	fp0 = Converted to float double

_DecStringToFloat	movem.l	d0-d1/a0,-(sp)
			fmovem.x fp1-fp2,-(sp)

			fmove.l	#0,fp0
			move.b	(a0),d1
			
.nextByte		move.b	(a0)+,d0
			cmp.b	#0,d0
			beq.s	.done
			cmp.b	#'.',d0
			beq.s	.isFloat
			cmp.b	#'-',d0
			beq.s	.nextByte

			sub.b	#'0',d0
			and.l	#$ff,d0
			
			fmul.l	#10,fp0
			fadd.l	d0,fp0
			bra.s	.nextByte

.isFloat		fmove.l	#10,fp2
.nextFloat		move.b	(a0)+,d0
			cmp.b	#0,d0
			beq.s	.done

			sub.b	#'0',d0
			and.l	#$ff,d0

			fmove.l	d0,fp1
			fdiv	fp2,fp1
			fadd	fp1,fp0
			fmul.l	#10,fp2
			bra.s	.nextFloat

.done			cmp.b	#'-',d1
			bne.s	.exit
			fneg	fp0
.exit			fmovem.x (sp)+,fp1-fp2
			movem.l	(sp)+,d0-d1/a0
			rts



			; --------------------------------------
			; _HexStringToFloat
			; --------------------------------------
			; Input:	a0 = Pointer to string
			; Output:	fp0 = Converted to float double

_HexStringToFloat	movem.l	d0-d1/a0,-(sp)

			moveq	#0,d0
.nextByte		move.b	(a0)+,d1
			cmp.b	#0,d1
			beq.s	.done

			cmp.b	#58,d1
			bhi.s	.letter
			sub.b	#'0',d1
			bra.s	.convert
.letter			sub.b	#55,d1

.convert		and.l	#$ff,d1
			lsl.l	#4,d0
			or.l	d1,d0
			bra.s	.nextByte

.done			fmove.l	d0,fp0
			movem.l	(sp)+,d0-d1/a0
			rts



			; --------------------------------------
			; _BinaryStringToFloat
			; --------------------------------------
			; Input:	a0 = Pointer to string
			; Output:	fp0 = Converted to float double

_BinaryStringToFloat	movem.l	d0-d1/a0,-(sp)

			moveq	#0,d0
.nextByte		move.b	(a0)+,d1
			cmp.b	#0,d1
			beq.s	.done

			sub.b	#'0',d1

			and.l	#$ff,d1
			lsl.l	#1,d0
			or.l	d1,d0
			bra.s	.nextByte

.done			fmove.l	d0,fp0
			movem.l	(sp)+,d0-d1/a0
			rts



			; --------------------------------------
			; _OctalStringToFloat
			; --------------------------------------
			; Input:	a0 = Pointer to string
			; Output:	fp0 = Converted to float double

_OctalStringToFloat	movem.l	d0-d1/a0,-(sp)

			moveq	#0,d0
.nextByte		move.b	(a0)+,d1
			cmp.b	#0,d1
			beq.s	.done

			sub.b	#'0',d1

			and.l	#$ff,d1
			lsl.l	#3,d0
			or.l	d1,d0
			bra.s	.nextByte

.done			fmove.l	d0,fp0
			movem.l	(sp)+,d0-d1/a0
			rts



			; --------------------------------------
			; _NextToken
			; --------------------------------------
			; Input:	a5 = String to parse
			; Output:	d0 = TokenType
			;		a5 = Advanced to next item
			
_NextToken		movem.l	d1-d2/d5/a0,-(sp)

			move.l	#TOK_Error,d5
			moveq	#0,d0
.nextByte		move.b	(a5)+,d0

			cmp.b	#32,d0					; Space
			beq.s	.nextByte
			cmp.b	#9,d0					; Tab
			beq.s	.nextByte
			cmp.b	#10,d0					; Linefeed
			beq.s	.nextByte
			cmp.b	#13,d0					; Carriage Return
			beq.s	.nextByte
			cmp.b	#0,d0					; End of string
			bne.s	.noEnd
			move.l	#TOK_End,d5
			bra.s	.done
			
.noEnd			lea	data_TokenTable,a0
.nextTable		move.b	(a0)+,d1
			cmp.b	#0,d1
			beq.s	.done

			move.b	(a0)+,d2
			cmp.b	d0,d1
			bne.s	.nextTable
			move.b	d2,d5


.done			move.l	d5,d0
			movem.l	(sp)+,d1-d2/d5/a0
			rts



			; --------------------------------------
			; _UpperCase
			; --------------------------------------
			; Input:	a0 = String to convert
			;

_UpperCase		movem.l	d0/a0,-(sp)

.nextByte		move.b	(a0)+,d0
			beq.s	.done
			cmp.b	#'a',d0
			blo.s	.nextByte
			cmp.b	#'z',d0
			bhi.s	.nextByte

			sub.l	#32,d0
			move.b	d0,-1(a0)
			bra.s	.nextByte

.done			movem.l	(sp)+,d0/a0
			rts



			section data,data

data_TokenTable		dc.b	'#',TOK_Decimal
			dc.b	'$',TOK_Hex
			dc.b	'%',TOK_Binary
			dc.b	'@',TOK_Octal
			dc.b	'+',TOK_Pluss
			dc.b	'-',TOK_Minus
			dc.b	'*',TOK_Multiply
			dc.b	'/',TOK_Divide
			dc.b	'0',TOK_Number
			dc.b	'1',TOK_Number
			dc.b	'2',TOK_Number
			dc.b	'3',TOK_Number
			dc.b	'4',TOK_Number
			dc.b	'5',TOK_Number
			dc.b	'6',TOK_Number
			dc.b	'7',TOK_Number
			dc.b	'8',TOK_Number
			dc.b	'9',TOK_Number
			dc.b	0,0
			

			section bss,bss


data_TempBuffer		ds.b	256
data_RPNBuffer		ds.b	1024

data_OperatorStackStart	ds.b	256
data_OperatorStack

data_CalcStackStart	ds.b	8*128
data_CalcStack
		


