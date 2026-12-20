; ============================================================
;  WORD SNATCHERS v6  -  8086 assembly, DOS text mode, EXE
;
;  A saucer hovers over a sleeping city and fires a magenta
;  tractor beam. The scrambled tiles of a word ride the beam UP
;  toward it. Unscramble and type the word before they arrive,
;  or the aliens scramble the tiles and snatch them.
;
;  Works with TASM and MASM (no assembler-specific directives).
;    TASM:  tasm snatch6.asm      then   tlink snatch6.obj
;    MASM:  ml /c snatch6.asm     then   link snatch6.obj
;
;  Keys:  A-Z       type the word
;         BACKSPACE delete a letter (hinted letters are locked)
;         SPACE     reshuffle the tiles
;         TAB       hint: reveal next letter, halves the points
;         ESC       quit
; ============================================================
.model small
.stack 200h

RISETK  equ 30                  ; clock ticks per beam step (~1.6 s)
GAMETK  equ 1638                ; 90 seconds
WLEN    equ 6                   ; every word has 6 letters
TOPROW  equ 6                   ; tile row where the saucer snatches
BOTROW  equ 15                  ; tile row where words start
VSEG    equ 0B800h              ; colour text video memory
NWORDS  equ 16
BARCOL  equ 58                  ; time bar start column
BARW    equ 18                  ; time bar width

; Txt  string, attr, row, col      (prints a $-string)
Txt macro pS,pA,pR,pC
        lea  si, pS
        mov  bl, pA
        mov  dh, pR
        mov  dl, pC
        call PStr
endm

.data
tbl     dw w0,d0,w1,d1,w2,d2,w3,d3
        dw w4,d4,w5,d5,w6,d6,w7,d7
        dw w8,d8,w9,d9,w10,d10,w11,d11
        dw w12,d12,w13,d13,w14,d14,w15,d15

w0  db 'LAUDED'
d0  db 'extolled; praised$'
w1  db 'PLANET'
d1  db 'a body that orbits a star$'
w2  db 'ROCKET'
d2  db 'a vehicle launched into space$'
w3  db 'MEMORY'
d3  db 'the ability to recall things$'
w4  db 'GARDEN'
d4  db 'a plot where flowers grow$'
w5  db 'WINDOW'
d5  db 'a glass opening in a wall$'
w6  db 'FOREST'
d6  db 'a large area covered in trees$'
w7  db 'BRIDGE'
d7  db 'a structure that spans a river$'
w8  db 'CANDLE'
d8  db 'a wax stick with a wick$'
w9  db 'SILVER'
d9  db 'a shiny white metal$'
w10 db 'GUITAR'
d10 db 'a stringed musical instrument$'
w11 db 'ISLAND'
d11 db 'land surrounded by water$'
w12 db 'CASTLE'
d12 db 'a fortified home of a king$'
w13 db 'DRAGON'
d13 db 'a fire-breathing legend$'
w14 db 'PENCIL'
d14 db 'writes with graphite$'
w15 db 'TUNNEL'
d15 db 'a passage dug underground$'

; stars: row, col, char   (all outside the saucer and the beam)
stars   db 1,5,'.',   1,12,'*',  1,21,'.',  1,52,'*',  1,60,'.'
        db 1,70,'*',  1,77,'.',  2,3,'.',   2,18,'*',  2,24,'.'
        db 2,56,'.',  2,66,'*',  2,74,'.',  3,10,'*',  3,26,'.'
        db 3,58,'*',  3,72,'.',  4,7,'.',   4,22,'*',  4,60,'.'
        db 4,76,'*',  5,13,'.',  5,27,'*',  5,53,'.',  5,69,'*'
        db 7,11,'.',  7,66,'.',  8,16,'*',  8,64,'.',  9,12,'.'
        db 9,68,'*',  10,17,'.', 10,62,'*'
        db 0FFh

twk     db 08h,07h,0Fh,07h              ; star twinkle cycle
rainb   db 0Ch,0Eh,0Ah,0Bh,09h,0Dh,0Eh,0Fh
tileA   db 8Fh,8Fh,8Fh,8Fh,8Fh,8Fh      ; all tiles: white on blue
sSky    db 220,219,220,32,219,219,220,32,'$'

scram   db WLEN dup(0)
typed   db WLEN dup(0)
ansPtr  dw 0
defPtr  dw 0
tlen    dw 0
hpos    dw 0                    ; letters locked by hints
hints   db 0
lastIdx db 255
lRow    db BOTROW
fcnt    db 0                    ; animation frame counter
streak  db 0
newB    db 0
sbAttr  db 08h                  ; slot border colour
bmHi    db 0Dh                  ; beam colours: light magenta
bmLo    db 05h                  ;               magenta
bmEnd   db BOTROW               ; last beam row
lastT   dw 0
aTick   dw 0
gTick   dw 0
dTmp    dw 0
nTmp    dw 0
seed    dw 0
score   dw 0
pts     dw 0
best    dw 0

