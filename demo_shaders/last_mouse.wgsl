fn norm(coord: vec2f, aspect: f32) -> vec2f {
    let norm = mat3x3f(
        1.0, 0.0, 0.0,
        0.0, aspect, 0.0,
        -0.5, -0.5 * aspect, 0.0,
    );

    return (norm * vec3f(coord, 1.0)).xy;
}

fn main(inp: Input) -> vec4f {
    let uv = norm(inp.uv, inp.aspect_ratio);
    let mouse = norm(u.last_mouse, inp.aspect_ratio);

    let radius: f32 = u.a;
    let smoothness = u.b / 100;

    let center = vec2f(mouse);
    let dist = length(center - uv) -  radius;
    let color = vec4f(u.color1.rgb, smoothstep(-smoothness, smoothness, -dist));

    return color;
}
