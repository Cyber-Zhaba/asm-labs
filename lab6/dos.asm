; Лаба 6. Защищённый режим
;
;   1. Данные
;      1.1 Устройство дескриптора
;      1.2 GDT
;      1.3 GDTR
;      1.4 Карточка дескриптора
;      1.5 Экран и строки
;   2. Разбор дескриптора
;      2.1 База
;      2.2 Размер
;      2.3 Права и флаги
;      2.4 Проверка на корректность
;      2.5 Разбор целиком
;   3. Вывод на экран
;      3.1 Позиция
;      3.2 Символ
;      3.3 Строка
;      3.4 Числа в hex
;      3.5 Тип и права
;      3.6 Строка таблицы
;      3.7 Вся таблица
;   4. Переход в защищённый режим    (впереди)
;   5. Страничная адресация          (впереди)
;   6. Главная программа

.model small
.stack 100h
.386

; ===============
; == 1. Данные ==
; ===============

.data

; ================================
; == 1.1 Устройство дескриптора ==
; ================================

; Дескриптор
;
; | Байт | Биты 7 ... 0                   | CODE_descr        |
; |------|--------------------------------|-------------------|
; | 0    | лимит 7..0                     | FF                |
; | 1    | лимит 15..8                    | FF                |
; | 2    | база 7..0                      | 00                |
; | 3    | база 15..8                     | 00                |
; | 4    | база 23..16                    | 00                |
; | 5    | P  DPL DPL  S  тип тип тип тип | 9A = 1 00 1 1010  |
; | 6    | G  D/B  L  AVL  лимит 19..16   | CF = 1 1 0 0 1111 |
; | 7    | база 31..24                    | 00                |
;
;
; | Поле | Описание                                      |
; |------|-----------------------------------------------|
; | P    | 1 - сегмент в памяти                          |
; | DPL  | уровень привилегий: 0 ядро ... 3 пользователь |
; | S    | 1 - код/данные, 0 - системный                 |
; | тип  | см. таблицу ниже                              |
; | G    | 0 - лимит в байтах, 1 - в 4 КБ                |
; | D/B  | 1 - 32 бита, 0 - 16 бит                       |
; | L    | 64-битный код; у нас обязан быть 0            |
; | AVL  | свободный бит для ОС                          |
;
; Тип при S = 1:
;
; | Бит типа | Данные (бит 3 = 0) | Код (бит 3 = 1)    |
; |----------|--------------------|--------------------|
; | 2        | E - растёт вниз    | C - подчинённый    |
; | 1        | W - запись можно   | R - чтение можно   |
; | 0        | A - было обращение | A - было обращение |
;
; При S = 0 тип - номер системной структуры

; =============
; == 1.2 GDT ==
; =============

; Селектор = номер записи * 8.
;
; | # | Селектор | Что                                |
; |---|----------|------------------------------------|
; | 0 | 00h      | нулевой, обязателен                |
; | 1 | 08h      | код, база 0, 4 ГБ                  |
; | 2 | 10h      | данные, база 0, 4 ГБ               |
; | 3 | 18h      | данные, база 2000h (номер 2), 4 КБ |
; | 4 | 20h      | некорректный: L = 1, лимит 2       |
; | 5 | 28h      | системный: 32-битный TSS           |

GDT label byte
  NULL_descr db 8 dup(0)
  CODE_descr db 0FFh, 0FFh, 00h,  00h,  00h, 9Ah, 0CFh, 00h
  DATA_descr db 0FFh, 0FFh, 00h,  00h,  00h, 92h, 0CFh, 00h
  DESCR3     db 0FFh, 0Fh,  00h,  20h,  00h, 92h, 40h,  00h
  DESCR4     db 02h,  00h,  0FFh, 0FFh, 00h, 92h, 0F0h, 00h
  DESCR5     db 67h,  00h,  00h,  00h,  00h, 89h, 00h,  00h
GDT_size equ $-GDT

; ==============
; == 1.3 GDTR ==
; ==============

GDTR dw GDT_size-1
     dd ?

; ==============================
; == 1.4 Карточка дескриптора ==
; ==============================