sScoreL db 'SCORE$'
sComboL db 'COMBO x$'
sBar    db '<< WORD SNATCHERS >>$'
sTimeL  db 'TIME$'
sRisk   db 'RISK$'
sTitle  db 'W O R D   S N A T C H E R S$'
sHow    db ' HOW TO PLAY $'
sB1     db ' A-Z    $'
sB2     db ' SPACE  $'
sB3     db ' TAB    $'
sB4     db ' BKSP   $'
sB5     db ' ESC    $'
sD1     db 'type the word before it rises$'
sD2     db 'reshuffle the tiles$'
sD3     db 'reveal a letter (half points)$'
sD4     db 'delete your last letter$'
sD5     db 'quit the game$'
sTipT   db 'Faster = more points  ',4,'  Combos = bonus  ',4,'  Hints halve points$'
sStart  db 'PRESS ANY KEY TO START$'
sK1     db ' SPACE $'
sK1l    db ' shuffle  $'
sK2     db ' TAB $'
sK2l    db ' hint  $'
sK3     db ' BKSP $'
sK3l    db ' delete  $'
sK4     db ' ESC $'
sK4l    db ' quit $'
sClue   db ' CLUE $'
sOk     db 'CORRECT!  +$'
sNo     db 'NOT QUITE... TRY AGAIN$'
sSnatch db 'SNATCHED!  The correct word is shown above.$'
sOver   db '*** TIME IS UP ***$'
sFinal  db 'FINAL SCORE :$'
sBest   db 'BEST SCORE  :$'
sRank   db 'RANK        :$'
sRk1    db 'ROOKIE       $'
sRk2    db 'SKY SCOUT    $'
sRk3    db 'ALIEN HUNTER $'
sRk4    db 'GALAXY MASTER$'
sNew    db 'NEW BEST SCORE!$'
sAgain  db 'Press R to play again, ESC to exit$'

.code
main proc
        mov  ax, @data
        mov  ds, ax
        mov  ax, VSEG
        mov  es, ax             ; ES stays on video memory
        cld
        mov  ah, 0
        int  1Ah
        mov  seed, dx
        mov  lastT, 0

        ; ---------------- title screen ----------------
        call ClearScr
        mov  bmEnd, 8
        call DrawShip
        call DrawHowTo
        mov  al, 205
        mov  bl, 05h
        mov  cx, 27
        mov  dh, 11
        mov  dl, 26
        call Fill
tl1:
        call IdleTick
        or   al, al
        jz   tl2
        call TitleFx
tl2:
        mov  ah, 1
        int  16h
        jz   tl1
        mov  ah, 0
        int  16h
        cmp  al, 27
        jne  play
        jmp  quit

        ; ---------------- a new game ----------------
play:
        mov  score, 0
        mov  streak, 0
        mov  lastIdx, 255
        mov  bmEnd, BOTROW
        call DrawUI
        mov  ah, 0
        int  1Ah
        mov  gTick, dx
        mov  lastT, dx
        call NewWord

loop1:
        call DoFrame            ; 0 ok, 1 time up, 2 snatched
        cmp  al, 1
        je   goOver
        cmp  al, 2
        je   goSnatch
        call DoKeys             ; 0 nothing, 1 quit, 2 word complete
        cmp  al, 1
        je   goQuit
        cmp  al, 2
        jne  loop1
        call CheckWord
        or   al, al
        jz   goWrong
        call OnCorrect
        call NewWord
        jmp  loop1
goWrong:
        call OnWrong
        jmp  loop1
goSnatch:
        call OnSnatch
        call NewWord
        jmp  loop1
goQuit:
        jmp  quit
goOver:

        ; ---------------- game over ----------------
        mov  newB, 0
        mov  ax, score
        cmp  ax, best
        jbe  go1
        mov  best, ax
        mov  newB, 1
go1:
        call ClearScr
        mov  bmEnd, 7
        mov  bmHi, 0Ch
        mov  bmLo, 04h
        call DrawShip
        Txt  sOver,0Ch,9,31
        mov  bl, 0Dh
        mov  dh, 11
        mov  dl, 22
        mov  cl, 34
        mov  ch, 5
        call DrawBox
        Txt  sFinal,0Fh,13,26
        mov  ax, score
        mov  bl, 0Eh
        mov  cx, 6
        mov  dh, 13
        mov  dl, 41
        call PutNum
        Txt  sBest,0Fh,14,26
        mov  ax, best
        mov  bl, 0Eh
        mov  cx, 6
        mov  dh, 14
        mov  dl, 41
        call PutNum
        Txt  sRank,0Fh,15,26
        lea  si, sRk1
        cmp  score, 100
        jb   go5
        lea  si, sRk2
        cmp  score, 300
        jb   go5
        lea  si, sRk3
        cmp  score, 600
        jb   go5
        lea  si, sRk4
