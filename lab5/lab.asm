.model small
.stack 100h

.data
  MAXLEN equ 20
  base   db  10
  buf1   db  MAXLEN+2,  ?, MAXLEN+2 dup(?)
  buf2   db  MAXLEN+2,  ?, MAXLEN+2 dup(?)
  num1   db  MAXLEN     dup(0)
  num2   db  MAXLEN     dup(0)
  res    db  2*MAXLEN+1 dup(0)
  sign1  db  0
  sign2  db  0
  badnum db  0Dh, 0Ah, '/!\ bad number$'

NEED macro P
  ifb <P>
    %out /!\ empty parameter
    .err
    exitm
  endif
  ifndef P
    %out /!\ P is not defined
    .err
  endif
endm

READ macro B
  NEED B

  push ax
  push dx
  push bx

  mov dx, offset B
  mov ah, 0Ah
  int 21h

  mov bl, B[1]
  xor bh, bh
  mov byte ptr B[bx+2], '$'

  pop bx
  pop dx
  pop ax
endm

DECODE macro S, N, B
  NEED S
  NEED N
  NEED B

  push ax
  push si
  push di

  mov si, offset B
  mov di, offset N
  call parse
  mov S, al

  pop di
  pop si
  pop ax
endm

.code
parse proc
  push cx
  push dx
  push si
  push di

  xor ch, ch
  mov cl, [si+1]
  add si, 2
  xor dl, dl
  cmp byte ptr [si], '-'
  jne p_len
  mov dl, 1
  inc si
  dec cx
p_len:
  jcxz p_bad
  cmp cx, MAXLEN
  ja p_bad
  add si, cx
  dec si
p_loop:
  mov al, [si]
  dec si
  cmp al, '0'
  jb p_bad
  cmp al, '9'
  jbe p_dec
  and al, 0DFh
  cmp al, 'A'
  jb p_bad
  sub al, 'A' - 10
  jmp p_check
p_dec:
  sub al, '0'
p_check:
  cmp al, base
  jae p_bad
  mov [di], al
  inc di
  loop p_loop
  mov al, dl

  pop di
  pop si
  pop dx
  pop cx
  ret
p_bad:
  mov dx, offset badnum
  mov ah, 9
  int 21h
  mov ax, 4C01h
  int 21h
parse endp

start:
  mov ax, @data
  mov ds, ax

  READ buf1
  READ buf2
  DECODE sign1, num1, buf1
  DECODE sign2, num2, buf2

  mov ax, 4C00h
  int 21h

end start
