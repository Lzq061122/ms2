shader_type canvas_item;

// Translating material values into a restricted display palette preserves the
// shared plate's geometry and makes its small joint edges read like linework.
uniform vec4 shadow_ink : source_color = vec4(0.105,0.095,0.17,1.0);
uniform vec4 middle_ink : source_color = vec4(0.48,0.45,0.65,1.0);
uniform vec4 lit_ink : source_color = vec4(0.88,0.86,0.94,1.0);

float value_at(sampler2D source_tex, vec2 p){
    vec4 s=texture(source_tex,p);
    return dot(s.rgb,vec3(.24,.59,.17))*s.a;
}
void fragment(){
    vec4 src=texture(TEXTURE,UV);
    float v=dot(src.rgb,vec3(.24,.59,.17));
    vec3 ramp=mix(shadow_ink.rgb,middle_ink.rgb,smoothstep(.06,.56,v));
    ramp=mix(ramp,lit_ink.rgb,smoothstep(.45,.94,v));
    vec2 dx=vec2(TEXTURE_PIXEL_SIZE.x*1.25,0.0);
    vec2 dy=vec2(0.0,TEXTURE_PIXEL_SIZE.y*1.25);
    float edge=abs(value_at(TEXTURE,UV+dx)-value_at(TEXTURE,UV-dx))+abs(value_at(TEXTURE,UV+dy)-value_at(TEXTURE,UV-dy));
    ramp+=min(edge*.43,.18)*vec3(.83,.81,1.);
    float chroma=max(src.g-src.r,0.0);
    ramp=mix(ramp,src.rgb,clamp(chroma*.95,.04,.35));
    COLOR=vec4(ramp,src.a);
}
