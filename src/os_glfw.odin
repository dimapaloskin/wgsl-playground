package main

import "base:intrinsics"
import "core:log"
import "core:strings"

// @TODO: only macos
import NS "core:sys/darwin/Foundation"

import "vendor:glfw"
import "vendor:wgpu"
import "vendor:wgpu/glfwglue"

OS :: struct {
	window:                glfw.WindowHandle,
	title:                 string,
	width:                 u32,
	height:                u32,
	fb_width:              u32,
	fb_height:             u32,
	size_callback:         Size_Callback,
	frame_callback:        Frame_Callback,
	key_callback:          Key_Callback,
	cursor_pos_callback:   CursorPos_Callback,
	scroll_callback:       Scroll_Callback,
	mouse_button_callback: MouseButton_Callback,
	drop_callback:         Drop_Callback,
	always_on_top:         bool,
	title_less:            bool,
}

Window_Config :: struct {
	width:                 u32,
	height:                u32,
	title:                 string,
	size_callback:         Size_Callback,
	frame_callback:        Frame_Callback,
	key_callback:          Key_Callback,
	cursor_pos_callback:   CursorPos_Callback,
	scroll_callback:       Scroll_Callback,
	mouse_button_callback: MouseButton_Callback,
	drop_callback:         Drop_Callback,
}

Size_Callback :: proc()
Frame_Callback :: proc()
Key_Callback :: proc(key, action, mods: i32)
CursorPos_Callback :: proc(x_pos, y_pos: f64)
Scroll_Callback :: proc(x_offset, y_offset: f64)
MouseButton_Callback :: proc(button, action, mods: i32)
Drop_Callback :: proc(path: string)

os_init :: proc(config: Window_Config) {
	if config.frame_callback == nil {
		log.panicf("Frame callback is required")
	}

	glfw.SetErrorCallback(proc "c" (error: i32, description: cstring) {
		context = odin_ctx

		log.panicf("GLFW Error: {}: {}", error, description)
	})

	title := strings.clone_to_cstring(config.title)
	defer delete(title)

	if glfw.Init() == glfw.FALSE do return

	glfw.WindowHint(glfw.CLIENT_API, glfw.NO_API)
	glfw.WindowHint(glfw.COCOA_RETINA_FRAMEBUFFER, glfw.FALSE)
	glfw.WindowHint(glfw.SCALE_TO_MONITOR, glfw.TRUE)
	glfw.WindowHint(glfw.FLOATING, state.os.always_on_top ? glfw.TRUE : glfw.FALSE)

	state.os.window = glfw.CreateWindow(i32(config.width), i32(config.height), title, nil, nil)

	glfw.SetWindowSizeCallback(state.os.window, size_callback)
	glfw.SetKeyCallback(state.os.window, key_callback)
	glfw.SetCursorPosCallback(state.os.window, cursor_pos_callback)
	glfw.SetScrollCallback(state.os.window, scroll_callback)
	glfw.SetMouseButtonCallback(state.os.window, mouse_button_callback)
	glfw.SetDropCallback(state.os.window, drop_callback)

	state.os.size_callback = config.size_callback
	state.os.frame_callback = config.frame_callback
	state.os.key_callback = config.key_callback
	state.os.cursor_pos_callback = config.cursor_pos_callback
	state.os.scroll_callback = config.scroll_callback
	state.os.mouse_button_callback = config.mouse_button_callback
	state.os.drop_callback = config.drop_callback

	state.os.title = config.title
	os_update_size()
}

os_deinit :: proc() {
	glfw.DestroyWindow(state.os.window)
	glfw.Terminate()
}

os_get_surface :: proc() -> wgpu.Surface {
	return glfwglue.GetSurface(state.wgpu.instance, state.os.window)
}

os_update_size :: proc() {
	iw, ih: i32

	iw, ih = glfw.GetFramebufferSize(state.os.window)
	state.os.fb_width = u32(iw)
	state.os.fb_height = u32(ih)

	iw, ih = glfw.GetWindowSize(state.os.window)
	state.os.width = u32(iw)
	state.os.height = u32(ih)
}

os_set_always_on_top :: proc(val: bool) {
	state.os.always_on_top = val
	glfw.SetWindowAttrib(state.os.window, glfw.FLOATING, i32(val))
}

os_set_titleless :: proc(val: bool) {
	state.os.title_less = val
	when ODIN_OS == .Darwin {
		ns_window := glfw.GetCocoaWindow(state.os.window)
		NS.Window_setTitlebarAppearsTransparent(ns_window, val)

		if val {
			NS.Window_setStyleMask(
				ns_window,
				{.FullSizeContentView, .Closable, .Resizable, .Miniaturizable, .Titled},
			)
			glfw.SetWindowTitle(state.os.window, "")
		} else {
			NS.Window_setStyleMask(ns_window, {.Closable, .Resizable, .Miniaturizable, .Titled})
			glfw.SetWindowTitle(
				state.os.window,
				strings.clone_to_cstring(state.os.title, context.temp_allocator),
			)
		}
	}

}

@(private = "file")
size_callback :: proc "c" (window: glfw.WindowHandle, width, height: i32) {
	context = odin_ctx

	if state.os.size_callback != nil {
		state.os.size_callback()
	}
}

@(private = "file")
key_callback :: proc "c" (window: glfw.WindowHandle, key, scancode, action, mods: i32) {
	context = odin_ctx

	when ODIN_DEBUG {
		if key == glfw.KEY_ESCAPE {
			glfw.SetWindowShouldClose(window, true)
		}
	}

	if state.os.key_callback != nil {
		state.os.key_callback(key, action, mods)
	}
}

@(private = "file")
cursor_pos_callback :: proc "c" (window: glfw.WindowHandle, x_pos, y_pos: f64) {
	context = odin_ctx

	if state.os.cursor_pos_callback != nil {
		state.os.cursor_pos_callback(x_pos, y_pos)
	}
}

@(private = "file")
scroll_callback :: proc "c" (window: glfw.WindowHandle, x_offset, y_offset: f64) {
	context = odin_ctx

	if state.os.scroll_callback != nil {
		state.os.scroll_callback(x_offset, y_offset)
	}
}

@(private = "file")
mouse_button_callback :: proc "c" (window: glfw.WindowHandle, button, action, mods: i32) {
	context = odin_ctx

	if state.os.mouse_button_callback != nil {
		state.os.mouse_button_callback(button, action, mods)
	}
}

@(private = "file")
drop_callback :: proc "c" (window: glfw.WindowHandle, count: i32, paths: [^]cstring) {
	context = odin_ctx

	if state.os.drop_callback == nil do return

	if count < 1 do return

	path := strings.clone_from_cstring(paths[0], context.temp_allocator)
	state.os.drop_callback(path)
}
