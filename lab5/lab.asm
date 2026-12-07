; Лаба 5: сумма и произведение длинных чисел со знаком.
; Основание - переменная base (10 или 16).
;
; Оглавление
;   1. Данные
;   2. Макросы
;      2.1 Проверка параметров
;      2.2 Ввод строки
;      2.3 Перевод строки
;      2.4 Разбор числа
;      2.5 Печать числа
;   3. Ввод-вывод
;      3.1 Строка в цифры
;      3.2 Цифры в строку
;      3.3 Проверка на ноль
;   4. Арифметика
;      4.1 Беззнаковое сложение
;      4.2 Сравнение модулей
;      4.3 Беззнаковое вычитание
;      4.4 Знаковое сложение
;      4.5 Знаковое умножение
;   5. Главная программа

.model small
.stack 100h

; ===============
; == 1. Данные ==
; ===============

.data
  MAXLEN equ 20
  base   db  10
  buf1   db  MAXLEN+2,  ?, MAXLEN+2 dup(?)
  buf2   db  MAXLEN+2,  ?, MAXLEN+2 dup(?)
  num1   db  MAXLEN     dup(0)       ; цифры, младшая первой
  num2   db  MAXLEN     dup(0)
  sign1  db  0                       ; 0 плюс, 1 минус
  sign2  db  0
  res    db  MAXLEN+1   dup(0)       ; сумма
  rsign  db  0
  prod   db  2*MAXLEN   dup(0)       ; произведение
  psign  db  0
  htable db  '0123456789ABCDEF'
  crlf   db  0Dh, 0Ah, '$'
  badnum db  0Dh, 0Ah, '/!\ bad number$'

; ================
; == 2. Макросы ==
; ================

; =============================
; == 2.1 Проверка параметров ==
; =============================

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

; =====================
; == 2.2 Ввод строки ==
; =====================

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
  NEWLINE
endm

; ========================
; == 2.3 Перевод строки ==
; ========================

NEWLINE macro
  push ax
  push dx
  mov dx, offset crlf
  mov ah, 9
  int 21h
  pop dx
  pop ax
endm

; ======================
; == 2.4 Разбор числа ==
; ======================

; DECODE знак, цифры, буфер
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

; ======================
; == 2.5 Печать числа ==
; ======================

; PRINT цифры, знак, длина
PRINT macro N, S, L
  NEED N
  NEED S
  ifb <L>
    %out /!\ empty length
    .err
    exitm
  endif

  push ax
  push cx
  push si

  mov si, offset N
  mov al, S
  mov cx, L
  call print_num

  pop si
  pop cx
  pop ax
endm

.code
; ===================
; == 3. Ввод-вывод ==
; ===================

; ========================
; == 3.1 Строка в цифры ==
; ========================

; SI = буфер 0Ah, DI = цифры -> AL = знак; плохой ввод -> выход
parse proc
  push cx
  push dx
  push si
  push di

; CX = длина, SI -> первый символ
  xor ch, ch
  mov cl, [si+1]
  add si, 2

; минус: DL = 1, пропустить
  xor dl, dl
  cmp byte ptr [si], '-'
  jne p_len
  mov dl, 1
  inc si
  dec cx

; пусто или не влезет
p_len:
  jcxz p_bad
  cmp cx, MAXLEN
  ja p_bad

; SI -> младшая цифра
  add si, cx
  dec si

; символ -> цифра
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

; цифра < base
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

; ========================
; == 3.2 Цифры в строку ==
; ========================

; SI = цифры, CX = длина, AL = знак
print_num proc
  push ax
  push bx
  push cx
  push dx
  push si

; SI -> старшая цифра
  add si, cx
  dec si

; ведущие нули, одну цифру оставить
pn_skip:
  cmp cx, 1
  je pn_sign
  cmp byte ptr [si], 0
  jne pn_sign
  dec si
  dec cx
  jmp pn_skip

pn_sign:
  or al, al
  jz pn_digits
  mov dl, '-'
  mov ah, 2
  int 21h

; цифра -> символ
pn_digits:
  mov bx, offset htable
pn_loop:
  mov al, [si]
  xlat
  mov dl, al
  mov ah, 2
  int 21h
  dec si
  loop pn_loop

  pop si
  pop dx
  pop cx
  pop bx
  pop ax
  ret
print_num endp

; ==========================
; == 3.3 Проверка на ноль ==
; ==========================

; SI = цифры, CX = длина -> ZF = 1, если все нули
is_zero proc
  push ax
  push cx
  push si

z_loop:
  lodsb
  or al, al
  jnz z_done
  loop z_loop

z_done:
  pop si
  pop cx
  pop ax
  ret
is_zero endp

; ===================
; == 4. Арифметика ==
; ===================