; | Поле      | Размер | Что лежит                          |
; |-----------|--------|------------------------------------|
; | d_base    | dd     | база                               |
; | d_size    | dd     | размер, младшие 32 бита            |
; | d_size_hi | db     | 33-й бит размера (1 только у 4 ГБ) |
; | d_p       | db     | P                                  |
; | d_dpl     | db     | DPL, 0..3                          |
; | d_s       | db     | S                                  |
; | d_type    | db     | тип, 4 бита                        |
; | d_g       | db     | G                                  |
; | d_db      | db     | D/B                                |
; | d_l       | db     | L                                  |
; | d_avl     | db     | AVL                                |
; | d_null    | db     | 1 - нулевой дескриптор             |
; | d_bad     | db     | 0 - корректный, бит 0: L = 1,      |
; |           |        | бит 1: запрещённый системный тип   |

  d_base    dd ?
  d_size    dd ?
  d_size_hi db ?
  d_p       db ?
  d_dpl     db ?
  d_s       db ?
  d_type    db ?
  d_g       db ?
  d_db      db ?
  d_l       db ?
  d_avl     db ?
  d_null    db ?
  d_bad     db ?

; ========================
; == 1.5 Экран и строки ==
; ========================

; Видеопамять: 80 x 25 клеток по 2 байта - символ, цвет.
; Клетка (row, col) = screen + (row * 80 + col) * 2.
; Цвет: биты 3..0 - символ, 6..4 - фон.

  screen    dd 0
  row       db 0
  color     db 07h
  colors    db 0Fh, 0Bh, 0Ah, 0Eh, 0Dh, 09h
  NCOLORS   equ $-colors
  C_HEAD    equ 07h
  C_BAD     equ 0Ch

; Колонки таблицы (столбец, с которого начинается поле)
  X_IDX     equ 1
  X_SEL     equ 4
  X_BASE    equ 9
  X_SIZE    equ 20
  X_TYPE    equ 32
  X_ACC     equ 38
  X_P       equ 44
  X_DPL     equ 47
  X_AVL     equ 52
  X_BITS    equ 57
  X_NOTE    equ 63

  idx       db 0
  count     db 0

  htable    db '0123456789ABCDEF'

  s_gdt     db 'GDT at ', 0
  s_limit   db 'h, limit ', 0
  s_count   db 'h, entries ', 0
  s_head    db ' #  SEL  BASE       SIZE        TYPE  ACC   P  DPL  AVL  BITS', 0
  s_legend  db ' ACC: X exec  R read  W write  C conforming  D expand-down  A accessed', 0
  s_null    db 'NULL', 0
  s_code    db 'CODE', 0
  s_data    db 'DATA', 0
  s_sys     db 'SYS', 0
  s_noacc   db '----', 0
  s_32      db '32', 0
  s_16      db '16', 0
  s_bad     db 'INVALID:', 0
  s_bad_l   db ' L=1', 0
  s_bad_t   db ' type', 0

.code
; ===========================
; == 2. Разбор дескриптора ==
; ===========================

; ==============
; == 2.1 База ==
; ==============

; база = [7] [4] [3] [2]
;
;   EAX:  [  0000  ] [ [3][2] ]
;   EBX:  [ [7][4] ] [  0000  ]
;   or -> [ [7][4] ] [ [3][2] ]
get_base proc
  push eax
  push ebx

  movzx eax, word ptr [si+2]
  mov bl, byte ptr [si+4]
  mov bh, byte ptr [si+7]
  shl ebx, 16
  or eax, ebx
  mov d_base, eax

  pop ebx
  pop eax
  ret
get_base endp

; ================
; == 2.2 Размер ==
; ================

; лимит = [6] & 0Fh, [1], [0]
; размер = лимит + 1, при G = 1 ещё * 1000h
get_size proc
  push eax
  push ebx

  movzx eax, word ptr [si]
  movzx ebx, byte ptr [si+6]
  and bl, 0Fh
  shl ebx, 16
  or eax, ebx

; размер в байтах
  inc eax
  mov d_size_hi, 0
  test byte ptr [si+6], 80h
  jz gs_store
  shl eax, 12
  setc d_size_hi

gs_store:
  mov d_size, eax

  pop ebx
  pop eax
  ret
get_size endp

; =======================
; == 2.3 Права и флаги ==
; =======================

FIELD macro DST, B, SH, MASK
  mov al, byte ptr [si+B]
  if SH
    shr al, SH
  endif
  and al, MASK
  mov DST, al
endm

get_flags proc
  push ax

;       поле    байт сдвиг маска
  FIELD d_p,    5,   7,    1
  FIELD d_dpl,  5,   5,    3
  FIELD d_s,    5,   4,    1
  FIELD d_type, 5,   0,    0Fh
  FIELD d_g,    6,   7,    1
  FIELD d_db,   6,   6,    1
  FIELD d_l,    6,   5,    1
  FIELD d_avl,  6,   4,    1

  pop ax
  ret