go5:
        mov  bl, 0Dh
        mov  dh, 15
        mov  dl, 41
        call PStr
        cmp  newB, 0
        je   go6
        Txt  sNew,0Ah,16,32
go6:
        Txt  sAgain,0Bh,20,23
        mov  ax, 0C00h          ; flush keyboard
        int  21h
go2:
        call IdleTick
        mov  ah, 1
        int  16h
        jz   go2
        mov  ah, 0
        int  16h
        and  al, 0DFh
        cmp  al, 'R'
        jne  go3
        jmp  play
go3:
        cmp  al, 27
        jne  go2

quit:
        mov  ax, 0003h
        int  10h
        mov  ax, 4C00h
        int  21h
main endp

; ============================================================
;  Low level: direct video memory (ES = B800h)
; ============================================================

CellAddr proc                   ; DH row, DL col  ->  DI = offset
        push ax
        push bx
        mov  al, dh
        mov  bl, 80
        mul  bl
        mov  bl, dl
        xor  bh, bh
        add  ax, bx
        shl  ax, 1
        mov  di, ax
        pop  bx
        pop  ax
        ret
CellAddr endp

PutCh proc                      ; AL char, BL attr at DH,DL
        push ax
        push di
        call CellAddr
        mov  ah, bl
        stosw
        pop  di
        pop  ax
        ret
PutCh endp

Fill proc                       ; AL char, BL attr, CX count, DH row, DL col
        push ax
        push cx
        push di
        call CellAddr
        mov  ah, bl
        rep  stosw
        pop  di
        pop  cx
        pop  ax
        ret
Fill endp

PStr proc                       ; SI -> '$' string, BL attr, DH row, DL col
        push ax                 ; (DL ends after the text)
ps1:
        lodsb
        cmp  al, '$'
        je   ps2
        call PutCh
        inc  dl
        jmp  ps1
ps2:
        pop  ax
        ret
PStr endp

PutNum proc                     ; AX number, BL attr, CX field width, DH,DL
        push ax
        push bx
        push cx
        push dx
        push si
        push ax
        mov  al, ' '
        call Fill               ; blank the field first
        pop  ax
        mov  nTmp, dx
        mov  si, 10
        xor  cx, cx
pn1:
        xor  dx, dx
        div  si
        push dx
        inc  cx
        or   ax, ax
        jnz  pn1
        mov  dx, nTmp
pn2:
        pop  ax
        add  al, '0'
        call PutCh
        inc  dl
        loop pn2
        pop  si
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret
PutNum endp

ClearScr proc
        push ax
        push cx
        mov  ax, 0003h
        int  10h
        mov  ah, 1              ; hide the cursor
        mov  cx, 2000h
        int  10h
        pop  cx
        pop  ax
        ret
ClearScr endp

Rand proc                       ; AL = random 0..CL-1
        push bx
        push dx
        mov  ax, seed
        mov  dx, 25173
        mul  dx
        add  ax, 13849
        mov  seed, ax
        mov  al, ah
        xor  ah, ah
        div  cl
        mov  al, ah
        xor  ah, ah
        pop  dx
        pop  bx
        ret
Rand endp

Delay proc                      ; wait BX clock ticks
        push ax
        push cx
        push dx
        mov  ah, 0
        int  1Ah
        mov  dTmp, dx
dly1:
        mov  ah, 0
        int  1Ah
        sub  dx, dTmp
        cmp  dx, bx
        jb   dly1
        pop  dx
        pop  cx
        pop  ax
        ret
Delay endp

Beep proc                       ; AX = PIT divisor, BX = duration in ticks
        push ax
        push bx
        push ax
        mov  al, 0B6h
        out  43h, al
        pop  ax
        out  42h, al
        mov  al, ah
        out  42h, al
        in   al, 61h
        or   al, 3
        out  61h, al
        call Delay
        in   al, 61h
        and  al, 0FCh
        out  61h, al
        pop  bx
        pop  ax
        ret
Beep endp

TimeLeft proc                   ; AX = ticks left (0 = over)
        push cx
        push dx
        mov  ah, 0
        int  1Ah
        sub  dx, gTick
        jnc  tm1
        xor  dx, dx
