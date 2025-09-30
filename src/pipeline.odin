package main

import "core:log"
import "core:strings"
import "core:time"

import "vendor:wgpu"

Pipeline :: struct {
	rp:             wgpu.RenderPipeline,
	bind_group:     wgpu.BindGroup,
	uniform_buffer: wgpu.Buffer,
	ok:             bool,
	start_tick:     time.Tick,
}

Uniforms :: struct #packed {
	clear_color:    [4]f32, // 16
	win_size:       [2]f32, // 24
	fb_size:        [2]f32, // 32
	mouse_pos:      [2]f32, // 40
	last_mouse_pos: [2]f32, // 48
	mouse_buttons:  [2]f32,
	frame_count:    u32, // 52
	time:           f32, // 56
	color1:         [4]f32,
	color2:         [4]f32,
	color3:         [4]f32,
	a:              f32,
	b:              f32,
	c:              f32,
	d:              f32,
}


default_shader_source: string : #load("./shaders/default_shader.wgsl")

default_pipeline_create :: proc(
	shader_source: string,
	name: string = "Default Shader",
) -> (
	Pipeline,
	bool,
) {
	state.wgpu.check_shader_error = true
	state.wgpu.is_shader_error = false

	full_shader_source := strings.concatenate(
		{shader_source, default_shader_source},
		context.temp_allocator,
	)

	module := wgpu.DeviceCreateShaderModule(
		state.wgpu.device,
		&{
			label = name,
			nextInChain = &wgpu.ShaderSourceWGSL {
				sType = .ShaderSourceWGSL,
				code = full_shader_source,
			},
		},
	)

	state.wgpu.check_shader_error = false
	if state.wgpu.is_shader_error do return {}, false

	defer wgpu.ShaderModuleRelease(module)

	buffer := wgpu.DeviceCreateBuffer(
		state.wgpu.device,
		&{mappedAtCreation = false, size = size_of(Uniforms), usage = {.CopyDst, .Uniform}},
	)

	entries := [1]wgpu.BindGroupLayoutEntry {
		{
			binding = 0,
			visibility = {.Fragment, .Vertex},
			buffer = {
				type = .Uniform,
				hasDynamicOffset = false,
				minBindingSize = size_of(Uniforms),
			},
		},
	}

	bind_group_layout := wgpu.DeviceCreateBindGroupLayout(
		state.wgpu.device,
		&{entryCount = 1, entries = raw_data(&entries)},
	)
	defer wgpu.BindGroupLayoutRelease(bind_group_layout)

	layout := wgpu.DeviceCreatePipelineLayout(
		state.wgpu.device,
		&{
			label = "Main Shader Pipeline Layout",
			bindGroupLayoutCount = 1,
			bindGroupLayouts = &bind_group_layout,
		},
	)
	defer wgpu.PipelineLayoutRelease(layout)

	bind_group := wgpu.DeviceCreateBindGroup(
		state.wgpu.device,
		&{
			entryCount = 1,
			entries = raw_data(
				&[1]wgpu.BindGroupEntry {
					{binding = 0, buffer = buffer, offset = 0, size = size_of(Uniforms)},
				},
			),
			layout = bind_group_layout,
		},
	)

	render_pipeline := wgpu.DeviceCreateRenderPipeline(
		state.wgpu.device,
		&{
			layout = layout,
			vertex = {
				bufferCount = 0,
				buffers = nil,
				module = module,
				entryPoint = "vs_main",
				constantCount = 0,
				constants = nil,
			},
			fragment = &{
				module = module,
				entryPoint = "fs_main",
				constantCount = 0,
				constants = nil,
				targetCount = 1,
				targets = &wgpu.ColorTargetState {
					format = state.wgpu.surface_format,
					writeMask = wgpu.ColorWriteMaskFlags_All,
					blend = &{
						alpha = {srcFactor = .Zero, dstFactor = .One, operation = .Add},
						color = {
							srcFactor = .SrcAlpha,
							dstFactor = .OneMinusSrcAlpha,
							operation = .Add,
						},
					},
				},
			},
			primitive = {
				cullMode = .None,
				frontFace = .CCW,
				topology = .TriangleList,
				stripIndexFormat = .Undefined,
			},
			multisample = {count = 1, mask = 0xffffffff, alphaToCoverageEnabled = false},
			depthStencil = nil,
		},
	)

	pipeline := Pipeline {
		rp             = render_pipeline,
		bind_group     = bind_group,
		uniform_buffer = buffer,
		ok             = true,
		start_tick     = time.tick_now(),
	}

	{
		if msg, ok := state.wgpu.compile_error_message.?; ok {
			delete(msg)
		}
	}
	state.wgpu.compile_error_message = nil
	return pipeline, true
}

default_pipeline_release :: proc(pip: Pipeline) {
	if pip.ok {
		log.debug("RenderPipelineRelease")
		wgpu.RenderPipelineRelease(pip.rp)
		log.debug("BindGroupRelease")
		wgpu.BindGroupRelease(pip.bind_group)
		log.debug("BufferRelease")
		wgpu.BufferRelease(pip.uniform_buffer)
		log.debug("DONE")
	}
}
