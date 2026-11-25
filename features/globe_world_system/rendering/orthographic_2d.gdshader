shader_type canvas_item;

uniform vec3 globe_center = vec3(1.0, 0.0, 0.0);
uniform vec3 globe_east = vec3(0.0, 0.0, 1.0);
uniform vec3 globe_north = vec3(0.0, 1.0, 0.0);

varying float horizon_depth;
varying vec4 tile_color;

void vertex() {
    // Original 3D sphere position is packed in VERTEX.xy and UV.x.
    vec3 spherical = vec3(VERTEX.x, VERTEX.y, UV.x);
    horizon_depth = dot(spherical, globe_center);
    tile_color = COLOR;

    VERTEX = vec2(
        dot(spherical, globe_east),
        -dot(spherical, globe_north)
    );
}

void fragment() {
    if (horizon_depth < 0.0) {
        discard;
    }
    COLOR = tile_color;
}
