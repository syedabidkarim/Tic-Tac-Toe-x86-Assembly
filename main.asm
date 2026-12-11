
; Board uses nine bytes and zero-based indices; all nine cells are playable.
; Winning combinations are stored in a table shared by win detection and the computer.
; Undo and redo store triples (row, column, player), with one-based row and column.
; Replay transfers moves between the same two stacks without updating scores.
; The console is redrawn using Irvine32, and scores are saved as three decimal lines.

INCLUDE Irvine32.inc

EMPTY_CELL EQU 0
X_MARK EQU 'X'
O_MARK EQU 'O'
BASE_COLOR EQU 7

.data

board BYTE 9 DUP(0)
winningLines BYTE 0,1,2, 3,4,5, 6,7,8, 0,3,6
             BYTE 1,4,7, 2,5,8, 0,4,8, 2,4,6
corners BYTE 0,2,6,8

undoStack BYTE 27 DUP(0)
redoStack BYTE 27 DUP(0)
undoCount DWORD 0
redoCount DWORD 0

selectedCell DWORD 0
currentPlayer BYTE X_MARK
gameMode BYTE 1                ; 1 = two players, 2 = computer
roundOver BYTE 0
resultMark BYTE 0
winLine DWORD -1
messagePtr DWORD OFFSET msgReady

xWins DWORD 0
oWins DWORD 0
draws DWORD 0
scoreFile BYTE "tictactoe.txt",0
fileHandle DWORD ?
fileBuffer BYTE 128 DUP(0)
fileLength DWORD 0
fileError BYTE 0

heading BYTE "TIC-TAC-TOE | UNDO / REDO / REPLAY",0
menu1 BYTE "1. Two players",0
menu2 BYTE "2. Against computer (you are X)",0
menuHelp BYTE "Press 1 or 2 to start, or Esc to exit.",0
exitText BYTE "Are you sure you want to exit?",0
exitTitle BYTE "Exit Tic-Tac-Toe",0
mode1Text BYTE "Mode: Two players",0
mode2Text BYTE "Mode: vs Computer",0
turnText BYTE "Turn: ",0
overText BYTE "Round finished",0
scoreTitle BYTE "SCORES",0
xScoreText BYTE "X wins: ",0
oScoreText BYTE "O wins: ",0
drawScoreText BYTE "Draws : ",0
historyTitle BYTE "MOVE HISTORY",0
helpText BYTE "Arrows: Move  Enter: Play  U: Undo  R: Redo  V: Replay  N: New  Esc: Exit",0
fileErrorText BYTE "Score file error",0
msgReady BYTE "Select a free cell and press Enter.",0
msgFilled BYTE "That cell is already filled.",0
msgUndo BYTE "Move(s) undone.",0
msgRedo BYTE "Move(s) redone.",0
msgNoUndo BYTE "Not enough moves to undo.",0
msgNoRedo BYTE "Not enough moves to redo.",0
msgThinking BYTE "Computer is thinking...",0
msgXWin BYTE "X wins! Press V to replay or N for a new round.",0
msgOWin BYTE "O wins! Press V to replay or N for a new round.",0
msgDraw BYTE "Draw! Press V to replay or N for a new round.",0
msgReplay BYTE "Replaying the round...",0
msgFinishFirst BYTE "Finish this round before using V or N.",0

gridHorizontal BYTE "+-----+-----+-----+",0
gridVertical BYTE "|     |     |     |",0
cellBlank BYTE "     ",0
cellMiddle BYTE "     ",0

; Print a string at a fixed console position.
SHOW_TEXT MACRO r, c, strName
    mov dh,r
    mov dl,c
    call Gotoxy
    mov edx,OFFSET strName
    call WriteString
ENDM

.code

; ----- Main game loop -----
main PROC
    call LoadScores
    call ChooseMode
    call NewRound

MainLoop:
    call DrawScreen
    call WaitKey

    cmp al,27
    je ExitRequested
    cmp al,0
    je ArrowInput
    cmp al,13
    je PlayInput

    and al,0DFh                  ; accept lowercase and uppercase
    cmp al,'U'
    je UndoInput
    cmp al,'R'
    je RedoInput
    cmp al,'V'
    je ReplayInput
    cmp al,'N'
    je NewInput
    jmp MainLoop