tm1:
        mov  ax, GAMETK
        sub  ax, dx
        jnc  tm2
        xor  ax, ax
tm2:
        pop  dx
        pop  cx
        ret
TimeLeft endp

; ============================================================
;  Game logic
; ============================================================

NewWord proc
        push ax
        push bx
        push cx
nw0:
        mov  cl, NWORDS
        call Rand
        cmp  al, lastIdx
        je   nw0
        mov  lastIdx, al
        xor  ah, ah
        mov  bx, ax
        shl  bx, 1
        shl  bx, 1
        mov  ax, tbl[bx]
        mov  ansPtr, ax
        mov  ax, tbl[bx+2]
        mov  defPtr, ax
        call Shuffle
        mov  tlen, 0
        mov  hpos, 0
        mov  hints, 0
        mov  lRow, BOTROW
        mov  bmHi, 0Dh          ; magenta beam
        mov  bmLo, 05h
        mov  sbAttr, 08h
        mov  ah, 0
        int  1Ah
        mov  aTick, dx
        mov  ax, 0C00h          ; drop stray keystrokes
        int  21h
        call ClearMsg
        call DrawClue
        call DrawSlots
        call Redraw
        pop  cx
        pop  bx
        pop  ax
        ret
NewWord endp

Shuffle proc                    ; scramble the answer into scram (never equal)
        push ax
        push bx
        push cx
        push si
        push di
shf0:
        mov  si, ansPtr
        lea  di, scram
        mov  cx, WLEN
shf1:
        mov  al, [si]
        mov  [di], al
        inc  si
        inc  di
        loop shf1
        mov  bx, WLEN-1         ; Fisher-Yates
shf2:
        mov  cl, bl
        inc  cl
        call Rand               ; AL = j in 0..i
        mov  si, ax
        mov  al, scram[bx]
        mov  ah, scram[si]
        mov  scram[bx], ah
        mov  scram[si], al
        dec  bx
        jnz  shf2
        push es
        push ds
        pop  es                 ; compare needs ES = DS
        lea  si, scram
        mov  di, ansPtr
        mov  cx, WLEN
        repe cmpsb
        pop  es
        je   shf0
        pop  di
        pop  si
        pop  cx
        pop  bx
        pop  ax
        ret
Shuffle endp

CheckWord proc                  ; AL = 1 when typed = answer, else 0
        push cx
        push si
        push di
        push es
        push ds
        pop  es
        lea  si, typed
        mov  di, ansPtr
        mov  cx, WLEN
        repe cmpsb
        pop  es
        mov  al, 1
        je   cw1
        xor  al, al
cw1:
        pop  di
        pop  si
        pop  cx
        ret
CheckWord endp

Hint proc                       ; reveal the next letter
        push ax
        push bx
        push si
        cmp  tlen, WLEN
        jae  hx
        inc  tlen
        inc  hints
        mov  ax, tlen
        mov  hpos, ax
        mov  si, ansPtr
        xor  bx, bx
hp1:
        mov  al, [si+bx]
        mov  typed[bx], al
        inc  bx
        cmp  bx, tlen
        jb   hp1
        call DrawSlots
hx:
        pop  si
        pop  bx
        pop  ax
        ret
Hint endp

DoFrame proc                    ; AL: 0 ok, 1 time up, 2 snatched
        mov  ah, 0
        int  1Ah
        cmp  dx, lastT
        jne  df1
        xor  al, al
        ret
df1:
        mov  lastT, dx
        inc  fcnt
        call TimeLeft
        or   ax, ax
        jnz  df2
        mov  al, 1
        ret
df2:
        mov  ah, 0              ; time for the tiles to rise a row?
        int  1Ah
        sub  dx, aTick
        cmp  dx, RISETK
        jb   df4
        cmp  lRow, TOPROW
        ja   df3
        mov  al, 2
        ret
df3:
        dec  lRow
        mov  ah, 0
        int  1Ah
        mov  aTick, dx
df4:
        call ShowStats
        call Animate
        xor  al, al
        ret
DoFrame endp

DoKeys proc                     ; AL: 0 nothing, 1 quit, 2 word complete
        mov  ah, 1
        int  16h
        jnz  ky0
        xor  al, al
        ret
ky0:
        mov  ah, 0
        int  16h
        cmp  al, 27
        jne  ky1
        mov  al, 1
        ret
ky1:
        cmp  al, ' '
        jne  ky2
        call Shuffle
        call Redraw
        xor  al, al
        ret
ky2:
        cmp  al, 9
        jne  ky3
        call Hint
        jmp  kyc
ky3:
        cmp  al, 8
        jne  ky4
        mov  ax, tlen
        cmp  ax, hpos
        jbe  kyn
        dec  tlen
        call DrawSlots