; ==============================
; == 4.1 Беззнаковое сложение ==
; ==============================

; SI = a, DI = b, BX = res: res = |a| + |b|
add_abs proc
  push ax
  push bx
  push cx
  push si
  push di

; AH = перенос
  xor ah, ah
  mov cx, MAXLEN

a_loop:
  mov al, [si]
  add al, [di]
  add al, ah
  xor ah, ah
  cmp al, base
  jb a_store
  sub al, base
  mov ah, 1
a_store:
  mov [bx], al
  inc si
  inc di
  inc bx
  loop a_loop

; перенос - новый старший разряд
  mov [bx], ah

  pop di
  pop si
  pop cx
  pop bx
  pop ax
  ret
add_abs endp

; ===========================
; == 4.2 Сравнение модулей ==
; ===========================

; SI = a, DI = b: флаги как после cmp |a|, |b|
cmp_abs proc
  push ax
  push cx
  push si
  push di

; от старших цифр
  add si, MAXLEN-1
  add di, MAXLEN-1
  mov cx, MAXLEN

c_loop:
  mov al, [si]
  cmp al, [di]
  jne c_done
  dec si
  dec di
  loop c_loop

; равны: ZF = 1 (dec его сбросил)
  cmp al, al

; pop и ret флаги не трогают
c_done:
  pop di
  pop si
  pop cx
  pop ax
  ret
cmp_abs endp

; ===============================
; == 4.3 Беззнаковое вычитание ==
; ===============================

; SI = a, DI = b, BX = res: res = |a| - |b|, |a| >= |b|
sub_abs proc
  push ax
  push bx
  push cx
  push si
  push di

; AH = заём
  xor ah, ah
  mov cx, MAXLEN

; mov не трогает SF от sub
s_loop:
  mov al, [si]
  sub al, [di]
  sub al, ah
  mov ah, 0
  jns s_store
  add al, base
  mov ah, 1
s_store:
  mov [bx], al
  inc si
  inc di
  inc bx
  loop s_loop

  mov byte ptr [bx], 0

  pop di
  pop si
  pop cx
  pop bx
  pop ax
  ret
sub_abs endp

; ===========================
; == 4.4 Знаковое сложение ==
; ===========================

; res, rsign = num1 + num2
sadd proc
  push ax
  push bx
  push cx
  push si
  push di

  mov si, offset num1
  mov di, offset num2
  mov bx, offset res
  mov al, sign1
  cmp al, sign2
  jne sa_diff

; знаки равны: сложить модули
  call add_abs
  jmp sa_sign

; знаки разные: из большего меньший, знак большего
sa_diff:
  call cmp_abs
  jae sa_sub
  xchg si, di
  mov al, sign2
sa_sub:
  call sub_abs

sa_sign:
  mov rsign, al

; ноль без минуса
  mov si, offset res
  mov cx, MAXLEN+1
  call is_zero
  jnz sa_done
  mov rsign, 0

sa_done:
  pop di
  pop si
  pop cx
  pop bx
  pop ax
  ret
sadd endp

; ============================
; == 4.5 Знаковое умножение ==
; ============================

; prod, psign = num1 * num2 (столбиком)
smul proc
  push ax
  push bx
  push cx
  push dx
  push si
  push di

; SI -> a[i], BX -> prod[i]
  mov si, offset num1
  mov bx, offset prod
  mov cx, MAXLEN

m_outer:
  push cx
  push bx
  mov di, offset num2
  xor dl, dl
  mov cx, MAXLEN

; prod[i+j] += a[i] * b[j] + перенос (DL)
m_inner:
  mov al, [si]
  mul byte ptr [di]
  add al, [bx]
  adc ah, 0
  add al, dl
  adc ah, 0
  div base
  mov [bx], ah
  mov dl, al
  inc di
  inc bx
  loop m_inner

; prod[i+MAXLEN] = перенос
  mov [bx], dl
  pop bx
  pop cx
  inc si
  inc bx
  loop m_outer

; знак = sign1 xor sign2, ноль без минуса
  mov al, sign1
  xor al, sign2
  mov psign, al
  mov si, offset prod
  mov cx, 2*MAXLEN
  call is_zero
  jnz sm_done
  mov psign, 0

sm_done:
  pop di
  pop si
  pop dx
  pop cx
  pop bx
  pop ax
  ret
smul endp

; ==========================
; == 5. Главная программа ==
; ==========================

start:
  mov ax, @data
  mov ds, ax

  READ buf1
  READ buf2
  DECODE sign1, num1, buf1
  DECODE sign2, num2, buf2

  call sadd
  call smul

  PRINT res, rsign, MAXLEN+1
  NEWLINE
  PRINT prod, psign, 2*MAXLEN
  NEWLINE

  mov ax, 4C00h
  int 21h

end start
