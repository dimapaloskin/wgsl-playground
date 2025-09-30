package main

import "base:runtime"
import "core:flags"
import "core:log"
import "core:os"
import "core:path/filepath"
import "core:time"

import im "../vendor/imgui"
import "../vendor/imgui/imgui_impl_glfw"
import "../vendor/imgui/imgui_impl_wgpu"

import "vendor:glfw"
import "vendor:wgpu"

odin_ctx: runtime.Context

state: struct {
	os:               OS,
	wgpu:             Wgpu_State,
	current_pipeline: Pipeline,
	running:          bool,
	uniforms:         Uniforms,
	watch_file:       Maybe(Watch_File),
	gui:              struct {
		inspector: bool,
		imgui:     ImGui,
	},
}

main :: proc() {
	context.logger = log.create_console_logger()
	odin_ctx = context

	if len(os.args) > 1 {
		state.watch_file = watch_file_init(os.args[1])
	}

	os_init(
		{
			title = "WGSL Playground",
			width = 800,
			height = 600,
			frame_callback = frame,
			size_callback = resize,
			key_callback = key_callback,
			drop_callback = drop_callback,
			mouse_button_callback = mouse_button_callback,
			cursor_pos_callback = cursor_pos_callback,
		},
	)

	init_uniforms()

	im.CHECKVERSION()
	im.CreateContext()
	gui_setup_look_and_feel()

	ensure(imgui_impl_glfw.InitForOther(state.os.window, true))

	wgpu_init()

	recreate_pipeline()

	resize()
	run()
	cleanup()
}

cleanup :: proc() {
	imgui_impl_wgpu.Shutdown()
	default_pipeline_release(state.current_pipeline)
	wgpu_deinit()
	imgui_impl_glfw.Shutdown()
	im.DestroyContext()
	if watch_file, ok := state.watch_file.?; ok {
		watch_file_deint(&watch_file)
	}
	os_deinit()
}

init_uniforms :: proc() {
	mouse_x, mouse_y := glfw.GetCursorPos(state.os.window)
	state.uniforms.mouse_pos = {
		f32(mouse_x) / f32(state.os.width),
		f32(mouse_y) / f32(state.os.height),
	}

	state.uniforms.color1 = {1, 0, 0, 1}
	state.uniforms.color2 = {0, 1, 0, 1}
	state.uniforms.color3 = {0, 0, 1, 1}

	state.uniforms.clear_color = {0.153, 0.161, 0.18, 1}
}

run :: proc() {
	dt: f32

	for !glfw.WindowShouldClose(state.os.window) {
		if watch_file_is_changed(state.watch_file) do recreate_pipeline()

		if state.current_pipeline.ok {
			state.uniforms.time = f32(
				time.duration_seconds(time.tick_since(state.current_pipeline.start_tick)),
			)
		}

		glfw.PollEvents()
		state.os.frame_callback()
		state.uniforms.frame_count += 1.0
	}
}

key_callback :: proc(key, action, mods: i32) {
	if key == glfw.KEY_ESCAPE && action == glfw.PRESS {
		glfw.SetWindowShouldClose(state.os.window, true)
	}
	if key == glfw.KEY_R && action == glfw.PRESS {
		recreate_pipeline()
	}

	if key == glfw.KEY_GRAVE_ACCENT && action == glfw.PRESS {
		state.gui.inspector = !state.gui.inspector
	}

	if key == glfw.KEY_T && action == glfw.PRESS {
		os_set_always_on_top(!state.os.always_on_top)
	}

	if key == glfw.KEY_F && action == glfw.PRESS {
		os_set_titleless(!state.os.title_less)
	}
}

