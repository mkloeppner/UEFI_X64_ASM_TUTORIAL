# Pfade zu den Tools
NASM = "C:\Program Files\NASM\nasm.exe"
LLD  = "C:\Program Files\LLVM\bin\lld-link.exe"
QEMU = "C:\Program Files\qemu\qemu-system-x86_64.exe"

# Pfade zur Firmware und ESP
OVMF_CODE = .\testing\edk2\x64\code.fd
OVMF_VARS = .\testing\edk2\x64\vars.fd
EFI_DIR   = .\testing\boot
EFI_TESTING_PATH=$(EFI_DIR)\EFI\BOOT

# Dateinamen
SRC = boot.asm
OBJ = boot.obj
EFI = BOOTX64.EFI

all: $(EFI)

# Schritt 1: Assemblieren
$(OBJ): $(SRC)
	$(NASM) -f win64 $(SRC) -o $(OBJ)

# Schritt 2: Linken
$(EFI): $(OBJ)
	$(LLD) /entry:efi_main /subsystem:efi_application /machine:x64 /nodefaultlib /out:$(EFI) $(OBJ)

# Schritt 3: Testen in QEMU
run: $(EFI)
	@echo "Kopiere $(EFI) nach $(EFI_TESTING_PATH)..."
	copy $(EFI) $(EFI_TESTING_PATH)
	$(QEMU) -drive if=pflash,format=raw,readonly=on,file=$(OVMF_CODE) \
	        -drive if=pflash,format=raw,file=$(OVMF_VARS) \
	        -drive format=raw,file=fat:rw:$(EFI_DIR) \
	        -net none

clean:
	del $(OBJ) $(EFI) $(EFI_TESTING_PATH)\$(EFI)