# Xyvora build environment

The reproducible build environment uses Alpine 3.20 and includes the tools for
the root filesystem, initramfs, and hybrid BIOS/UEFI images. The default
`x86_64` build targets the Acer C720 and other 64-bit PCs. An `x86` build is
available for legacy-BIOS 32-bit PCs and x86 emulators such as copy.sh/v86.

From the repository root, build the rootfs and then the ISO and raw `.img`:

```sh
./build/run-build.sh
./build/make-c720-iso.sh
```

The raw `.img` is a BIOS-bootable hybrid image for hard-disk/USB-style emulator
input. It contains the same live system as its matching ISO. Select **Xyvora
(startup debug)** in GRUB to trace the early live-boot commands; normal boot
does not enable command tracing.

To build the 32-bit x86 variant instead, run:

```sh
./build/run-build.sh x86
./build/make-c720-iso.sh x86
```

Generated files are written to the ignored `output/` directory. The x86_64
artifacts are `output/c720-os.iso` and `output/c720-os.img`; the 32-bit
artifacts are `output/xyvora-x86.iso` and `output/xyvora-x86.img`. The live
image logs in the `c720` user automatically and launches the Xyvora desktop
without an installer or first-run setup.
