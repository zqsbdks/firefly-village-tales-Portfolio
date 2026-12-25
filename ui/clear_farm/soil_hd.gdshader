shader_type canvas_item;
uniform sampler2D dry_soil : source_color, filter_nearest, repeat_enable;
uniform sampler2D wet_soil : source_color, filter_nearest, repeat_enable;
varying vec2 world_cell;
varying vec4 paint_tint;
void vertex() {
	world_cell=VERTEX/16.0;
	paint_tint=COLOR;
}
float patch_alpha(vec2 point) {
	if(any(lessThan(point,vec2(0.0))) || any(greaterThan(point,vec2(1.0)))) return 0.0;
	vec2 q=abs(point-0.5)-vec2(0.32);
	float distance=length(max(q,0.0))+min(max(q.x,q.y),0.0)-0.14;
	float irregular=0.012*sin(world_cell.x*9.0+world_cell.y*5.0)+0.008*sin(world_cell.y*11.0+world_cell.x*3.0);
	return 1.0-step(0.0,distance+irregular);
}
// Coverage of the merged soil patch at a point of this cell (neighbour mask joins edges and corners).
float soil_at(vec2 cell, int mask) {
	bool left=cell.x<0.5;
	bool top=cell.y<0.5;
	bool across_x=(mask & (left ? 8 : 2))!=0;
	bool across_y=(mask & (top ? 1 : 4))!=0;
	int diagonal=top ? (left ? 16 : 32) : (left ? 128 : 64);
	if(across_x && across_y) {
		if((mask & diagonal)==0) {
			vec2 corner=abs(cell-vec2(left ? 0.0 : 1.0,top ? 0.0 : 1.0));
			return 1.0-patch_alpha(vec2(0.5)+corner*4.5);
		}
		return 1.0;
	}
	vec2 edge=cell;
	if(across_x) edge.x=0.5;
	if(across_y) edge.y=0.5;
	return patch_alpha(edge);
}
void fragment() {
	int mask=int(floor(UV.x*256.0));
	float wet=floor(UV.y*2.0);
	vec2 cell=fract(UV*vec2(256.0,2.0));
	float alpha=soil_at(cell,mask);
	// 512 source pixels per 128 world units, same scale as every other material.
	vec2 p=fract((floor(world_cell*64.0)+0.5)/512.0);
	vec3 earth=mix(texture(dry_soil,p).rgb,texture(wet_soil,p).rgb,step(0.5,wet));
	// Raised bed: a lit lip along the top edge, a darker front face along the bottom, softer side edges,
	// and a faint shadow just below the bed. Joined plots have no inner edges, so the lip runs round the whole field.
	float k=0.16;
	float above=soil_at(cell-vec2(0.0,0.07),mask);
	float below=soil_at(cell+vec2(0.0,k),mask);
	float sides=min(soil_at(cell-vec2(0.05,0.0),mask),soil_at(cell+vec2(0.05,0.0),mask));
	if(alpha>0.5) {
		if(below<0.5) {
			// Front face of the bed: packed earth, lit at its top and shaded toward the ground.
			float t=0.0;
			for(int i=1;i<=8;i++) t+=soil_at(cell+vec2(0.0,k*float(i)/8.0),mask);
			vec3 wall=mix(vec3(0.36,0.22,0.13),vec3(0.55,0.37,0.22),t/8.0);
			earth=mix(wall,wall*mix(1.0,0.78,step(0.5,wet)),1.0)*(0.92+0.16*fract(sin(dot(floor(world_cell*64.0),vec2(12.9,78.2)))*43758.5));
		}
		else if(above<0.5) earth=mix(earth,earth*1.35+vec3(0.05,0.035,0.01),0.9);
		else if(sides<0.5) earth*=0.78;
		COLOR=vec4(earth,1.0)*paint_tint;
	} else {
		COLOR=vec4(0.0,0.0,0.0,0.22*soil_at(cell-vec2(0.0,k*0.8),mask))*paint_tint;
	}
}