kyn:
        xor  al, al
        ret
ky4:
        and  al, 0DFh
        cmp  al, 'A'
        jb   kyn
        cmp  al, 'Z'
        ja   kyn
        cmp  tlen, WLEN
        jae  kyn
        mov  bx, tlen
        mov  typed[bx], al
        inc  tlen
        call DrawSlots
kyc:
        cmp  tlen, WLEN
        jb   kyn
        mov  al, 2
        ret
DoKeys endp

OnCorrect proc
        push ax
        push bx
        push cx
        push dx
        push si
        mov  al, lRow           ; speed score: row 15 = 100 ... row 6 = 10
        sub  al, TOPROW-1
        mov  bl, 10
        mul  bl
        mov  cl, hints          ; every hint halves the points
        shr  ax, cl
        or   ax, ax
        jnz  oc0
        inc  ax
oc0:
        mov  pts, ax
        mov  al, streak         ; combo bonus: +10 per streak step
        xor  ah, ah
        mov  bl, 10
        mul  bl
        add  pts, ax
        cmp  streak, 99
        jae  oc1
        inc  streak
oc1:
        mov  ax, pts
        add  score, ax
        mov  bmHi, 0Ah
        mov  bmLo, 02h
        mov  sbAttr, 0Ah
        call DrawSlots
        call WinAnim
        call ClearMsg
        Txt  sOk,0Ah,18,33
        mov  ax, pts
        mov  bl, 0Eh
        mov  cx, 5
        mov  dh, 18
        mov  dl, 44
        call PutNum
        mov  ax, 1356
        mov  bx, 2
        call Beep
        mov  ax, 904
        mov  bx, 3
        call Beep
        mov  bx, 20
        call Delay
        pop  si
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret
OnCorrect endp

OnWrong proc
        push ax
        push bx
        push cx
        push dx
        push si
        mov  streak, 0
        mov  sbAttr, 0Ch
        call DrawSlots
        call ClearMsg
        Txt  sNo,0Ch,18,29
        mov  ax, 6000
        mov  bx, 4
        call Beep
        mov  bx, 8
        call Delay
        mov  sbAttr, 08h
        mov  ax, hpos           ; hinted letters stay
        mov  tlen, ax
        call DrawSlots
        call ClearMsg
        mov  ax, 0C00h
        int  21h
        pop  si
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret
OnWrong endp

OnSnatch proc                   ; tiles reach the saucer: scramble & snatch
        push ax
        push bx
        push cx
        push dx
        push si
        mov  streak, 0
        mov  bmHi, 0Ch
        mov  bmLo, 04h
        mov  cx, 10
os1:
        push cx
        call Shuffle
        inc  fcnt
        call DrawBeam
        lea  si, scram
        xor  bl, bl
        call DrawLetters
        call DrawLights
        mov  ax, 3500
        mov  bx, 3
        call Beep
        pop  cx
        loop os1
        call ClearMsg
        Txt  sSnatch,0Ch,18,18
        mov  si, ansPtr         ; the correct word, shown under the saucer
        mov  bl, 30h
        call DrawLetters
        mov  bx, 36
        call Delay
        pop  si
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret
OnSnatch endp

WinAnim proc                    ; the correct word flies up, green
        push bx
        push si
wa1:
        cmp  lRow, TOPROW
        jbe  wa2
        dec  lRow
        inc  fcnt
        call DrawBeam
        mov  si, ansPtr
        mov  bl, 2Fh
        call DrawLetters
        call DrawLights
        mov  bx, 2
        call Delay
        jmp  wa1
wa2:
        pop  si
        pop  bx
        ret
WinAnim endp

; ============================================================
;  Drawing
; ============================================================

DrawUI proc
        push ax
        push bx
        push cx
        push dx
        push si
        call ClearScr
        mov  al, ' '            ; HUD bar
        mov  bl, 1Fh
        mov  cx, 80
        mov  dh, 0
        mov  dl, 0
        call Fill
        Txt  sScoreL,1Bh,0,1
        Txt  sComboL,1Dh,0,15
        Txt  sBar,1Eh,0,29
        Txt  sTimeL,1Bh,0,52
        mov  al, '['
        mov  bl, 1Bh
        mov  dh, 0
        mov  dl, 57
        call PutCh
        mov  al, ']'
        mov  dl, 76
        call PutCh
        call DrawShip
        call DrawGround
        Txt  sRisk,0Ch,5,3
        Txt  sRisk,0Ch,5,73
        mov  al, 205            ; divider: play area / controls
        mov  bl, 05h
        mov  cx, 60
        mov  dh, 23
        mov  dl, 10
        call Fill
        call DrawKeys
        pop  si
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret
DrawUI endp

