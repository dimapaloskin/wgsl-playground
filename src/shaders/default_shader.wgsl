struct Input {
    @builtin(position) position: vec4<f32>,
    @location(0) norm: vec2<f32>,
    @location(1) uv: vec2<f32>,
    @location(2) aspect_ratio: f32,
}

struct Uniforms {
    clear_color:    vec4<f32>,
    win:            vec2<f32>,
    fb:             vec2<f32>,
    mouse:          vec2<f32>,
    last_mouse:     vec2<f32>,
    mouse_buttons:  vec2<f32>,
    frame:          u32,
    time:           f32,

    color1:         vec4<f32>,
    color2:         vec4<f32>,
    color3:         vec4<f32>,

    a:              f32,
    b:              f32,
    c:              f32,
    d:              f32,
}

@group(0) @binding(0) var<uniform> u: Uniforms;

@vertex
fn vs_main(@builtin(vertex_index) in_vertex_index: u32) -> Input {
    let s: f32 = 1.0;
    let pos = array(
        vec2f(-s,  s),  // top left
        vec2f( s,  s),  // top right
        vec2f(-s, -s),  // bottom left
        vec2f( s,  s),  // top right
        vec2f( s, -s),  // bottom right
        vec2f(-s, -s)   // bottom left
    );

    var out: Input;
    out.position = vec4<f32>(pos[in_vertex_index], 0.0, 1.0);
    out.norm = vec2f(
      pos[in_vertex_index].x,
      pos[in_vertex_index].y,
    );
    out.uv = vec2f(
        (1.0 + pos[in_vertex_index].x) * 0.5,
        1.0 - (1.0 + pos[in_vertex_index].y) * 0.5,
    );
    out.aspect_ratio = u.fb.y / u.fb.x;
    return out;
}

@fragment
fn fs_main(input: Input) -> @location(0) vec4<f32> {
    return main(input);
}
