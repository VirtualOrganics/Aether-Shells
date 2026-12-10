// Buffer D: Force application, nematic alignment relaxation, cached display fields (8 slots/cell).
// iChannel0: Buffer B (current); iChannel1: Buffer C (current).

vec4 finalPop(ivec2 p, int pack) {
    if (iFrame == 0) return initialPop(p, pack);
    int  cell = cellIndex(p);
    vec4 fit  = readIndex(iChannel1, cell * 2);
    vec4 s    = readIndex(iChannel1, cell * 2 + 1);
    vec4 f    = pop(iChannel0, p, pack);
    vec4 target;
    for (int j = 0; j < 4; j++) {
        int k = 4 * pack + j;
        target[j] = s.x * exp(dot(fit.xy, E[k]) + dot(fit.zw, Q[k]) - s.y);
    }
    return mix(f, target, s.z);
}

void mainImage(out vec4 o, vec2 frag) {
    configure(ivec2(iResolution.xy));
    sourceMode = 1;
    int storage = int(frag.x) + int(frag.y) * int(iResolution.x);
    if (!live || storage >= NUM_PANELS * NX * NY * 8) { o = vec4(0.0); return; }

    int   slot = storage % 8;
    ivec2 p    = decodeCell(storage / 8);
    if (slot < 6) {
        o = finalPop(p, slot);
        return;
    }

    float rho = 0.0;
    vec2  mean = vec2(0.0), axis = vec2(0.0);
    for (int k = 0; k < 6; k++) {
        vec4 f = finalPop(p, k);
        for (int j = 0; j < 4; j++) {
            rho  += f[j];
            mean += f[j] * E[4 * k + j];
            axis += f[j] * Q[4 * k + j];
        }
    }
    mean /= max(rho, 1e-12);
    axis /= max(rho, 1e-12);
    o = slot == 6 ? vec4(rho, C * mean, length(axis)) : vec4(axis, 0.0, 0.0);
}