DrawBox proc                    ; BL attr, DH top row, DL left col,
        push ax                 ; CL inner width, CH inner height
        push bx
        push cx
        push dx
        push si
        mov  si, cx
        xor  ch, ch
        mov  al, 201
        call PutCh
        inc  dl
        mov  al, 205
        call Fill
        add  dl, cl
        mov  al, 187
        call PutCh
        mov  cx, si
        mov  bh, ch
dbx1:
        inc  dh
        mov  al, 186
        sub  dl, cl
        dec  dl
        call PutCh
        add  dl, cl
        inc  dl
        call PutCh
        dec  bh
        jnz  dbx1
        inc  dh
        sub  dl, cl
        dec  dl
        mov  al, 200
        call PutCh
        inc  dl
        mov  al, 205
        xor  ch, ch
        call Fill
        add  dl, cl
        mov  al, 188
        call PutCh
        pop  si
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret
DrawBox endp

DrawHowTo proc                  ; tidy instruction box on the title screen
        push ax
        push bx
        push cx
        push dx
        push si
        mov  bl, 0Dh            ; magenta frame
        mov  dh, 12
        mov  dl, 15
        mov  cl, 48
        mov  ch, 7
        call DrawBox
        Txt  sHow,5Fh,13,34     ; heading badge
        mov  al, 196            ; thin rule under the heading
        mov  bl, 05h
        mov  cx, 46
        mov  dh, 14
        mov  dl, 17
        call Fill
        Txt  sB1,1Fh,15,18      ; key badges in one column ...
        Txt  sB2,30h,16,18
        Txt  sB3,6Fh,17,18
        Txt  sB4,2Fh,18,18
        Txt  sB5,4Fh,19,18
        Txt  sD1,0Fh,15,28      ; ... descriptions in another
        Txt  sD2,0Fh,16,28
        Txt  sD3,0Fh,17,28
        Txt  sD4,0Fh,18,28
        Txt  sD5,0Fh,19,28
        Txt  sTipT,0Bh,22,10    ; scoring tip under the box
        pop  si
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret
DrawHowTo endp

DrawShip proc                   ; the saucer (static parts)
        push ax
        push bx
        push cx
        push dx
        mov  al, 220            ; dome top
        mov  bl, 0Bh
        mov  cx, 6
        mov  dh, 2
        mov  dl, 37
        call Fill
        mov  al, ' '            ; dome glass
        mov  bl, 30h
        mov  cx, 10
        mov  dh, 3
        mov  dl, 35
        call Fill
        mov  al, 2              ; the pilot's eyes
        mov  bl, 34h
        mov  dh, 3
        mov  dl, 38
        call PutCh
        mov  dl, 41
        call PutCh
        mov  al, 219            ; hull
        mov  bl, 07h
        mov  cx, 20
        mov  dh, 4
        mov  dl, 30
        call Fill
        mov  al, 223            ; underside
        mov  bl, 08h
        mov  cx, 18
        mov  dh, 5
        mov  dl, 31
        call Fill
        call DrawLights
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret
DrawShip endp

DrawLights proc                 ; chasing hull lights + pulsing beam lens
        push ax
        push bx
        push cx
        push dx
        mov  al, fcnt
        shr  al, 1
        xor  ah, ah
        mov  cl, 5
        div  cl                 ; AH = 0..4 = the lit lamp
        mov  cl, ah
        mov  dh, 4
        mov  dl, 33
        xor  ch, ch
dli1:
        mov  bl, 04h
        cmp  ch, cl
        jne  dli2
        mov  bl, 0Eh
dli2:
        mov  al, 254
        call PutCh
        add  dl, 3
        inc  ch
        cmp  ch, 5
        jb   dli1
        mov  bl, bmHi           ; lens under the saucer
        test fcnt, 2
        jz   dli3
        mov  bl, bmLo
dli3:
        mov  al, 219
        mov  cx, 4
        mov  dh, 5
        mov  dl, 38
        call Fill
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret
DrawLights endp

DrawStars proc                  ; twinkling starfield
        push ax
        push bx
        push cx
        push dx
        push si
        lea  si, stars
        xor  cx, cx
dst1:
        mov  dh, [si]
        cmp  dh, 0FFh
        je   dst2
        mov  dl, [si+1]
        mov  al, [si+2]
        mov  bl, fcnt
        shr  bl, 1
        shr  bl, 1
        add  bl, cl
        and  bl, 3
        xor  bh, bh
        mov  bl, twk[bx]
        call PutCh
        add  si, 3
        inc  cx
        jmp  dst1
