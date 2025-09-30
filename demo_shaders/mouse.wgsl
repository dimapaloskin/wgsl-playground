// u.a      - pixel grid size
// u.color1 - cursor color

fn main(inp: Input) -> vec4f {
    let pixels = 22 - round(u.a * 20);
    let grid_uv = floor(inp.uv * pixels) / pixels;
    let mouse_grid = floor(u.mouse * pixels) / pixels;

    let dist = distance(grid_uv, mouse_grid);
    let highlight = 1.0 - step(0.001, dist);

    var color = vec3f(grid_uv, 0.4);
    color = mix(color, u.color1.rgb, highlight);

    return vec4f(color, 1.0);
}
