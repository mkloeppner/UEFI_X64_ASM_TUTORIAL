; =============================================================================
; UEFI FULL SCREEN RED FILL - STABILIZED OFFSETS
; =============================================================================
bits 64
default rel

segment .text
global efi_main

efi_main:
    push rbp
    mov rbp, rsp
    sub rsp, 64

    ; 1. Save SystemTable (RDX)
    mov r9, [rdx + 96]          ; r9 = BootServices pointer
    
    ; 2. Locate GOP
    lea rcx, [gop_guid]         
    xor rdx, rdx                
    lea r8, [gop_ptr]           
    call [r9 + 320]             ; LocateProtocol
    
    test rax, rax
    jnz error_halt

    ; 3. Extract Framebuffer Base and Size
    ; Based on UEFI Spec: 
    ; GOP_Ptr + 24  = Address of Mode Structure
    ; Mode_Ptr + 24 = Address of Framebuffer Base (Physical)
    ; Mode_Ptr + 32 = Framebuffer Size
    mov rsi, [gop_ptr]          ; RSI = GOP Interface
    mov rbx, [rsi + 24]         ; RBX = Mode Structure Pointer
    
    mov rdi, [rbx + 24]         ; RDI = Framebuffer Base Address
    mov rsi, [rbx + 32]         ; RSI = Framebuffer Size (in bytes)

    ; 4. SAFETY CHECK
    test rdi, rdi
    jz error_halt               ; If Base is 0, we can't write.
    test rsi, rsi
    jz error_halt               ; If Size is 0, nothing to fill.

    ; 5. KERNEL: BRUTE FORCE FILL
    ; Instead of X/Y math, we fill the entire byte range [Base to Base+Size]
    ; This bypasses Stride/Resolution issues entirely.
    
    mov rax, rsi                ; RAX = Total bytes
    shr rax, 2                  ; RAX = Total pixels (Size / 4)
    mov rcx, rax                ; RCX = Loop Counter
    mov edx, 0x00FF0000         ; Color: RED

.fill_loop:
    mov [rdi], edx              ; Write 4-byte pixel
    add rdi, 4                  ; Move to next pixel
    dec rcx
    jnz .fill_loop

.done:
    hlt
    jmp .done

error_halt:
    hlt
    jmp error_halt

segment .data
align 16
gop_guid: 
    dd 0x9042a9de
    dw 0x23dc, 0x4a38
    db 0x96, 0xfb, 0x7a, 0xde, 0xd0, 0x80, 0x51, 0x6a
gop_ptr: dq 0