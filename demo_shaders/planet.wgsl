const pixels: f32 = 100.0;
const light_origin = vec2f(0.39, 0.39);
const cloud_curve: f32 = 1.3;
const stretch: f32 = 2.0;
const size: f32 = 5.0;
const seed: f32 = 10.0;
const time_speed: f32 = 0.1;
const OCTAVES = 4;
const cloud_cover: f32 = 0.32;

const light_border_1: f32 = 0.5;
const light_border_2: f32 = 0.6;

fn rotate(coord_: vec2f, angle: f32) -> vec2f {
    var coord = coord_;
	coord -= 0.5;
	coord *= mat2x2f(vec2(cos(angle),-sin(angle)),vec2(sin(angle),cos(angle)));
	return coord + 0.5;
}

fn spherify(uv: vec2f) -> vec2f {
	let centered = uv * 2.0 - 1.0;
	let z: f32 = sqrt(1.0 - dot(centered.xy, centered.xy));
	let sphere = centered/(z + 1.0);
	return sphere * 0.5+0.5;
}

fn rand(coord_: vec2f) -> f32{
    var coord = coord_;
    coord = coord % (vec2f(1.0, 1.0) * round(size));
	return fract(sin(dot(coord.xy ,vec2f(12.9898, 78.233))) * 15.5453 * seed);
}

fn circleNoise(uv_: vec2f) -> f32 {
    var uv = uv_;
    let uv_y = floor(uv.y);
    uv.x += uv_y * .31;
    let f = fract(uv);
	let h = rand(vec2(floor(uv.x),floor(uv_y)));
    let m = (length(f-0.25-(h*0.5)));
    let r = h * 0.25;
    return smoothstep(0.0, r, m*0.75);
}

fn noise(coord: vec2f) -> f32 {
	let i = floor(coord);
	let f = fract(coord);

	let a = rand(i);
	let b = rand(i + vec2(1.0, 0.0));
	let c = rand(i + vec2(0.0, 1.0));
	let d = rand(i + vec2(1.0, 1.0));

	let cubic = f * f * (3.0 - 2.0 * f);

	return mix(a, b, cubic.x) + (c - a) * cubic.y * (1.0 - cubic.x) + (d - b) * cubic.x * cubic.y;
}

fn fbm(coord_: vec2f) -> f32 {
    var coord = coord_;
	var value = 0.0;
	var scale = 0.5;

	for (var i = 0; i < OCTAVES ; i++){
		value += noise(coord) * scale;
		coord *= 2.0;
		scale *= 0.5;
	}
	return value;
}

fn cloud_alpha(uv: vec2f) -> f32 {
	var c_noise: f32 = 0.0;

	for (var i = 0; i < 9; i++) {
        let offset = vec2f(f32(i + 1) + 10.0, f32(i + 1) + 10.0);
        c_noise += circleNoise((uv * size * 0.3) + offset + vec2f(u.time * time_speed, 0.0));
    }
	let fbm = fbm(uv*size+c_noise + vec2f(u.time*time_speed, 0.0));

	return fbm;
}

fn main(inp: Input) -> vec4f {
    let rotation: f32 = u.a * -6.2831853072;

    let aspect = u.fb.x / u.fb.y;
    var uv: vec2f = floor(inp.uv * pixels) / pixels;

    let d_light = distance(uv, light_origin);

    let d_circle = distance(uv, vec2(0.5));
    let a: f32 = step(d_circle, 0.49999);


    uv = rotate(uv, rotation * u.time * 0.05);
    uv = spherify(uv);
    uv.y += smoothstep(0.0, cloud_curve, abs(uv.x-0.4));

    let c = cloud_alpha(uv * vec2f(1.0, stretch));

    var col = vec4f(0.3, 0.6, 0.4, 1.0);
	if (c < cloud_cover + 0.03) {
		col = u.color1;
	}
	if (d_light + c*0.2 > light_border_1) {
		col = u.color2;
	}
	if (d_light + c*0.2 > light_border_2) {
		col = u.color3;
	}

	let density_factor = step(cloud_cover, c);
	let mixed_color = mix(vec3f(1.0, 1.0, 1.0), col.rgb, density_factor);
	return vec4f(mixed_color, a * col.a);
}
