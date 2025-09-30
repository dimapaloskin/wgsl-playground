package main

import "core:fmt"
import "core:log"
import "core:strings"

import "../vendor/imgui/imgui_impl_wgpu"
import "vendor:wgpu"

Wgpu_State :: struct {
	instance:              wgpu.Instance,
	surface:               wgpu.Surface,
	adapter:               wgpu.Adapter,
	device:                wgpu.Device,
	surface_format:        wgpu.TextureFormat,
	config:                wgpu.SurfaceConfiguration,
	queue:                 wgpu.Queue,
	check_shader_error:    bool,
	is_shader_error:       bool,
	compile_error_message: Maybe(string),
}

wgpu_init :: proc() {
	state.wgpu.instance = wgpu.CreateInstance(nil)
	if state.wgpu.instance == nil do log.panic("WGPU is not supported")
	state.wgpu.surface = os_get_surface()

	wgpu_request_adapter_sync()
	defer wgpu.AdapterRelease(state.wgpu.adapter)
	wgpu_request_device_sync(
		&{
			label = "Default Device",
			defaultQueue = {label = "Default Queue"},
			deviceLostCallbackInfo = {callback = wgpu_on_device_lost},
			uncapturedErrorCallbackInfo = {callback = wgpu_on_uncaptured_device_error},
		},
	)

	when ODIN_DEBUG {
		wgpu_print_debug_info()
		wgpu_print_limits()
	}

	surface_caps, status := wgpu.SurfaceGetCapabilities(state.wgpu.surface, state.wgpu.adapter)
	ensure(status == .Success, "Failed to get surface capabilities")

	// state.wgpu.surface_format = surface_caps.formats[0] // .BGRA8Unorm?
	state.wgpu.surface_format = .BGRA8Unorm
	when ODIN_DEBUG {
		log.debug("Supported formats:")
		for i in 0 ..< surface_caps.formatCount {
			f := surface_caps.formats[i]
			log.debugf("{}", f)
		}
	}

	state.wgpu.config = wgpu.SurfaceConfiguration {
		device      = state.wgpu.device,
		usage       = {.RenderAttachment},
		format      = state.wgpu.surface_format,
		width       = state.os.fb_width,
		height      = state.os.fb_height,
		presentMode = .Fifo,
		alphaMode   = .Opaque,
	}

	init_info := imgui_impl_wgpu.INIT_INFO_DEFAULT
	init_info.Device = state.wgpu.device
	init_info.NumFramesInFlight = 3
	init_info.RenderTargetFormat = state.wgpu.surface_format

	imgui_impl_wgpu.Init(init_info)


	wgpu.SurfaceConfigure(state.wgpu.surface, &state.wgpu.config)
	state.wgpu.queue = wgpu.DeviceGetQueue(state.wgpu.device)
}

wgpu_deinit :: proc() {
	wgpu.QueueRelease(state.wgpu.queue)
	wgpu.DeviceRelease(state.wgpu.device)
	wgpu.InstanceRelease(state.wgpu.instance)
}

wgpu_request_adapter_sync :: proc() {
	on_adapter :: proc "c" (
		status: wgpu.RequestAdapterStatus,
		adapter: wgpu.Adapter,
		message: string,
		userdata1: rawptr,
		userdat2: rawptr,
	) {
		context = odin_ctx

		if status != .Success || adapter == nil {
			log.panicf("WGPU request adapter failure: [%v] %s", status, message)
		}

		state.wgpu.adapter = adapter
	}

	wgpu.InstanceRequestAdapter(
		state.wgpu.instance,
		&{compatibleSurface = state.wgpu.surface},
		{callback = on_adapter},
	)

	ensure(state.wgpu.adapter != nil, "Failed to request adapter")
}