ArrowInput:
    cmp roundOver,0
    jne MainLoop
    call MoveSelection
    jmp MainLoop

PlayInput:
    cmp roundOver,0
    jne EndedInput
    mov eax,selectedCell
    call MakeMove

    ; Only a successful human move can hand the turn to O.
    cmp roundOver,0
    jne MainLoop
    cmp gameMode,2
    jne MainLoop
    cmp currentPlayer,O_MARK
    jne MainLoop
    call ComputerTurn
    jmp MainLoop

UndoInput:
    cmp roundOver,0
    jne EndedInput
    call UndoAction
    jmp MainLoop

RedoInput:
    cmp roundOver,0
    jne EndedInput
    call RedoAction
    jmp MainLoop

ReplayInput:
    cmp roundOver,1
    jne FinishFirst
    call ReplayRound
    jmp MainLoop

NewInput:
    cmp roundOver,1
    jne FinishFirst
    call NewRound
    jmp MainLoop

FinishFirst:
    mov messagePtr,OFFSET msgFinishFirst
    jmp MainLoop

EndedInput:
    call SetEndMessage
    jmp MainLoop

ExitRequested:
    call ConfirmExit
    cmp eax,6
    jne MainLoop
    mov eax,BASE_COLOR
    call SetTextColor
    call Clrscr
    exit
main ENDP

; ----- Menu and keyboard -----
WaitKey PROC
KeyPoll:
    mov eax,10
    call Delay
    call ReadKey
    jz KeyPoll
    ret
WaitKey ENDP

ConfirmExit PROC USES ebx edx
    mov ebx,OFFSET exitTitle
    mov edx,OFFSET exitText
    call MsgBoxAsk
    ret
ConfirmExit ENDP

ChooseMode PROC
MenuAgain:
    mov eax,BASE_COLOR
    call SetTextColor
    call Clrscr
    SHOW_TEXT 0,10,heading
    SHOW_TEXT 3,10,menu1
    SHOW_TEXT 5,10,menu2
    SHOW_TEXT 8,10,menuHelp
    call WaitKey
    cmp al,'1'
    je MenuTwo
    cmp al,'2'
    je MenuComputer
    cmp al,27
    jne MenuAgain
    call ConfirmExit
    cmp eax,6
    jne MenuAgain
    exit
MenuTwo:
    mov gameMode,1
    ret
MenuComputer:
    mov gameMode,2
    ret
ChooseMode ENDP

MoveSelection PROC USES eax ebx ecx edx
    mov bl,ah                    ; arrow scan code
    mov eax,selectedCell
    xor edx,edx
    mov ecx,3
    div ecx                      ; EAX = row, EDX = column
    cmp bl,48h
    je MoveUp
    cmp bl,50h
    je MoveDown
    cmp bl,4Bh
    je MoveLeft
    cmp bl,4Dh
    je MoveRight
    ret
MoveUp:
    cmp eax,0
    je SelectionDone
    sub selectedCell,3
    jmp SelectionDone
MoveDown:
    cmp eax,2
    je SelectionDone
    add selectedCell,3
    jmp SelectionDone
MoveLeft:
    cmp edx,0
    je SelectionDone
    dec selectedCell
    jmp SelectionDone
MoveRight:
    cmp edx,2
    je SelectionDone
    inc selectedCell
SelectionDone:
    mov messagePtr,OFFSET msgReady
    ret
MoveSelection ENDP

ClearBoard PROC USES eax ecx edi
    cld
    mov edi,OFFSET board
    mov ecx,LENGTHOF board
    xor eax,eax
    rep stosb
    ret
ClearBoard ENDP

NewRound PROC
    call ClearBoard
    mov undoCount,0
    mov redoCount,0
    mov selectedCell,0
    mov currentPlayer,X_MARK
    mov roundOver,0
    mov resultMark,0
    mov winLine,-1
    mov messagePtr,OFFSET msgReady
    ret
NewRound ENDP

