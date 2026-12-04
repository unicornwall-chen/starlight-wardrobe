// v7.1：穿鞋時隱藏素體露出鞋外的腳趾
// 鞋子圖是外八側角度、素體腳掌朝前，直接疊上去會在鞋旁露出腳趾。
// 規則：畫布 y >= zone_y 的範圍內，只保留「鞋子也有畫到」（外擴 dilate_px）的皮膚。
shader_type canvas_item;

uniform bool mask_enabled = false;
uniform sampler2D shoe_tex : filter_linear;
uniform vec2 body_origin;   // 素體貼圖左上角在 1440x2160 原畫布的位置
uniform vec2 body_size;
uniform vec2 shoe_origin;   // 鞋子貼圖左上角在原畫布的位置
uniform vec2 shoe_size;
uniform float zone_y = 1790.0;
uniform float dilate_px = 3.0;

float shoe_alpha(vec2 p) {
	vec2 suv = (p - shoe_origin) / shoe_size;
	if (suv.x < 0.0 || suv.y < 0.0 || suv.x > 1.0 || suv.y > 1.0) {
		return 0.0;
	}
	return textureLod(shoe_tex, suv, 0.0).a;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (mask_enabled) {
		vec2 p = body_origin + UV * body_size;
		if (p.y >= zone_y) {
			float a = 0.0;
			for (int dx = -1; dx <= 1; dx++) {
				for (int dy = -1; dy <= 1; dy++) {
					a = max(a, shoe_alpha(p + vec2(float(dx), float(dy)) * dilate_px));
				}
			}
			if (a < 0.03) {
				c.a = 0.0;
			}
		}
	}
	COLOR = c;
}