wgpu_request_device_sync :: proc(desc: ^wgpu.DeviceDescriptor) {
	on_device :: proc "c" (
		status: wgpu.RequestDeviceStatus,
		device: wgpu.Device,
		message: string,
		userdata1: rawptr,
		userdata2: rawptr,
	) {
		context = odin_ctx

		if status != .Success || device == nil {
			log.panicf("WGPU request device failure: [%v] %s", status, message)
		}

		state.wgpu.device = device
	}

	wgpu.AdapterRequestDevice(state.wgpu.adapter, desc, {callback = on_device})

	ensure(state.wgpu.device != nil, "Failed to request device")
}

wgpu_on_device_lost :: proc "c" (
	device: ^wgpu.Device,
	reason: wgpu.DeviceLostReason,
	message: string,
	ud1, ud2: rawptr,
) {
	context = odin_ctx

	log.errorf("device lost: {}, reason: {}", message, reason)

	unimplemented("on_device_lost")
}

wgpu_on_uncaptured_device_error :: proc "c" (
	device: ^wgpu.Device,
	type: wgpu.ErrorType,
	message: string,
	ud1, ud2: rawptr,
) {
	context = odin_ctx

	if state.wgpu.check_shader_error {
		fmt.eprintfln("shader error: {}", type)
		fmt.eprintln(message)
		state.wgpu.is_shader_error = true
		if msg, ok := state.wgpu.compile_error_message.?; ok {
			delete(msg)
		}

		state.wgpu.compile_error_message = strings.clone(message)
		return
	}

	log.panicf("uncaptured device error: {}, type: {}", message, type)
}

wgpu_get_next_surface_view_data :: proc(
) -> (
	surface_texture: wgpu.SurfaceTexture,
	target_view: wgpu.TextureView,
	skip_frame: bool,
) {
	surface_texture = wgpu.SurfaceGetCurrentTexture(state.wgpu.surface)
	switch surface_texture.status {
	case .SuccessOptimal, .SuccessSuboptimal:
	// all fine, do nothing
	case .Timeout, .Outdated, .Lost:
		if surface_texture.texture != nil {
			wgpu.TextureRelease(surface_texture.texture)
		}
		resize()
		return {}, {}, true

	case .OutOfMemory, .Error, .DeviceLost:
		log.panicf("get_current_texture status=%v", surface_texture.status)
	}

	target_view = wgpu.TextureCreateView(
		surface_texture.texture,
		&{
			label = "Surface texture view",
			format = wgpu.TextureGetFormat(surface_texture.texture),
			dimension = ._2D,
			baseMipLevel = 0,
			mipLevelCount = 1,
			baseArrayLayer = 0,
			arrayLayerCount = 1,
			aspect = .All,
		},
	)

	return surface_texture, target_view, false
}

wgpu_print_debug_info :: proc() {
	info, status := wgpu.AdapterGetInfo(state.wgpu.adapter)
	if status != .Success {
		log.panicf("WGPU adapter info failure: [%v]", status)
	}

	fmt.println("Adapter info:")
	fmt.printfln("  Vendor: {}, {}", info.vendorID, info.vendor)
	fmt.printfln("  Architecture: {}", info.architecture)
	fmt.printfln("  Device: {}, {}", info.deviceID, info.device)
	fmt.printfln("  Description: {}", info.description)
	fmt.printfln("  Backend: %s", info.backendType)
	fmt.printfln("  Adapter type: %s", info.adapterType)
}

wgpu_print_limits :: proc() {
	limits, status := wgpu.DeviceGetLimits(state.wgpu.device)
	if status != .Success {
		log.panicf("WGPU device limits failure: [%v]", status)
	}

	fmt.println("Device limits:")
	fmt.printfln("  maxBindGroups: {}", limits.maxBindGroups)
	fmt.printfln("  maxBufferSize: {}", limits.maxBufferSize)
	fmt.printfln("  maxBindingsPerBindGroup: {}", limits.maxBindingsPerBindGroup)
	fmt.printfln("  maxVertexAttributes: {}", limits.maxVertexAttributes)
	fmt.printfln("  maxUniformBuffersPerShaderStage: {}", limits.maxUniformBuffersPerShaderStage)
	fmt.printfln("  maxUniformBufferBindingSize: {}", limits.maxUniformBufferBindingSize)
}