; ----- Console rendering -----
DrawScreen PROC USES eax edx
    mov eax,BASE_COLOR
    call SetTextColor
    call Clrscr
    SHOW_TEXT 0,10,heading
    call DrawBoard
    call DrawPanel
    mov eax,BASE_COLOR
    call SetTextColor
    SHOW_TEXT 20,0,helpText
    mov dh,22
    mov dl,0
    call Gotoxy
    mov edx,messagePtr
    call WriteString
    mov dh,23
    mov dl,0
    call Gotoxy
    ret
DrawScreen ENDP

DrawBoard PROC USES eax ebx edx
    xor ebx,ebx
GridLoop:
    mov dh,bl
    add dh,3
    mov dl,10
    call Gotoxy
    mov edx,OFFSET gridVertical
    test ebx,3
    jnz GridWrite
    mov edx,OFFSET gridHorizontal
GridWrite:
    call WriteString
    inc ebx
    cmp ebx,13
    jb GridLoop

    xor ebx,ebx
DrawCells:
    mov eax,ebx
    call DrawCell
    inc ebx
    cmp ebx,9
    jb DrawCells
    mov eax,BASE_COLOR
    call SetTextColor
    ret
DrawBoard ENDP

; EAX = zero-based cell index. Fill its complete 5 x 3 interior.
DrawCell PROC USES eax ebx ecx edx esi edi
    LOCAL cellRow:BYTE, cellCol:BYTE
    mov esi,eax
    mov ebx,BASE_COLOR
    mov al,board[esi]
    cmp al,X_MARK
    jne ColorO
    mov ebx,12                   ; light red
    jmp CellBackground
ColorO:
    cmp al,O_MARK
    jne ColorEmpty
    mov ebx,11                   ; light cyan
    jmp CellBackground
ColorEmpty:
    mov ebx,8                    ; gray
CellBackground:
    cmp roundOver,0
    jne WinningColor
    cmp esi,selectedCell
    jne WinningColor
    or ebx,10h                   ; blue selection background
    cmp al,X_MARK
    je WinningColor
    cmp al,O_MARK
    je WinningColor
    mov ebx,17h                  ; light gray on blue
WinningColor:
    cmp winLine,-1
    je CellColorReady
    mov eax,winLine
    lea edi,[eax+eax*2]
    xor ecx,ecx
WinColorLoop:
    movzx eax,winningLines[edi+ecx]
    cmp eax,esi
    je GreenCell
    inc ecx
    cmp ecx,3
    jb WinColorLoop
    jmp CellColorReady
GreenCell:
    and ebx,0Fh
    or ebx,20h                   ; green winning background
CellColorReady:
    mov eax,ebx
    call SetTextColor

    mov eax,esi
    xor edx,edx
    mov ecx,3
    div ecx
    shl eax,2
    add al,4                     ; first interior row
    mov cellRow,al
    imul edx,6
    add dl,11                    ; first interior column
    mov cellCol,dl

    mov al,board[esi]
    cmp al,EMPTY_CELL
    jne StoreCellChar
    mov eax,esi
    add al,'1'
StoreCellChar:
    mov cellMiddle[2],al

    mov dh,cellRow
    mov dl,cellCol
    call Gotoxy
    mov edx,OFFSET cellBlank
    call WriteString
    mov dh,cellRow
    inc dh
    mov dl,cellCol
    call Gotoxy
    mov edx,OFFSET cellMiddle
    call WriteString
    mov dh,cellRow
    add dh,2
    mov dl,cellCol
    call Gotoxy
    mov edx,OFFSET cellBlank
    call WriteString
    ret
DrawCell ENDP

DrawPanel PROC USES eax ebx edx esi
    mov eax,BASE_COLOR
    call SetTextColor
    cmp gameMode,2
    je PanelComputer
    SHOW_TEXT 3,40,mode1Text
    jmp PanelTurn
PanelComputer:
    SHOW_TEXT 3,40,mode2Text
PanelTurn:
    cmp roundOver,0
    jne PanelOver
    SHOW_TEXT 4,40,turnText
    mov al,currentPlayer
    call WriteChar
    jmp PanelScores
PanelOver:
    SHOW_TEXT 4,40,overText
