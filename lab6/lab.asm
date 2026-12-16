; Лаба 6. Защищённый режим

.386p

; ===============
; == 1. Данные ==
; ===============

PM_DATA segment para public 'DATA' use32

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

GDT label byte
  NULL_descr db 8 dup(0)
  CODE_descr db 0FFh, 0FFh, 00h,  00h,  00h, 9Ah, 0CFh, 00h
  DATA_descr db 0FFh, 0FFh, 00h,  00h,  00h, 92h, 0CFh, 00h
  DESCR3     db 0FFh, 7Fh,  00h,  00h,  00h, 52h, 8Ch,  10h
  DESCR4     db 0FFh, 00h,  00h,  00h,  00h, 8Ah, 40h,  0C8h
  DESCR5     db 02h,  00h,  0FFh, 0FFh, 00h, 81h, 00h,  00h
  DESCR6     db 0FFh, 0FFh, 00h,  00h,  00h, 92h, 40h,  00h
  DESCR7     db 0FFh, 0Fh,  00h,  00h,  02h, 0F6h, 60h, 00h
GDT_size equ $-GDT

  SEL_CODE  equ 08h
  SEL_FLAT  equ 10h
  SEL_DATA  equ 30h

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
; | d_bad     | db     | 0 - корректный, иначе причины:     |
; |           |        | бит 0: бит 21 (L) = 1              |
; |           |        | бит 1: зарезервированный сист. тип |
; |           |        | бит 2: TSS меньше минимума         |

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
  colors    db 0Fh, 0Bh, 0Ah, 0Eh, 0Dh, 09h, 03h, 06h
  NCOLORS   equ $-colors
  C_HEAD    equ 07h
  C_BAD     equ 0Ch

  X_IDX     equ 1
  X_SEL     equ 4
  X_BASE    equ 9
  X_SIZE    equ 20
  X_TYPE    equ 32
  X_ACC     equ 38
  X_P       equ 44
  X_DPL     equ 46
  X_AVL     equ 50
  X_BITS    equ 54
  X_NOTE    equ 59

  idx       db 0
  count     db 0

  htable    db '0123456789ABCDEF'

  s_gdt     db 'GDT at ', 0
  s_limit   db 'h, limit ', 0
  s_count   db 'h, entries ', 0
  s_head    db ' #  SEL  BASE       SIZE        TYPE  ACC   P DPL AVL BITS', 0
  s_legend  db ' ACC: X exec  R read  W write  C conforming  D expand-down  A accessed', 0
  s_legend2 db ' INVALID: bit21 - reserved bit = 1, type - reserved system type,', 0
  s_legend3 db '          size - TSS smaller than 2Ch (16-bit) / 68h (32-bit)', 0
  s_null    db 'NULL', 0
  s_code    db 'CODE', 0
  s_data    db 'DATA', 0
  s_stack   db 'STACK', 0
  s_32      db '32', 0
  s_16      db '16', 0
  s_bad     db 'INVALID:', 0
  s_bad_l   db ' bit21', 0
  s_bad_t   db ' type', 0
  s_bad_s   db ' size', 0

; Системные типы (S = 0): название по номеру типа
  s_t0      db 'RESERVED', 0
  s_t1      db 'TSS16 free', 0
  s_t2      db 'LDT', 0
  s_t3      db 'TSS16 busy', 0
  s_t4      db 'CALLGATE16', 0
  s_t5      db 'TASK GATE', 0
  s_t6      db 'INTGATE16', 0
  s_t7      db 'TRAPGATE16', 0
  s_t9      db 'TSS32 free', 0
  s_tB      db 'TSS32 busy', 0
  s_tC      db 'CALLGATE32', 0
  s_tE      db 'INTGATE32', 0
  s_tF      db 'TRAPGATE32', 0
  sys_names dd offset s_t0, offset s_t1, offset s_t2, offset s_t3
            dd offset s_t4, offset s_t5, offset s_t6, offset s_t7
            dd offset s_t0, offset s_t9, offset s_t0, offset s_tB
            dd offset s_tC, offset s_t0, offset s_tE, offset s_tF

  gdtr_now  dw ?
            dd ?

; =================================
; == 1.6 Стек защищённого режима ==
; =================================

  pm_stack     db 400h dup(?)
  pm_stack_top label dword

PM_DATA ends

PM_CODE segment para public 'CODE' use32
  assume cs:PM_CODE, ds:PM_DATA, ss:PM_DATA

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

  movzx eax, word ptr es:[esi+2]
  mov bl, byte ptr es:[esi+4]
  mov bh, byte ptr es:[esi+7]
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

  movzx eax, word ptr es:[esi]
  movzx ebx, byte ptr es:[esi+6]
  and bl, 0Fh
  shl ebx, 16
  or eax, ebx

; размер в байтах
  inc eax
  mov d_size_hi, 0
  test byte ptr es:[esi+6], 80h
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
  mov al, byte ptr es:[esi+B]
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
check proc
  push eax
  mov d_null, 0
  mov d_bad, 0

; нулевой?
  mov eax, dword ptr es:[esi]
  or eax, dword ptr es:[esi+4]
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

