fn main(inp: Input) -> vec4f {
    let aspect = u.fb.x / u.fb.y;
    let p: vec2f = (2.0 * inp.uv.xy - u.last_mouse * 2) * vec2f(aspect, 1.0);

    let r = length(p);

    return vec4f(u.mouse_buttons.x, r, r, 1.0);
}
