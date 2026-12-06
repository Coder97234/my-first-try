# Xyvora build environment

The reproducible build environment uses Alpine 3.20 and includes the tools for
the root filesystem, initramfs, and hybrid BIOS/UEFI ISO.

From the repository root, build the rootfs and then the ISO:

```sh
./build/run-build.sh
./build/make-c720-iso.sh
```

The container is only the build host. Generated files are written to the ignored
`output/` directory; the bootable image is `output/c720-os.iso`. The live image
logs in the `c720` user automatically and launches the Xyvora desktop without
an installer or first-run setup.