; системный: зарезервированные типы
  mov al, d_type
  cmp al, 0
  je ch_bad
  cmp al, 8
  je ch_bad
  cmp al, 0Ah
  je ch_bad
  cmp al, 0Dh
  je ch_bad

; TSS: минимальный размер по типу
  cmp al, 1
  je ch_tss16
  cmp al, 3
  je ch_tss16
  cmp al, 9
  je ch_tss32
  cmp al, 0Bh
  je ch_tss32
  jmp ch_done

ch_tss16:
  mov eax, 2Ch
  jmp ch_size
ch_tss32:
  mov eax, 68h

; размер 4 ГБ (d_size_hi = 1) заведомо больше
ch_size:
  cmp d_size_hi, 0
  jne ch_done
  cmp d_size, eax
  jae ch_done
  or d_bad, 4
  jmp ch_done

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

; Экран - 80 x 25 клеток, каждая 2 байта: символ, цвет.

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

puts proc
  push ax
  push esi

ps_loop:
  lodsb
  or al, al
  jz ps_done
  call putc
  jmp ps_loop

ps_done:
  pop esi
  pop ax
  ret
puts endp

; PRINT строка  (ESI сохраняется: в нём адрес дескриптора)
PRINT macro STR
  push esi
  mov esi, offset STR
  call puts
  pop esi
endm

; =====================
; == 3.4 Числа в hex ==
; =====================

; hex1: AL, младшая тетрада -> 1 цифра
hex1 proc
  push ax
  push ebx

  and al, 0Fh
  mov ebx, offset htable
  xlat
  call putc

  pop ebx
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
  push ecx

  mov ecx, 8
h8_loop:
  rol eax, 4
  call hex1
  loop h8_loop

  pop ecx
  ret
hex8 endp

; =====================
; == 3.5 Тип и права ==
; =====================

; TYPE: CODE / DATA / STACK (данные, растут вниз); у системного -
; название из sys_names на месте TYPE и ACC.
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
  push ebx
  push esi

  AT X_TYPE
  cmp d_s, 1
  je ta_cd

; системный: название по номеру типа
  movzx ebx, d_type
  mov esi, sys_names[ebx*4]
  call puts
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

; данные или стек (E = 1)
ta_data:
  test d_type, 4
  jnz ta_stack
  PRINT s_data
  jmp ta_dacc
ta_stack:
  PRINT s_stack
ta_dacc:
  AT X_ACC
  mov al, 'R'
  call putc
  LETTER 2, 'W'
  LETTER 4, 'D'

ta_acc:
  LETTER 1, 'A'

ta_done:
  pop esi
  pop ebx
  pop ax
  ret
type_acc endp

; ========================
; == 3.6 Строка таблицы ==
; ========================

; #  SEL  BASE       SIZE        TYPE  ACC   P DPL AVL BITS
;  1  08h  00000000h  100000000h  CODE  XR--  1 0   0   32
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

; разрядность - по D/B, у системных тоже
  AT X_BITS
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
  jz rl_bad_s
  PRINT s_bad_t
rl_bad_s:
  test d_bad, 4
  jz rl_bad_end
  PRINT s_bad_s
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

;   ESI = база GDT, count = (лимит + 1) / 8
;   для idx = 0 .. count-1:
;     decode     - 8 байт по ESI -> карточка
;     цвет       - colors[idx mod NCOLORS]
;     row_line   - карточка -> строка экрана 3 + idx
;     ESI += 8
; Строка 0 - GDTR, 2 - заголовок, 3 + i - запись i, после - легенда.
; Цвет записи i - colors[i mod NCOLORS].
show_gdt proc
  push eax
  push ebx
  push esi

; GDTR
  sgdt fword ptr gdtr_now
  mov color, C_HEAD
  mov row, 0
  AT 0
  PRINT s_gdt
  mov eax, dword ptr gdtr_now+2
  call hex8
  PRINT s_limit
  mov ax, word ptr gdtr_now
  call hex4
  PRINT s_count
  mov ax, word ptr gdtr_now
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

; записи: ESI - линейный адрес очередного дескриптора
  mov esi, dword ptr gdtr_now+2
  mov idx, 0
sg_loop:
  call decode

  mov al, idx
  xor ah, ah
  mov bl, NCOLORS
  div bl
  movzx ebx, ah
  mov al, colors[ebx]
  mov color, al

  mov al, idx
  add al, 3
  mov row, al
  call row_line

  add esi, 8
  inc idx
  mov al, idx
  cmp al, count
  jb sg_loop

; легенда
  mov color, C_HEAD
  add row, 2
  AT 0
  PRINT s_legend
  inc row
  AT 0
  PRINT s_legend2
  inc row
  AT 0
  PRINT s_legend3

  pop esi
  pop ebx
  pop eax
  ret
show_gdt endp

; =============================
; == 4. Страничная адресация ==
; =============================

