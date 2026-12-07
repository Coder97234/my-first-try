SHELL := /bin/sh
ARCH ?= x86_64

ISO ?= output/c720-os.iso

.PHONY: all rootfs iso validate verify-iso native clean write-usb

all: rootfs iso

rootfs:
	./build/run-build.sh $(ARCH)

iso:
	./build/make-c720-iso.sh $(ARCH)

validate:
	./build/validate-c720-rootfs.sh output/rootfs $(ARCH)

verify-iso:
	./build/verify-iso.sh $(ISO)

native:
	./build/build-native.sh $(ARCH)

clean:
	rm -rf output

write-usb:
	@echo "Identify the USB device (whole disk, not a partition):"
	@lsblk -o NAME,SIZE,MODEL,TRAN,MOUNTPOINTS
	@echo
	@echo "Then run:"
	@echo "  sudo dd if=output/c720-os.iso of=/dev/sdX bs=4M status=progress conv=fsync"
	@echo "  sync"
	@echo
	@echo "Replace /dev/sdX with the USB device. This erases it."