dst2:
        pop  si
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret
DrawStars endp

DrawGround proc                 ; city skyline + grass line
        push ax
        push bx
        push cx
        push dx
        push si
        mov  dh, 16
        mov  dl, 0
        mov  cx, 10
dg1:
        push cx
        lea  si, sSky
        mov  bl, 08h
        call PStr
        pop  cx
        loop dg1
        mov  al, 223
        mov  bl, 02h
        mov  cx, 80
        mov  dh, 17
        mov  dl, 0
        call Fill
        pop  si
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret
DrawGround endp

DrawBeam proc                   ; widening tractor beam, rows 6..bmEnd
        push ax
        push bx
        push cx
        push dx
        mov  dh, TOPROW
dbm1:
        mov  al, dh
        sub  al, TOPROW         ; k = rows below the saucer
        mov  dl, 30
        sub  dl, al
        shl  al, 1
        add  al, 20
        mov  cl, al
        xor  ch, ch             ; CX = width
        mov  al, dh             ; shimmer scrolls upward
        add  al, fcnt
        and  al, 3
        mov  bl, bmHi
        cmp  al, 2
        mov  al, 177
        jb   dbm2
        mov  al, 176
        mov  bl, bmLo
dbm2:
        call Fill
        inc  dh
        mov  al, bmEnd
        inc  al
        cmp  dh, al
        jb   dbm1
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret
DrawBeam endp

DrawLetters proc                ; SI -> 6 letters, BL attr (0 = tile table)
        push ax                 ; drawn as 3-cell tiles on row lRow
        push bx
        push cx
        push dx
        push si
        mov  ah, bl
        mov  dh, lRow
        mov  dl, 31
        xor  cx, cx
dlt1:
        mov  bx, cx
        mov  bl, tileA[bx]
        or   ah, ah
        jz   dlt2
        mov  bl, ah
dlt2:
        mov  al, ' '
        call PutCh
        inc  dl
        mov  al, [si]
        call PutCh
        inc  dl
        mov  al, ' '
        call PutCh
        inc  dl
        inc  si
        inc  cx
        cmp  cx, WLEN
        jb   dlt1
        pop  si
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret
DrawLetters endp

DrawGauge proc                  ; RISK gauges on both sides of the beam
        push ax
        push bx
        push cx
        push dx
        mov  bh, 0Ah            ; green
        cmp  lRow, 11
        ja   gg1
        mov  bh, 0Eh            ; yellow
        cmp  lRow, 8
        ja   gg1
        mov  bh, 0Ch            ; red
gg1:
        mov  dh, TOPROW
        mov  cx, 2
gg2:
        mov  al, 250
        mov  bl, 08h
        cmp  dh, lRow
        jb   gg3
        mov  al, 219
        mov  bl, bh
gg3:
        mov  dl, 4
        call Fill
        mov  dl, 74
        call Fill
        inc  dh
        cmp  dh, BOTROW+1
        jb   gg2
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret
DrawGauge endp

Redraw proc                     ; beam + tiles + gauges
        push bx
        push si
        call DrawBeam
        lea  si, scram
        xor  bl, bl
        call DrawLetters
        call DrawGauge
        pop  si
        pop  bx
        ret
Redraw endp

Animate proc                    ; one animation frame of the playfield
        call DrawStars
        call DrawLights
        call Redraw
        ret
Animate endp

DrawSlot proc                   ; one letter box at col DL, index SI
        push ax
        push bx
        push dx
        mov  bl, sbAttr
        mov  dh, 19
        mov  al, 218
        call PutCh
        inc  dl
        mov  al, 196
        call PutCh
        inc  dl
        mov  al, 191
        call PutCh
        sub  dl, 2
        mov  dh, 20
        mov  al, 179
        call PutCh
        inc  dl
        mov  al, '_'
        mov  bl, 0Bh
        cmp  si, tlen
        jae  dsl1
        mov  al, typed[si]
        mov  bl, 0Fh
        cmp  si, hpos
        jae  dsl1
        mov  bl, 0Eh            ; hinted letters are yellow
dsl1:
        call PutCh
        inc  dl
        mov  bl, sbAttr
        mov  al, 179
        call PutCh
        sub  dl, 2
        mov  dh, 21
        mov  al, 192
        call PutCh
        inc  dl
        mov  al, 196
        call PutCh
        inc  dl
        mov  al, 217
        call PutCh
        pop  dx
        pop  bx
        pop  ax
        ret
DrawSlot endp

DrawSlots proc                  ; the six boxed answer slots
        push dx
        push si
        mov  dl, 28
        xor  si, si