get_flags endp

; ==================================
; == 2.4 Проверка на корректность ==
; ==================================

; Нулевой (все 8 байт 0) - особый: d_null = 1, не ошибка.
; Иначе в d_bad: бит 0 - L = 1, бит 1 - системный тип 0, 8, A, D.
check proc
  push eax
  mov d_null, 0
  mov d_bad, 0

; нулевой?
  mov eax, dword ptr [si]
  or eax, dword ptr [si+4]
  jnz ch_l
  mov d_null, 1
  jmp ch_done

; L = 1?
ch_l:
  cmp d_l, 1
  jne ch_s
  or d_bad, 1

; код/данные - дальше проверять нечего
ch_s:
  cmp d_s, 1
  je ch_done

; системный: запрещённые типы
  mov al, d_type
  cmp al, 0
  je ch_bad
  cmp al, 8
  je ch_bad
  cmp al, 0Ah
  je ch_bad
  cmp al, 0Dh
  jne ch_done

ch_bad:
  or d_bad, 2

ch_done:
  pop eax
  ret
check endp

; ========================
; == 2.5 Разбор целиком ==
; ========================

decode proc
  call get_base
  call get_size
  call get_flags
  call check
  ret
decode endp

; =======================
; == 3. Вывод на экран ==
; =======================

; =================
; == 3.1 Позиция ==
; =================

; AL = столбец, строка - row -> EDI = screen + (row * 80 + col) * 2
goto proc
  push eax
  push ebx

  movzx ebx, al
  movzx eax, row
  imul eax, eax, 80
  add eax, ebx
  shl eax, 1
  add eax, screen
  mov edi, eax

  pop ebx
  pop eax
  ret
goto endp

; ================
; == 3.2 Символ ==
; ================

; AL = символ -> клетка EDI цветом color, EDI на следующую
putc proc
  push ax

  mov ah, color
  mov es:[edi], ax
  add edi, 2

  pop ax
  ret
putc endp

; ================
; == 3.3 Строка ==
; ================

; SI -> строка с 0 в конце
puts proc
  push ax
  push si

ps_loop:
  lodsb
  or al, al
  jz ps_done
  call putc
  jmp ps_loop

ps_done:
  pop si
  pop ax
  ret
puts endp

; PRINT строка  (SI сохраняется: в нём адрес дескриптора)
PRINT macro STR
  push si
  mov si, offset STR
  call puts
  pop si
endm

; =====================
; == 3.4 Числа в hex ==
; =====================

; hex1: AL, младшая тетрада -> 1 цифра
hex1 proc
  push ax
  push bx

  and al, 0Fh
  mov bx, offset htable
  xlat
  call putc

  pop bx
  pop ax
  ret
hex1 endp

; hex2: AL -> 2 цифры
hex2 proc
  push ax

  shr al, 4
  call hex1
  pop ax
  push ax
  call hex1

  pop ax
  ret
hex2 endp

; hex4: AX -> 4 цифры
hex4 proc
  push ax

  mov al, ah
  call hex2
  pop ax
  push ax
  call hex2

  pop ax
  ret
hex4 endp

; hex8: EAX -> 8 цифр; rol 8 раз по 4 возвращает EAX как был
hex8 proc
  push cx

  mov cx, 8
h8_loop:
  rol eax, 4
  call hex1
  loop h8_loop

  pop cx
  ret
hex8 endp

; =====================
; == 3.5 Тип и права ==
; =====================

; TYPE: CODE / DATA / SYS<тип>
; ACC - 4 позиции, буква или '-':
;
; | Позиция | Код      | Данные        |
; |---------|----------|---------------|
; | 1       | X всегда | R всегда      |
; | 2       | R        | W             |
; | 3       | C        | D (вниз)      |
; | 4       | A        | A             |

; AT столбец  (портит AL)
AT macro X
  mov al, X
  call goto
endm

; LETTER бит_типа, буква: буква, если бит есть, иначе '-'
LETTER macro BIT, CH
  local lt_put
  mov al, '-'
  test d_type, BIT
  jz lt_put
  mov al, CH
lt_put:
  call putc
endm

type_acc proc
  push ax

  AT X_TYPE
  cmp d_s, 1
  je ta_cd

; системный
  PRINT s_sys
  mov al, d_type
  call hex1
  AT X_ACC
  PRINT s_noacc
  jmp ta_done

ta_cd:
  test d_type, 8
  jz ta_data

