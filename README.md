# MMIX Linux From Scratch

This project provides recipes for building a Linux From Scratch (LFS) root filesystem for MMIX. It uses Clang and LLVM libc to build the target userspace and runs the MMIX Linux kernel under QEMU. The [source manifests](manifests/) pin the inputs. The [porting notes](docs/porting.md) record the LFS baseline, MMIX adaptations and build status.

## Configuration

Run GNU Make from the project root on a Linux host with a native C/C++ build environment. The defaults place build files in `build/`, images in `out/`, temporary files in `tmp/` and the download cache in `downloads/`.

To change paths or use existing tools, copy the [configuration example](config/local.mk.example) to `config/local.mk`. For a read-only checkout, keep the configuration outside the repository, select writable directories and pass `LOCAL_CONFIG=/path/to/local.mk` to Make. Each build can use its own workspace and share `DOWNLOADS_DIR` with other builds.

## Build and run

Run `make help` to list project commands and available package targets. Make discovers packages from the [recipes directory](recipes/). Use `make <package>` with a name from that list.

To prepare the tools and kernel from pinned sources, run these commands in order.

```sh
make fetch
make tools
make kernel
```

The fetch step requires network access to populate a fresh cache. Package targets can then use the cached sources and the MMIX toolchain.

Run `make image` to package the files staged in `$(BUILD_DIR)/rootfs/` as an initramfs. Run `make run` with a bootable kernel and initramfs in `$(OUT_DIR)`. The target LFS system uses systemd as PID 1. Production boot support is still in development.
