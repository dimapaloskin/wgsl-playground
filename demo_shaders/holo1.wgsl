fn main(inp: Input) -> vec4f {
    let aspect = u.fb.x / u.fb.y;
    let p: vec2f = (2.0 * inp.uv.xy - 1) * vec2f(aspect, 1.0);

    let r = length(p);

    var uv = vec2f(0.0, r);
    uv = (2.0 * uv) - 1.0;

    var beam_width: f32 = abs(1.0 / (10 * (1.0 - u.last_mouse.x) *  uv.y));
    beam_width = clamp(beam_width, 0.0, 2.0);

    let beam = vec3f(beam_width) * u.color1.rgb;
    return vec4f(beam, beam_width);
}
