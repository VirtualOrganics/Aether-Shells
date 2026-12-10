// Buffer B: Upwind transport (slots 0..5) + stress/probe force fit (slot 6).
// iChannel0: Buffer D (previous); iChannel1: Buffer A (current).
#define uF iChannel0
#define uPulse (iFrame == PULSE_FRAME ? 1.0 : 0.0)

vec4 state(ivec2 p) { return readIndex(iChannel1, cellIndex(p)); }

vec4 transported(ivec2 p, int pack) {
    vec4 f = pop(uF, p, pack), change = vec4(0.0);
    for (int d = 0; d < 4; d++) {
        ivec2 offset = d == 0 ? ivec2(1, 0) : d == 1 ? ivec2(-1, 0) : d == 2 ? ivec2(0, 1) : ivec2(0, -1);
        vec4 n;
        for (int j = 0; j < 4; j++) n[j] = dot(vec2(offset), E[pack * 4 + j]);
        change -= max(n, vec4(0.0)) * f + min(n, vec4(0.0)) * pop(uF, p + offset, pack);
    }
    return max(f + DT * C / H * change, vec4(1e-12));
}

float advected[24];

vec3 stress(ivec2 p) {
    vec4  s = state(p);
    float binding = 8.0 * (uDensity - 1.0) * s.x;
    return vec3(binding + s.x * s.y, binding - s.x * s.y, s.x * s.z);
}

void weighted(vec2 beta, out vec2 mean, out vec3 cov, out float logZ) {
    float peak = -1e20;
    for (int k = 0; k < 24; k++) peak = max(peak, dot(beta, E[k]));
    float z = 0.0;
    mean = vec2(0.0);
    vec3 m2 = vec3(0.0);
    for (int k = 0; k < 24; k++) {
        vec2  e = E[k];
        float w = advected[k] * exp(dot(beta, e) - peak);
        z    += w;
        mean += w * e;
        m2   += w * vec3(e.x * e.x, e.y * e.y, e.x * e.y);
    }
    mean /= max(z, 1e-20);
    cov   = m2 / max(z, 1e-20) - vec3(mean.x * mean.x, mean.y * mean.y, mean.x * mean.y);
    logZ  = peak + log(max(z, 1e-20));
}

void mainImage(out vec4 o, vec2 frag) {
    configure(ivec2(iResolution.xy));
    sourceMode = 0;
    int storage = int(frag.x) + int(frag.y) * int(iResolution.x);
    if (!live || storage >= NUM_PANELS * NX * NY * 7) { o = vec4(0.0); return; }

    int   slot = storage % 7;
    ivec2 p    = decodeCell(storage / 7);
    if (iFrame == 0) {
        o = slot < 6 ? initialPop(p, slot) : vec4(0.0);
        return;
    }
    if (slot < 6) {
        o = transported(p, slot);
        return;
    }

    float rho = 0.0;
    vec2  mean = vec2(0.0);
    for (int k = 0; k < 6; k++) {
        vec4 f = transported(p, k);
        for (int j = 0; j < 4; j++) {
            advected[4 * k + j] = f[j];
            rho  += f[j];
            mean += f[j] * E[4 * k + j];
        }
    }
    mean /= max(rho, 1e-12);

    vec3 dx = (stress(p + ivec2(1, 0)) - stress(p - ivec2(1, 0))) / (2.0 * H);
    vec3 dy = (stress(p + ivec2(0, 1)) - stress(p - ivec2(0, 1))) / (2.0 * H);
    vec2 impulse = DT * vec2(dx.x + dy.z, dx.z + dy.y) / (C * max(rho, 1e-8));

    vec2 pos = (vec2(p) + 0.5) * H;
    // Optional single initial pulse (momentum-only, preserves mass).
    if (uPulse > 0.5) {
        if (panel == 0) {
            vec2 d = pos - vec2(17.5, 25.0);
            impulse += exp(-dot(d, d) / 14.0) * vec2(0.19, 0.11);
        } else {
            vec2 d = pos - vec2(7.0, 32.0);
            impulse += exp(-dot(d, d) / 14.0) * vec2(0.22, 0.0);
        }
    }

    // Optional interactive mouse drag probe (momentum-only, preserves mass).
    if (MOUSE_PROBE && iMouse.z > 0.0) {
        int mPanel, sPanel; vec2 mPos, sPos, tmpL; float tmpS, tmpW;
        screenToWorld(iMouse.xy, iResolution.xy, mPanel, mPos, tmpS, tmpL, tmpW);
        screenToWorld(iMouse.zw, iResolution.xy, sPanel, sPos, tmpS, tmpL, tmpW);
        if (mPanel == panel) {
            vec2 drag = mPos - sPos;
            float dragLen = length(drag);
            if (dragLen > 0.25) {
                vec2 d = pos - mPos;
                float strength = min(dragLen * 0.015, 0.08);
                impulse += exp(-dot(d, d) / 10.0) * (drag / dragLen) * strength;
            }
        }
    }

    vec2 target = mean + impulse;
    float tLen = length(target);
    if (tLen > 0.92) target *= 0.92 / tLen;

    vec2 beta = vec2(0.0), v;
    vec3 cov;
    float lz;
    weighted(beta, v, cov, lz);
    float err = length(v - target);

    for (int iteration = 0; iteration < 12; iteration++) {
        if (err < 2e-7) break;
        float det = cov.x * cov.y - cov.z * cov.z;
        if (det < 1e-12) break;
        vec2  r = v - target;
        vec2  change = vec2(cov.y * r.x - cov.z * r.y, cov.x * r.y - cov.z * r.x) / det;
        float stepScale = 1.0;
        bool  ok = false;
        for (int line = 0; line < 8; line++) {
            vec2 nv; vec3 nc; float nl;
            weighted(beta - stepScale * change, nv, nc, nl);
            float ne = length(nv - target);
            if (ne < err) {
                beta -= stepScale * change;
                v = nv; cov = nc; lz = nl; err = ne;
                ok = true;
                break;
            }
            stepScale *= 0.5;
        }
        if (!ok) break;
    }

    o = vec4(beta, lz - log(max(rho, 1e-12)), err);
}
