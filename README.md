![screenshot](media/screen.png)

> just a playground for WGSL shaders

### Build

```bash
git submodule update --init --recursive
cd vendor/imgui
python3 -m venv .venv
. ./.venv/bin/activate
pip3 install ply
python3 build.py
git apply ../../imgui_impl_wgpu.patch
cd ../../
just build-release
./out/wgsl-playground ./demo_shaders/mouse.wgsl
```

### Keys

- `` ` `` - open uniforms inspector
- `T` - toggle always on top