PanelScores:
    SHOW_TEXT 6,40,scoreTitle
    SHOW_TEXT 7,40,xScoreText
    mov eax,xWins
    call WriteDec
    SHOW_TEXT 8,40,oScoreText
    mov eax,oWins
    call WriteDec
    SHOW_TEXT 9,40,drawScoreText
    mov eax,draws
    call WriteDec
    SHOW_TEXT 10,40,historyTitle

    xor ebx,ebx
HistoryLoop:
    cmp ebx,undoCount
    jae HistoryDone
    mov dh,bl
    add dh,11
    mov dl,40
    call Gotoxy
    mov eax,ebx
    inc eax
    call WriteDec
    mov al,'.'
    call WriteChar
    mov al,' '
    call WriteChar
    lea esi,[ebx+ebx*2]
    add esi,OFFSET undoStack
    mov al,[esi+2]
    call WriteChar
    mov al,' '
    call WriteChar
    mov al,'('
    call WriteChar
    movzx eax,BYTE PTR [esi]
    call WriteDec
    mov al,','
    call WriteChar
    movzx eax,BYTE PTR [esi+1]
    call WriteDec
    mov al,')'
    call WriteChar
    inc ebx
    jmp HistoryLoop
HistoryDone:
    cmp fileError,0
    je PanelDone
    SHOW_TEXT 21,40,fileErrorText
PanelDone:
    ret
DrawPanel ENDP

; ----- Move and result handling -----
TogglePlayer PROC
    cmp currentPlayer,X_MARK
    jne TurnToX
    mov currentPlayer,O_MARK
    ret
TurnToX:
    mov currentPlayer,X_MARK
    ret
TogglePlayer ENDP

; AL = player. EAX returns winning-line index (0..7), or -1.
FindWin PROC USES ebx ecx edx esi
    mov bl,al
    xor ecx,ecx
    xor esi,esi
CheckLine:
    movzx edx,winningLines[esi]
    cmp board[edx],bl
    jne NextLine
    movzx edx,winningLines[esi+1]
    cmp board[edx],bl
    jne NextLine
    movzx edx,winningLines[esi+2]
    cmp board[edx],bl
    jne NextLine
    mov eax,ecx
    ret
NextLine:
    add esi,3
    inc ecx
    cmp ecx,8
    jb CheckLine
    mov eax,-1
    ret
FindWin ENDP

; EAX = zero-based cell index. A valid move clears the redo stack.
MakeMove PROC USES eax esi
    mov esi,eax
    cmp board[esi],EMPTY_CELL
    jne FilledMove
    mov al,currentPlayer
    mov board[esi],al
    mov eax,esi
    call PushUndo
    mov redoCount,0
    mov al,currentPlayer
    call FindWin
    cmp eax,-1
    jne WinningMove
    cmp undoCount,LENGTHOF board
    je DrawMove
    call TogglePlayer
    mov messagePtr,OFFSET msgReady
    ret
FilledMove:
    mov messagePtr,OFFSET msgFilled
    ret
WinningMove:
    mov winLine,eax
    mov al,currentPlayer
    mov resultMark,al
    cmp al,X_MARK
    jne CountOWin
    inc xWins
    jmp FinishRound
CountOWin:
    inc oWins
    jmp FinishRound
DrawMove:
    mov resultMark,'D'
    inc draws
FinishRound:
    mov roundOver,1
    call SetEndMessage
    call SaveScores
    ret
MakeMove ENDP

SetEndMessage PROC
    cmp resultMark,X_MARK
    je EndX
    cmp resultMark,O_MARK
    je EndO
    mov messagePtr,OFFSET msgDraw
    ret
EndX:
    mov messagePtr,OFFSET msgXWin
    ret
EndO:
    mov messagePtr,OFFSET msgOWin
    ret
SetEndMessage ENDP

; ----- Undo and redo stacks -----
; EAX = cell index. Push a triple (row, column, current player).
PushUndo PROC USES eax ebx ecx edx edi
    mov ebx,undoCount
    lea edi,[ebx+ebx*2]
    xor edx,edx
    mov ecx,3
    div ecx
    inc eax
    inc edx
    mov undoStack[edi],al
    mov undoStack[edi+1],dl
    mov al,currentPlayer
    mov undoStack[edi+2],al
    inc undoCount
    ret
PushUndo ENDP

