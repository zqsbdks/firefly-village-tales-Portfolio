shader_type canvas_item;
// 只要贴图的形状、填一种颜色（outline_ring.gd 在物件后面错开一点画几份，露出来的一圈就是沿轮廓的细亮边）。
// 每份画的时候给的透明度（draw 的 modulate）照样算进去：外圈淡一点。
uniform vec4 fill : source_color = vec4(1.0, 0.97, 0.82, 0.9);
varying float tint_alpha;

void vertex() {
	tint_alpha = COLOR.a;
}

void fragment() {
	COLOR = vec4(fill.rgb, texture(TEXTURE, UV).a * fill.a * tint_alpha);
}
