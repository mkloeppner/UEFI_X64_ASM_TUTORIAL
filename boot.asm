bits 64
default rel

segment .text
global efi_main

efi_main:
    ; --- 1. SETUP STACK AND ALIGNMENT ---
    ; UEFI calling convention: RCX = ImageHandle, RDX = SystemTable
    push rbp
    mov rbp, rsp
    sub rsp, 64                 ; Shadow space + alignment

    mov [SystemTable], rdx      ; Save for safety
    mov [ImageHandle], rcx

    ; --- 2. GET BOOT SERVICES ---
    ; SystemTable -> BootServices is at offset 96 (0x60)
    mov r8, [rdx + 96]          ; R8 = BootServices pointer
    mov [BootServices], r8

    ; --- 3. LOCATE GOP ---
    ; LocateProtocol(ProtocolGUID, Registration, Interface)
    ; LocateProtocol is at offset 320 (0x140) in BootServices
    lea rcx, [gop_guid]         ; Arg 1: GUID
    xor rdx, rdx                ; Arg 2: Registration (NULL)
    lea r8, [gop_ptr]           ; Arg 3: Interface (Pointer to store address)
    
    mov rax, [BootServices]
    call [rax + 320]            ; Call LocateProtocol
    
    test rax, rax
    jnz error_halt              ; If RAX != 0, it failed

    ; --- 4. EXTRACT FRAMEBUFFER ---
    mov rsi, [gop_ptr]          ; RSI = GOP Interface
    mov rbx, [rsi + 24]         ; RBX = GOP->Mode
    mov rdi, [rbx + 24]         ; RDI = Mode->FrameBufferBase
    mov r12, [rbx + 12]         ; R12 = PixelsPerScanLine (Stride)

    ; --- 5. VISUAL DEBUG: BLUE/RED STRIP ---
    ; We fill the first 1000 pixels to make it very visible
    mov rcx, 1000
    mov eax, 0x00FF0000         ; Try Red/Blue (depends on BGR/RGB)

.debug_pixel:
    mov [rdi], eax              ; Write to framebuffer
    add rdi, 4
    dec rcx
    jnz .debug_pixel

    ; --- 6. DRAW THE 'A' ---
    ; Reset RDI to the base (we moved it in the loop above)
    mov rdi, [rbx + 24]
    lea r9, [font_a]
    mov r10, 0x00FFFFFF         ; White

    xor rbx, rbx                ; Y
.row_loop:
    mov al, [r9 + rbx]
    mov rcx, 8                  ; X
.col_loop:
    dec rcx
    bt ax, cx
    jnc .skip_pixel
    
    ; Math: ( (Y+100) * Stride + (7-X+100) ) * 4
    mov rax, rbx
    add rax, 100                ; Y Offset
    imul rax, r12
    mov rdx, 7
    sub rdx, rcx
    add rdx, 100                ; X Offset
    add rax, rdx
    shl rax, 2
    mov [rdi + rax], r10        ; Write Pixel
.skip_pixel:
    test rcx, rcx
    jnz .col_loop
    inc rbx
    cmp rbx, 8
    jl .row_loop

.hang:
    hlt
    jmp .hang

error_halt:
    ; Critical Failure - No GOP found
    hlt
    jmp error_halt

segment .data
align 16
gop_guid: 
    dd 0x9042a9de
    dw 0x23dc, 0x4a38
    db 0x96, 0xfb, 0x7a, 0xde, 0xd0, 0x80, 0x51, 0x6a

SystemTable:  dq 0
ImageHandle:  dq 0
BootServices: dq 0
gop_ptr:      dq 0
font_a:       db 00011000b, 00111100b, 01100110b, 01100110b, 01111110b, 01100110b, 01100110b, 00000000b