; ESI points to a triple. Return (row - 1) * 3 + column - 1.
EntryToCell PROC USES edx
    movzx eax,BYTE PTR [esi]
    dec eax
    imul eax,3
    movzx edx,BYTE PTR [esi+1]
    dec edx
    add eax,edx
    ret
EntryToCell ENDP

UndoOne PROC USES eax ebx esi edi
    cmp undoCount,0
    je UndoOneDone
    dec undoCount
    mov ebx,undoCount
    lea esi,[ebx+ebx*2]
    add esi,OFFSET undoStack
    mov ebx,redoCount
    lea edi,[ebx+ebx*2]
    add edi,OFFSET redoStack
    mov ax,[esi]
    mov [edi],ax
    mov al,[esi+2]
    mov [edi+2],al
    mov currentPlayer,al
    inc redoCount
    call EntryToCell
    mov board[eax],EMPTY_CELL
UndoOneDone:
    ret
UndoOne ENDP

RedoOne PROC USES eax ebx edx esi edi
    cmp redoCount,0
    je RedoOneDone
    dec redoCount
    mov ebx,redoCount
    lea esi,[ebx+ebx*2]
    add esi,OFFSET redoStack
    mov ebx,undoCount
    lea edi,[ebx+ebx*2]
    add edi,OFFSET undoStack
    mov ax,[esi]
    mov [edi],ax
    mov al,[esi+2]
    mov [edi+2],al
    mov currentPlayer,al
    inc undoCount
    call EntryToCell
    mov dl,currentPlayer
    mov board[eax],dl
    call TogglePlayer
RedoOneDone:
    ret
RedoOne ENDP

UndoAction PROC
    cmp gameMode,2
    je UndoPair
    cmp undoCount,1
    jb NoUndo
    call UndoOne
    jmp UndoSuccess
UndoPair:
    cmp undoCount,2
    jb NoUndo
    call UndoOne
    call UndoOne
UndoSuccess:
    mov messagePtr,OFFSET msgUndo
    ret
NoUndo:
    mov messagePtr,OFFSET msgNoUndo
    ret
UndoAction ENDP

RedoAction PROC
    cmp gameMode,2
    je RedoPair
    cmp redoCount,1
    jb NoRedo
    call RedoOne
    jmp RedoSuccess
RedoPair:
    cmp redoCount,2
    jb NoRedo
    call RedoOne
    call RedoOne
RedoSuccess:
    mov messagePtr,OFFSET msgRedo
    ret
NoRedo:
    mov messagePtr,OFFSET msgNoRedo
    ret
RedoAction ENDP

; ----- Computer player -----
; AL = mark to test. Try every free cell and use the winning-lines table.
; EAX = first winning cell, or -1. The board is restored after every test.
FindThreat PROC USES ebx esi
    mov bl,al
    xor esi,esi
ThreatLoop:
    cmp board[esi],EMPTY_CELL
    jne ThreatNext
    mov board[esi],bl
    mov al,bl
    call FindWin
    mov board[esi],EMPTY_CELL
    cmp eax,-1
    jne ThreatFound
ThreatNext:
    inc esi
    cmp esi,9
    jb ThreatLoop
    mov eax,-1
    ret
ThreatFound:
    mov eax,esi
    ret
FindThreat ENDP

ChooseComputerMove PROC USES esi
    mov al,O_MARK
    call FindThreat
    cmp eax,-1
    jne ComputerChoiceDone
    mov al,X_MARK
    call FindThreat
    cmp eax,-1
    jne ComputerChoiceDone
    cmp board[4],EMPTY_CELL
    jne TryCorners
    mov eax,4
    ret
TryCorners:
    xor esi,esi
CornerLoop:
    movzx eax,corners[esi]
    cmp board[eax],EMPTY_CELL
    je ComputerChoiceDone
    inc esi
    cmp esi,4
    jb CornerLoop
    xor eax,eax
FirstFreeLoop:
    cmp board[eax],EMPTY_CELL
    je ComputerChoiceDone
    inc eax
    cmp eax,9
    jb FirstFreeLoop
    mov eax,-1
ComputerChoiceDone:
    ret
ChooseComputerMove ENDP

