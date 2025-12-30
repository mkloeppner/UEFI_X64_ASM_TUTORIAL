default rel
bits 64

section .text
global efi_main
; ---------------------------------------------------------------------------
; EFI_STATUS efi_main(EFI_HANDLE ImageHandle, EFI_SYSTEM_TABLE *SystemTable)
; RCX = ImageHandle
; RDX = SystemTable
; ---------------------------------------------------------------------------
efi_main:
    sub rsp, 40                    ; shadow + align
    mov [SystemTable], rdx
    mov r15, rdx                   ; keep SystemTable

    ; pass by reference
    ; Print initial prompt
    ; lea rdx, [msg_prompt]
    ; call safe_print

    ; pass by value (copy)
    sub rsp, 8 ; reserve 8 bytes
    mov rax, [msg_hi]; load massage hi into register ax 
    mov [rsp], rax; write message hi into reserved bytes
    mov rdx, rsp; move text into the second arguments register
    call safe_print
    add rsp, 8

.reset_buffer:
    lea rax, [string_buffer]
    mov [buf_ptr], rax
    mov word [rax], 0

.input_loop:
    ; --- Wait for key (blocks, no CPU burn) ---
    mov rbx, [SystemTable]
    mov rax, [rbx + 96]            ; BootServices
    mov rax, [rax + 80]            ; WaitForEvent

    mov rcx, 1                     ; NumberOfEvents = 
    mov rdx, [r15 + 48]            ; ConIn
    mov rdx, [rdx + 16]            ; ConIn->WaitForKey (EFI_EVENT)
    lea r8,  [event_index]
    sub rsp, 32
    call rax
    add rsp, 32

    ; --- Read key ---
    mov word [input_key], 0
    mov word [input_key + 2], 0

    mov rcx, [r15 + 48]            ; ConIn
    lea rdx, [input_key]
    mov rax, [rcx + 8]             ; ReadKeyStroke
    sub rsp, 32
    call rax
    add rsp, 32

    test rax, rax
    jnz .input_loop                ; should not happen after WaitForEvent

    movzx eax, word [input_key]        ; ScanCode
    movzx ecx, word [input_key + 2]    ; UnicodeChar

    ; --- ESC exits (ScanCode 0x01 or ASCII 0x1B) ---
    cmp ax, 0x17        ; SCAN_ESC (UEFI)
    je .do_exit
    cmp cx, 0x1B
    je .do_exit

    ; --- ENTER processes line ---
    cmp cx, 0x0D
    je .process_line

    ; --- Printable characters only ---
    cmp cx, 0x20
    jb .input_loop

    ; Store UTF-16 char
    mov rdi, [buf_ptr]
    mov [rdi], cx
    add qword [buf_ptr], 2
    mov word [rdi + 2], 0

    ; Echo char
    lea rdx, [temp_char]
    mov [rdx], cx
    mov word [rdx + 2], 0
    call safe_print

    jmp .input_loop

.process_line:
    lea rdx, [msg_result]
    call safe_print
    lea rdx, [string_buffer]
    call safe_print
    lea rdx, [newline]
    call safe_print
    jmp .reset_buffer

.do_exit:
    lea rdx, [msg_exit]
    call safe_print
    add rsp, 40
    xor rax, rax                   ; EFI_SUCCESS
    ret

; ---------------------------------------------------------------------------
; safe_print: prints UTF-16 string in RDX via ConOut->OutputString
; ---------------------------------------------------------------------------
safe_print:
    mov rbx, [SystemTable]
    mov rcx, [rbx + EFI_SYSTEM_TABLE.ConOut]            ; ConOut
    mov rax, [rcx + 8]             ; OutputString
    sub rsp, 32
    call rax
    add rsp, 32
    ret

section .data
    struc EFI_SYSTEM_TABLE
        .Hdr:      resb 24
        .Vendor:   resq 1
        .Revision: resd 1
        resb 4              ; Manual padding to keep alignment
        .ConInH:   resq 1
        .ConIn:    resq 1
        .ConOutH:  resq 1
        .ConOut:   resq 1   ; This will automatically be at offset 64
    endstruc


    msg_prompt dw __utf16__(`\r\nInput: \0`)
    msg_result dw __utf16__(`\r\nYou typed: \0`)
    msg_exit   dw __utf16__(`\r\nExiting to firmware...\r\n\0`)
    newline    dw __utf16__(`\r\n\0`)
    msg_hi dw __utf16__(`Hi\0`)    ; The source data

section .bss
    SystemTable   resq 1
    input_key    resw 2            ; EFI_INPUT_KEY (ScanCode, UnicodeChar)
    buf_ptr      resq 1
    temp_char    resw 2
    string_buffer resw 256
    event_index  resd 1