dss1:
        call DrawSlot
        add  dl, 4
        inc  si
        cmp  si, WLEN
        jb   dss1
        pop  si
        pop  dx
        ret
DrawSlots endp

DrawKeys proc                   ; coloured key badges, row 24
        push ax
        push bx
        push dx
        push si
        Txt  sK1,30h,24,12
        lea  si, sK1l
        mov  bl, 0Fh
        call PStr
        lea  si, sK2
        mov  bl, 6Fh
        call PStr
        lea  si, sK2l
        mov  bl, 0Fh
        call PStr
        lea  si, sK3
        mov  bl, 2Fh
        call PStr
        lea  si, sK3l
        mov  bl, 0Fh
        call PStr
        lea  si, sK4
        mov  bl, 4Fh
        call PStr
        lea  si, sK4l
        mov  bl, 0Fh
        call PStr
        pop  si
        pop  dx
        pop  bx
        pop  ax
        ret
DrawKeys endp

DrawClue proc                   ; centred clue line, row 22
        push ax
        push bx
        push cx
        push dx
        push si
        mov  al, ' '
        mov  bl, 07h
        mov  cx, 80
        mov  dh, 22
        mov  dl, 0
        call Fill
        mov  si, defPtr         ; length of the clue text
        xor  cx, cx
dcl1:
        lodsb
        cmp  al, '$'
        je   dcl2
        inc  cx
        jmp  dcl1
dcl2:
        mov  ax, 80             ; start col = (80 - (len + 7)) / 2
        sub  ax, cx
        sub  ax, 7
        shr  ax, 1
        mov  dl, al
        mov  dh, 22
        lea  si, sClue
        mov  bl, 5Fh            ; magenta badge
        call PStr
        inc  dl
        mov  si, defPtr
        mov  bl, 0Fh
        call PStr
        pop  si
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret
DrawClue endp

ClearMsg proc
        push ax
        push bx
        push cx
        push dx
        mov  al, ' '
        mov  bl, 07h
        mov  cx, 60
        mov  dh, 18
        mov  dl, 10
        call Fill
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret
ClearMsg endp

ShowStats proc                  ; HUD: score, combo, time number + bar
        push ax
        push bx
        push cx
        push dx
        push si
        mov  ax, score
        mov  bl, 1Fh
        mov  cx, 5
        mov  dh, 0
        mov  dl, 7
        call PutNum
        mov  al, streak
        xor  ah, ah
        mov  bl, 1Eh
        mov  cx, 2
        mov  dl, 22
        call PutNum
        call TimeLeft
        push ax
        add  ax, 17
        mov  bl, 18
        div  bl
        xor  ah, ah
        mov  bl, 1Fh
        mov  cx, 2
        mov  dl, 77
        call PutNum
        pop  ax
        mov  cx, BARW
        mul  cx
        mov  bx, GAMETK
        div  bx
        mov  si, ax             ; filled cells
        mov  bl, 1Ah            ; green
        cmp  si, 9
        ja   ss1
        mov  bl, 1Eh            ; yellow
        cmp  si, 4
        ja   ss1
        mov  bl, 1Ch            ; red
ss1:
        mov  al, 219
        mov  cx, si
        mov  dh, 0
        mov  dl, BARCOL
        call Fill
        mov  ax, si
        add  al, BARCOL
        mov  dl, al
        mov  al, 176
        mov  bl, 19h
        mov  cx, BARW
        sub  cx, si
        call Fill
        pop  si
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret
ShowStats endp

IdleTick proc                   ; title / game-over animation; AL=1 on new tick
        mov  ah, 0
        int  1Ah
        cmp  dx, lastT
        jne  it1
        xor  al, al
        ret
it1:
        mov  lastT, dx
        inc  fcnt
        call DrawStars
        call DrawLights
        call DrawBeam
        mov  al, 1
        ret
IdleTick endp

TitleFx proc                    ; rainbow title + pulsing prompt
        push ax
        push bx
        push dx
        push si
        lea  si, sTitle
        mov  dh, 10
        mov  dl, 26
tf1:
        lodsb
        cmp  al, '$'
        je   tf3
        cmp  al, ' '
        je   tf2
        mov  bl, fcnt
        shr  bl, 1
        add  bl, dl
        and  bl, 7
        xor  bh, bh
        mov  bl, rainb[bx]
        call PutCh
tf2:
        inc  dl
        jmp  tf1
tf3:
        mov  bl, 0Ah
        test fcnt, 8
        jz   tf4
        mov  bl, 02h
tf4:
        lea  si, sStart
        mov  dh, 24
        mov  dl, 29
        call PStr
        pop  si
        pop  dx
        pop  bx
        pop  ax
        ret
TitleFx endp

end main