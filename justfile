OUT_DIR := "out"
BIN_NAME := "wgsl-playground"
OUT_PATH := OUT_DIR/BIN_NAME

alias default-run := run
alias default-build := build

create-out-dir:
  mkdir -p {{OUT_DIR}}

build: create-out-dir
  odin build src -debug -out:{{OUT_PATH}}

run *args: create-out-dir
  odin run src -debug -out:{{OUT_PATH}} -- {{args}}

run-wgpu-debug *args:
  odin run src -debug -define:WGPU_DEBUG=true -out:{{OUT_PATH}} -- {{args}}

build-release: create-out-dir
  odin build src \
    -o:speed \
    -no-bounds-check \
    -no-type-assert \
    -disable-assert \
    -microarch:native \
    -use-single-module -extra-linker-flags:"-target arm64-apple-macos26.0" \
    -out:{{OUT_PATH}}
