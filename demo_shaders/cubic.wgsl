fn circle(center: vec2f, radius: f32, coord: vec2f) -> bool {
    return length(coord - center) - radius < 0;
}

fn main(input: Input) -> vec4f {
    let aspect = u.fb.y / u.fb.x;
    let uv = input.norm.xy * vec2f(1.0, aspect);

    var color = u.clear_color;

    let is_circle = circle(vec2f(0, 0), 0.2, uv.xy);

    if (is_circle) {
        color = mix(u.color1, u.color2, abs(sin(u.time)));
    }

    return color;
}
