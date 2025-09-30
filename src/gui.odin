package main

import "core:math"
import "core:strings"

import im "../vendor/imgui"
import "vendor:glfw"

font_embed_gui :: #load("../assets/fonts/Inter_18pt-Regular.ttf", []byte)
font_embed_log :: #load("../assets/fonts/DejaVuSansMono.ttf", []byte)

glyph_ranges := []im.Wchar{0x0020, 0x00FF, 0x2500, 0x257F, 0}

ImGui :: struct {
	font_gui: ^im.Font,
	font_log: ^im.Font,
}

gui_render :: proc() {
	vp := im.GetMainViewport()

	width: f32 = 350
	pad: f32 = 10
	pad_top: f32 = pad
	pad_bottom: f32 = pad

	if state.os.title_less do pad_top += 20

	im.SetNextWindowPos({pad, pad_top})
	im.SetNextWindowSize({width, vp.Size.y - pad_top - pad_bottom})

	if im.Begin("Sidebar", nil, {.NoTitleBar, .NoResize, .NoMove}) {
		// im.Dummy({0, 10 * vp.DpiScale})
		im.ColorEdit4("u.clear_color", &state.uniforms.clear_color, {.Float})
		im.SeparatorText("Uniforms")

		im.ColorEdit4("u.color1", &state.uniforms.color1, {.Float})
		im.ColorEdit4("u.color2", &state.uniforms.color2, {.Float})
		im.ColorEdit4("u.color3", &state.uniforms.color3, {.Float})

		im.SliderFloat("u.a", &state.uniforms.a, 0, 1)
		im.SliderFloat("u.b", &state.uniforms.b, 0, 1)
		im.SliderFloat("u.c", &state.uniforms.c, 0, 1)
		im.SliderFloat("u.d", &state.uniforms.d, 0, 1)
		im.SeparatorText("Debug")
		im.Text("u.frame: %d", u32(state.uniforms.frame_count))
		im.Text("u.time: %.2f", state.uniforms.time)
		im.Text("u.mouse: (%.2f, %.2f)", state.uniforms.mouse_pos.x, state.uniforms.mouse_pos.y)
		im.Text(
			"u.last_mouse: (%.2f, %.2f)",
			state.uniforms.last_mouse_pos.x,
			state.uniforms.last_mouse_pos.y,
		)
		im.Text(
			"u.mouse_buttons: (%.2f, %.2f)",
			state.uniforms.mouse_buttons.x,
			state.uniforms.mouse_buttons.y,
		)
		im.Text("u.fb: (%.2f, %.2f)", state.uniforms.fb_size.x, state.uniforms.fb_size.y)
		im.Text("u.win: (%.2f, %.2f)", state.uniforms.win_size.x, state.uniforms.win_size.y)
	}

	im.End()
}

gui_render_errors :: proc() {
	if state.wgpu.compile_error_message == nil do return
	vp := im.GetMainViewport()

	pad: f32 = 10
	pad_top: f32 = pad
	pad_bottom: f32 = pad

	if state.os.title_less do pad_top += 20

	width: f32 = vp.Size.x - 2 * pad
	height: f32 = vp.Size.y - pad_top - pad_bottom


	im.SetNextWindowPos({pad, pad_top})
	im.SetNextWindowSize({width, height})


	im.PushStyleColor(im.Col.WindowBg, 0xff111111)

	if im.Begin("Errors", nil, {.NoCollapse, .NoResize, .NoMove}) {
		im.BeginChild("ErrorRegion", {0, 0}, nil, nil)
		im.PushStyleVarImVec2(im.StyleVar.ItemSpacing, {4, 1})

		im.PushFont(state.gui.imgui.font_log)

		im.TextWrapped(
			strings.clone_to_cstring(state.wgpu.compile_error_message.?, context.temp_allocator),
		)

		im.PopFont()
		im.PopStyleVar()

		if im.GetScrollY() >= im.GetScrollMaxY() {
			im.SetScrollHereY(1.0)
		}

		im.EndChild()
	}
	im.PopStyleColor()
	im.End()
}

gui_setup_look_and_feel :: proc() {
	io := im.GetIO()
	io.ConfigFlags += {.NavEnableKeyboard, .NavEnableGamepad}

	font_config_gui: im.FontConfig = {
		FontDataOwnedByAtlas = false,
		FontNo               = 0,
		SizePixels           = 15,
		OversampleH          = 3,
		OversampleV          = 3,
		PixelSnapH           = false,
		GlyphExtraSpacing    = {0, 0},
		GlyphOffset          = {0, 0},
		GlyphRanges          = nil,
		GlyphMinAdvanceX     = 0,
		GlyphMaxAdvanceX     = math.F32_MAX,
		MergeMode            = false,
		FontBuilderFlags     = 0,
		RasterizerMultiply   = 1,
		RasterizerDensity    = 1,
		EllipsisChar         = 0,
	}

	state.gui.imgui.font_gui = im.FontAtlas_AddFontFromMemoryTTF(
		io.Fonts,
		raw_data(font_embed_gui),
		i32(len(font_embed_gui)),
		15,
		&font_config_gui,
		nil,
	)


	font_config_log: im.FontConfig = {
		FontDataOwnedByAtlas = false,
		FontNo               = 0,
		SizePixels           = 15,
		OversampleH          = 3,
		OversampleV          = 3,
		PixelSnapH           = false,
		GlyphExtraSpacing    = {0, 0},
		GlyphOffset          = {0, 0},
		GlyphRanges          = nil,
		GlyphMinAdvanceX     = 0,
		GlyphMaxAdvanceX     = math.F32_MAX,
		MergeMode            = false,
		FontBuilderFlags     = 0,
		RasterizerMultiply   = 1,
		RasterizerDensity    = 1,
		EllipsisChar         = 0,
	}

	state.gui.imgui.font_log = im.FontAtlas_AddFontFromMemoryTTF(
		io.Fonts,
		raw_data(font_embed_log),
		i32(len(font_embed_log)),
		15,
		&font_config_log,
		&glyph_ranges[0],
	)

	io.FontDefault = state.gui.imgui.font_gui
	im.StyleColorsDark()

	style := im.GetStyle()
	style.WindowRounding = 5
	style.FrameRounding = 5
	style.GrabRounding = 5
	style.ScrollbarSize = 10
	style.ScrollbarRounding = 5

	style.Colors[im.Col.TitleBgActive] = {0.1, 0.1, 0.1, 1}
	style.Colors[im.Col.SliderGrab] = {0.05, 0.05, 0.05, 1}
	style.Colors[im.Col.SliderGrabActive] = {0.2, 0.2, 0.2, 1}
	style.Colors[im.Col.FrameBg] = {0.2, 0.2, 0.2, 1}
	style.Colors[im.Col.FrameBgHovered] = {0.25, 0.25, 0.25, 1}
	style.Colors[im.Col.FrameBgActive] = {0.35, 0.35, 0.35, 1}
	style.Colors[im.Col.TextSelectedBg] = {0.6, 0.6, 0.6, 0.5}

	x_scale, y_scale := glfw.GetWindowContentScale(state.os.window)

	io.DisplayFramebufferScale = {x_scale, y_scale}
	im.Style_ScaleAllSizes(style, max(x_scale, y_scale))
}