; код
  PRINT s_code
  AT X_ACC
  mov al, 'X'
  call putc
  LETTER 2, 'R'
  LETTER 4, 'C'
  jmp ta_acc

; данные
ta_data:
  PRINT s_data
  AT X_ACC
  mov al, 'R'
  call putc
  LETTER 2, 'W'
  LETTER 4, 'D'

ta_acc:
  LETTER 1, 'A'

ta_done:
  pop ax
  ret
type_acc endp

; ========================
; == 3.6 Строка таблицы ==
; ========================

;  #  SEL  BASE       SIZE        TYPE  ACC   P  DPL  AVL  BITS
;  1  08h  00000000h  100000000h  CODE  XR--  1  0    0    32
row_line proc
  push eax

  AT X_IDX
  mov al, idx
  call hex1

  AT X_SEL
  mov al, idx
  shl al, 3
  call hex2
  mov al, 'h'
  call putc

  AT X_BASE
  cmp d_null, 1
  jne rl_base
  PRINT s_null
  jmp rl_done

rl_base:
  mov eax, d_base
  call hex8
  mov al, 'h'
  call putc

; размер: 33-й бит первой цифрой
  AT X_SIZE
  mov al, d_size_hi
  call hex1
  mov eax, d_size
  call hex8
  mov al, 'h'
  call putc

  call type_acc

  AT X_P
  mov al, d_p
  call hex1
  AT X_DPL
  mov al, d_dpl
  call hex1
  AT X_AVL
  mov al, d_avl
  call hex1

; разрядность - только у кода и данных
  AT X_BITS
  cmp d_s, 1
  je rl_bits
  mov al, '-'
  call putc
  jmp rl_bad
rl_bits:
  cmp d_db, 1
  je rl_32
  PRINT s_16
  jmp rl_bad
rl_32:
  PRINT s_32

; некорректный - красная пометка с причинами
rl_bad:
  cmp d_bad, 0
  je rl_done
  AT X_NOTE
  mov al, color
  push ax
  mov color, C_BAD
  PRINT s_bad
  test d_bad, 1
  jz rl_bad_t
  PRINT s_bad_l
rl_bad_t:
  test d_bad, 2
  jz rl_bad_end
  PRINT s_bad_t
rl_bad_end:
  pop ax
  mov color, al

rl_done:
  pop eax
  ret
row_line endp

; =====================
; == 3.7 Вся таблица ==
; =====================

; Строка 0 - GDTR, 2 - заголовок, 3 + i - запись i, после - легенда.
; Цвет записи i - colors[i mod NCOLORS].
show_gdt proc
  push eax
  push bx
  push si

; GDTR
  mov color, C_HEAD
  mov row, 0
  AT 0
  PRINT s_gdt
  mov eax, dword ptr GDTR+2
  call hex8
  PRINT s_limit
  mov ax, word ptr GDTR
  call hex4
  PRINT s_count
  mov ax, word ptr GDTR
  inc ax
  shr ax, 3
  mov count, al
  call hex2
  mov al, 'h'
  call putc

; заголовок
  mov row, 2
  AT 0
  PRINT s_head

; записи
  mov si, offset GDT
  mov idx, 0
sg_loop:
  call decode

  mov al, idx
  xor ah, ah
  mov bl, NCOLORS
  div bl
  mov bl, ah
  xor bh, bh
  mov al, colors[bx]
  mov color, al

  mov al, idx
  add al, 3
  mov row, al
  call row_line

  add si, 8
  inc idx
  mov al, idx
  cmp al, count
  jb sg_loop

; легенда
  mov color, C_HEAD
  add row, 2
  AT 0
  PRINT s_legend

  pop si
  pop bx
  pop eax
  ret
show_gdt endp

; ==========================
; == 6. Главная программа ==
; ==========================

start:
  mov ax, @data
  mov ds, ax

; экран: текстовый режим 80x25, ES -> видеопамять
  mov ax, 3
  int 10h
  mov ax, 0B800h
  mov es, ax

; линейный адрес GDT -> GDTR
  xor eax, eax
  mov ax, ds
  shl eax, 4
  mov bx, offset GDT
  movzx ebx, bx
  add eax, ebx
  mov dword ptr GDTR+2, eax

  call show_gdt

; курсор DOS вниз, чтобы приглашение не затёрло таблицу (только для DOS)
  mov ah, 2
  xor bh, bh
  mov dx, 1800h
  int 10h

  mov ax, 4C00h
  int 21h

end start