frame :: proc() {
	imgui_impl_glfw.NewFrame()
	imgui_impl_wgpu.NewFrame()
	im.NewFrame()
	if state.gui.inspector == true do gui_render()
	gui_render_errors()
	im.Render()

	surface_texture, target_view, skip_frame := wgpu_get_next_surface_view_data()
	if skip_frame do return
	defer wgpu.TextureRelease(surface_texture.texture)
	defer wgpu.TextureViewRelease(target_view)

	command_encoder := wgpu.DeviceCreateCommandEncoder(state.wgpu.device, nil)
	defer wgpu.CommandEncoderRelease(command_encoder)


	render_pass_encoder := wgpu.CommandEncoderBeginRenderPass(
		command_encoder,
		&{
			colorAttachmentCount = 1,
			colorAttachments = &wgpu.RenderPassColorAttachment {
				view = target_view,
				loadOp = .Clear,
				storeOp = .Store,
				clearValue = {
					f64(state.uniforms.clear_color.r),
					f64(state.uniforms.clear_color.g),
					f64(state.uniforms.clear_color.b),
					f64(state.uniforms.clear_color.a),
				},
				depthSlice = wgpu.DEPTH_SLICE_UNDEFINED,
			},
		},
	)

	if state.current_pipeline.ok {
		wgpu.RenderPassEncoderSetPipeline(render_pass_encoder, state.current_pipeline.rp)
		wgpu.RenderPassEncoderSetBindGroup(
			render_pass_encoder,
			0,
			state.current_pipeline.bind_group,
		)
		wgpu.QueueWriteBuffer(
			state.wgpu.queue,
			state.current_pipeline.uniform_buffer,
			0,
			rawptr(&state.uniforms),
			size_of(state.uniforms),
		)
		wgpu.RenderPassEncoderDraw(render_pass_encoder, 6, 1, 0, 0)
	}

	imgui_impl_wgpu.RenderDrawData(im.GetDrawData(), render_pass_encoder)
	wgpu.RenderPassEncoderEnd(render_pass_encoder)
	wgpu.RenderPassEncoderRelease(render_pass_encoder)

	command_buffer := wgpu.CommandEncoderFinish(command_encoder, nil)
	defer wgpu.CommandBufferRelease(command_buffer)

	wgpu.QueueSubmit(state.wgpu.queue, {command_buffer})
	wgpu.SurfacePresent(state.wgpu.surface)
}

resize :: proc() {
	os_update_size()

	state.wgpu.config.width = state.os.fb_width
	state.wgpu.config.height = state.os.fb_height

	state.uniforms.win_size.x = f32(state.os.width)
	state.uniforms.win_size.y = f32(state.os.height)

	state.uniforms.fb_size.x = f32(state.os.fb_width)
	state.uniforms.fb_size.y = f32(state.os.fb_height)

	wgpu.SurfaceConfigure(state.wgpu.surface, &state.wgpu.config)
}

recreate_pipeline :: proc() {
	default_pipeline_release(state.current_pipeline)
	state.current_pipeline.ok = false

	state.watch_file = watch_file_recreate(&state.watch_file)
	if state.watch_file == nil do return


	new_pipeline, ok := default_pipeline_create(
		state.watch_file.?.content,
		filepath.base(state.watch_file.?.path),
	)
	if !ok do return

	state.current_pipeline = new_pipeline
	state.uniforms.frame_count = 0
}

drop_callback :: proc(path: string) {
	log.debugf("{}", path)
	if watch_file, ok := &state.watch_file.?; ok {
		watch_file_deint(watch_file)
	}

	state.watch_file = watch_file_init(path)
	recreate_pipeline()
}

mouse_button_callback :: proc(button, action, mods: i32) {
	io := im.GetIO()
	if io.WantCaptureMouse do return

	switch {
	case button == glfw.MOUSE_BUTTON_LEFT && action == glfw.PRESS:
		state.uniforms.mouse_buttons.x = 1.0
		update_last_mouse_pos()

	case button == glfw.MOUSE_BUTTON_LEFT && action == glfw.RELEASE:
		state.uniforms.mouse_buttons.x = 0.0
		update_last_mouse_pos()

	case button == glfw.MOUSE_BUTTON_RIGHT && action == glfw.PRESS:
		state.uniforms.mouse_buttons.y = 1.0

	case button == glfw.MOUSE_BUTTON_RIGHT && action == glfw.RELEASE:
		state.uniforms.mouse_buttons.y = 0.0
	}
}

cursor_pos_callback :: proc(x_pos, y_pos: f64) {
	x, y := normalize_cursor_pos(x_pos, y_pos)
	state.uniforms.mouse_pos = {x, y}

	io := im.GetIO()

	if io.WantCaptureMouse do return

	if state.uniforms.mouse_buttons.x > 0.0 {
		state.uniforms.last_mouse_pos = {x, y}
	}
}

update_last_mouse_pos :: proc() {
	xx, yy := glfw.GetCursorPos(state.os.window)
	x, y := normalize_cursor_pos(xx, yy)
	state.uniforms.last_mouse_pos = {x, y}
}

normalize_cursor_pos :: proc(x, y: f64) -> (f32, f32) {
	xx := clamp(f32(x) / f32(state.os.width), 0.0, 1.0)
	yy := clamp(f32(y) / f32(state.os.height), 0.0, 1.0)

	return xx, yy
}