; Линейный адрес = каталог (10 бит) | таблица (10 бит) | смещение (12 бит)
;
; | Что             | Где     | Содержимое                          |
; |-----------------|---------|-------------------------------------|
; | каталог страниц | PDIR    | запись 0 -> PTAB, остальные 0       |
; | таблица страниц | PTAB    | запись i -> i * 1000h (первые 4 МБ) |
; | запись N        | PTAB+4N | -> 0B8000h (видеопамять)            |
;
;

  N           equ 2
  PDIR        equ 100000h
  PTAB        equ 101000h
  PG_FLAGS    equ 7
  VIDEO       equ 0B8000h
  SCREEN_LIN  equ N * 1000h

paging proc
  push eax
  push ecx
  push edi
  cld

; каталог: одна запись
  mov edi, PDIR
  mov eax, PTAB + PG_FLAGS
  stosd
  mov ecx, 1023
  xor eax, eax
  rep stosd

; таблица: страница i -> i * 1000h; EDI уже = PTAB
  mov eax, PG_FLAGS
  mov ecx, 1024
pg_fill:
  stosd
  add eax, 1000h
  loop pg_fill

; подмена до включения: страница N -> видеопамять
  mov dword ptr es:[PTAB + N*4], VIDEO + PG_FLAGS

; CR3 = каталог, CR0.PG = 1
  mov eax, PDIR
  mov cr3, eax
  mov eax, cr0
  or eax, 80000000h
  mov cr0, eax
  jmp short pg_on
pg_on:

  pop edi
  pop ecx
  pop eax
  ret
paging endp

; ========================================
; == 5. Защищённый режим: главная часть ==
; ========================================

; | Регистр | Селектор | Дескриптор           | Для чего                  |
; |---------|----------|----------------------|---------------------------|
; | CS      | 08h      | 1: код, база 0       | исполнять код             |
; | DS, SS  | 30h      | 6: база = PM_DATA    | переменные (offset X)     |
; | ES      | 10h      | 2: данные, база 0    | вся память: GDT, страницы |
;
pm_entry:
  mov ax, SEL_DATA
  mov ds, ax
  mov ss, ax
  mov esp, offset pm_stack_top
  mov ax, SEL_FLAT
  mov es, ax

; страницы, затем вывод через подменённую страницу
  call paging
  mov screen, SCREEN_LIN
  call show_gdt

  jmp $

PM_CODE ends

; ========================================
; == 6. Реальный режим: старт и переход ==
; ========================================

RM_CODE segment para public 'CODE' use16
  assume cs:RM_CODE, ds:PM_DATA, ss:RM_STACK

; ===============
; == 6.1 Экран ==
; ===============

; Текстовый режим 80x25, экран чистый
clear_screen proc
  push ax

  mov ax, 3
  int 10h

  pop ax
  ret
clear_screen endp

; =========================
; == 6.2 Линейные адреса ==
; =========================

data_linear proc
  xor eax, eax
  mov ax, PM_DATA
  shl eax, 4
  ret
data_linear endp

; База DESCR6 = PM_DATA (байты 2, 3, 4, 7)
set_data_base proc
  push eax
  push ebx

  call data_linear
  mov word ptr DESCR6+2, ax
  mov ebx, eax
  shr ebx, 16
  mov byte ptr DESCR6+4, bl
  mov byte ptr DESCR6+7, bh

  pop ebx
  pop eax
  ret
set_data_base endp

; GDTR = PM_DATA + offset GDT
set_gdtr proc
  push eax
  push ebx

  call data_linear
  mov ebx, offset GDT
  add eax, ebx
  mov dword ptr GDTR+2, eax

  pop ebx
  pop eax
  ret
set_gdtr endp

; Операнд дальнего jmp = PM_CODE * 16 + offset pm_entry
set_entry proc
  push eax
  push ebx

  xor eax, eax
  mov ax, PM_CODE
  shl eax, 4
  mov ebx, offset pm_entry
  add eax, ebx
  mov dword ptr cs:entry_off, eax

  pop ebx
  pop eax
  ret
set_entry endp

; ===================
; == 6.3 Линия A20 ==
; ===================

; Без неё адреса от 1 МБ (каталог страниц) заворачиваются в 0
enable_a20 proc
  push ax

  in al, 92h
  or al, 2
  out 92h, al

  pop ax
  ret
enable_a20 endp

; ===========================
; == 6.4 Запрет прерываний ==
; ===========================

; cli - маскируемые,
; бит 7 порта 70h - немаскируемое (NMI)
disable_ints proc
  push ax

  cli
  in al, 70h
  or al, 80h
  out 70h, al

  pop ax
  ret
disable_ints endp

; =========================
; == 6.5 Старт и переход ==
; =========================

start:
  mov ax, PM_DATA
  mov ds, ax

  call clear_screen
  call set_data_base
  call set_gdtr
  call set_entry
  call enable_a20
  lgdt fword ptr GDTR
  call disable_ints

; CR0.PE = 1 и сразу дальний jmp 08h:pm_entry
  mov eax, cr0
  or al, 1
  mov cr0, eax

  db 66h, 0EAh
entry_off dd ?
  dw SEL_CODE

RM_CODE ends

RM_STACK segment para stack 'STACK' use16
  db 100h dup(?)
RM_STACK ends

end start