ComputerTurn PROC
    mov messagePtr,OFFSET msgThinking
    call DrawScreen
    mov eax,500
    call Delay
    call ChooseComputerMove
    cmp eax,-1
    je ComputerTurnDone
    call MakeMove
ComputerTurnDone:
    ret
ComputerTurn ENDP

; ----- Replay: no additional move history or score updates -----
ReplayRound PROC USES eax ebx esi
    mov ebx,winLine
    movzx esi,currentPlayer
    mov winLine,-1
    mov redoCount,0
ReplayUndo:
    cmp undoCount,0
    je ReplayStart
    call UndoOne
    jmp ReplayUndo
ReplayStart:
    call ClearBoard              ; clear all nine cells
    mov messagePtr,OFFSET msgReplay
    call DrawScreen
ReplayLoop:
    cmp redoCount,0
    je ReplayDone
    mov eax,700
    call Delay
    call RedoOne
    call DrawScreen
    jmp ReplayLoop
ReplayDone:
    mov winLine,ebx
    mov eax,esi
    mov currentPlayer,al
    call SetEndMessage
    ret
ReplayRound ENDP

; ----- Persistent scores -----
; File format: X wins, O wins, draws, one unsigned decimal per line.
LoadScores PROC USES eax ecx edx esi
    mov edx,OFFSET scoreFile
    call OpenInputFile
    cmp eax,-1
    je LoadDone                  ; a missing file means 0,0,0
    mov fileHandle,eax
    mov edx,OFFSET fileBuffer
    mov ecx,SIZEOF fileBuffer - 1
    call ReadFromFile
    jc LoadFailed
    mov fileBuffer[eax],0
    mov eax,fileHandle
    call CloseFile
    mov esi,OFFSET fileBuffer
    call ReadNumber
    mov xWins,eax
    call ReadNumber
    mov oWins,eax
    call ReadNumber
    mov draws,eax
    jmp LoadDone
LoadFailed:
    mov fileError,1
    mov eax,fileHandle
    call CloseFile
LoadDone:
    ret
LoadScores ENDP

; ESI = current buffer position. Return a decimal number in EAX.
ReadNumber PROC USES edx
    xor eax,eax
SkipWhitespace:
    mov dl,[esi]
    cmp dl,0
    je ReadNumberDone
    cmp dl,'0'
    jb SkipChar
    cmp dl,'9'
    jbe ParseDigits
SkipChar:
    inc esi
    jmp SkipWhitespace
ParseDigits:
    movzx edx,BYTE PTR [esi]
    cmp dl,'0'
    jb ReadNumberDone
    cmp dl,'9'
    ja ReadNumberDone
    imul eax,10
    sub edx,'0'
    add eax,edx
    inc esi
    jmp ParseDigits
ReadNumberDone:
    ret
ReadNumber ENDP

; EAX = value; EDI = output position. Append digits and CR/LF.
AppendNumber PROC USES eax ebx ecx edx
    mov ebx,10
    xor ecx,ecx
SplitDigits:
    xor edx,edx
    div ebx
    push edx
    inc ecx
    test eax,eax
    jnz SplitDigits
WriteDigits:
    pop eax
    add al,'0'
    mov [edi],al
    inc edi
    loop WriteDigits
    mov BYTE PTR [edi],13
    mov BYTE PTR [edi+1],10
    add edi,2
    ret
AppendNumber ENDP

SaveScores PROC USES eax ecx edx edi
    mov fileError,0
    mov edi,OFFSET fileBuffer
    mov eax,xWins
    call AppendNumber
    mov eax,oWins
    call AppendNumber
    mov eax,draws
    call AppendNumber
    sub edi,OFFSET fileBuffer
    mov fileLength,edi

    mov edx,OFFSET scoreFile
    call CreateOutputFile
    cmp eax,-1
    je SaveFailed
    mov fileHandle,eax
    mov edx,OFFSET fileBuffer
    mov ecx,fileLength
    call WriteToFile
    jc WriteFailed
    cmp eax,fileLength
    jne WriteFailed
    mov eax,fileHandle
    call CloseFile
    ret
WriteFailed:
    mov eax,fileHandle
    call CloseFile
SaveFailed:
    mov fileError,1
    ret
SaveScores ENDP

END main
