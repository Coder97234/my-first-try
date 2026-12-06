# Reproducible build environment

Stage 1 provides an Alpine 3.20 container with the tools needed for the C720
rootfs and hybrid ISO stages.

Build the environment:

```sh
docker build -t c720-os-builder build/
```

Enter it:

```sh
docker run --rm -it -v "$(pwd)":/workspace c720-os-builder
```

The container is the build host only. The target OS will be assembled into
`output/` through later build scripts and will not be committed to git.
