shader_type canvas_item;
uniform sampler2D region_ids : filter_nearest, repeat_disable;
uniform vec3 selected_id;
uniform vec3 arm_id;
uniform vec3 secondary_id;
uniform vec4 arm_color : source_color;
uniform vec4 secondary_color : source_color;
uniform vec4 select_color : source_color;
uniform bool has_selected;
uniform bool has_arm;
uniform bool has_secondary;
uniform float phase;
void fragment(){
    vec4 mask = texture(region_ids, UV);
    vec3 c = vec3(0.0);
    float opacity = 0.0;
    if(mask.a > 0.70){
        if(has_selected && distance(mask.rgb, selected_id) < 0.018){
            c=select_color.rgb;
            opacity=0.26;
        }
        if(has_arm && distance(mask.rgb, arm_id) < 0.018){
            c=arm_color.rgb;
            opacity=0.48+0.12*sin(phase*3.0);
        }
        if(has_secondary && distance(mask.rgb, secondary_id) < 0.018){
            c=secondary_color.rgb;
            opacity=0.56;
        }
    }
    if(opacity>0.0){
        vec2 dx=vec2(TEXTURE_PIXEL_SIZE.x*2.0,0.0);
        vec2 dy=vec2(0.0,TEXTURE_PIXEL_SIZE.y*2.0);
        float border=distance(mask.rgb,texture(region_ids,UV+dx).rgb)+distance(mask.rgb,texture(region_ids,UV-dx).rgb)+distance(mask.rgb,texture(region_ids,UV+dy).rgb)+distance(mask.rgb,texture(region_ids,UV-dy).rgb);
        opacity=border>.13 ? min(1.0,opacity+.39) : opacity*.58;
    }
    COLOR=vec4(c,opacity);
}
