// Align blocks to the host's native game pixels across zoom and aspect ratios.
extern highp vec2 gameSize;
extern highp vec2 origin;
extern highp float blockSize;
vec4 effect(vec4 tint, Image background, vec2 uv, vec2 screen) {
    highp vec2 cell=floor(uv*gameSize);
    highp vec2 first=origin+floor((cell-origin)/blockSize)*blockSize;
    return Texel(background,(max(first,vec2(0.))+.5)/gameSize)*tint;
}
