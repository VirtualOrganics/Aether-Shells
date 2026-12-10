// Buffer C: Nematic alignment equilibrium fit (2 slots/cell).
// iChannel0: Buffer B (current); iChannel1: Buffer A (current).
#define uF iChannel0

vec4 state(ivec2 p) { return readIndex(iChannel1, cellIndex(p)); }

void targetMoments(vec2 beta, vec2 axis, out vec2 mean, out vec3 covariance, out float logZ) {
    float peak = -1e30;
    for (int k = 0; k < 24; k++) peak = max(peak, dot(beta, E[k]) + dot(axis, Q[k]));
    float z = 0.0;
    mean = vec2(0.0);
    vec3 second = vec3(0.0);
    for (int k = 0; k < 24; k++) {
        float w = exp(dot(beta, E[k]) + dot(axis, Q[k]) - peak);
        z      += w;
        mean   += w * E[k];
        second += w * vec3(E[k].x * E[k].x, E[k].y * E[k].y, E[k].x * E[k].y);
    }
    mean      /= z;
    covariance = second / z - vec3(mean.x * mean.x, mean.y * mean.y, mean.x * mean.y);
    logZ       = peak + log(z);
}

void mainImage(out vec4 o, vec2 frag) {
    configure(ivec2(iResolution.xy));
    sourceMode = 1;
    int storage = int(frag.x) + int(frag.y) * int(iResolution.x);
    if (!live || storage >= NUM_PANELS * NX * NY * 2) { o = vec4(0.0); return; }

    int   page = storage % 2;
    ivec2 p    = decodeCell(storage / 2);

    float rho; vec2 j, axis;
    moments(uF, p, rho, j, axis);

    vec2 grad = vec2(
        state(p + ivec2(1, 0)).x - state(p - ivec2(1, 0)).x,
        state(p + ivec2(0, 1)).x - state(p - ivec2(0, 1)).x
    ) / (2.0 * H);
    float edge     = clamp(2.0 * H * length(grad), 0.0, 1.0);
    float strength = uAlignment + (uEdge > 0.5 ? edge * (2.0 * state(p).w - 1.0) : 0.0);
    axis *= strength;

    vec2  beta = 2.0 * j, mean;
    vec3  cov;
    float logZ;
    targetMoments(beta, axis, mean, cov, logZ);
    float error = length(mean - j);

    for (int iteration = 0; iteration < 12; iteration++) {
        if (error < 3e-7) break;
        float det = cov.x * cov.y - cov.z * cov.z;
        if (det < 1e-14) break;
        vec2  r = mean - j;
        vec2  change = vec2(cov.y * r.x - cov.z * r.y, cov.x * r.y - cov.z * r.x) / det;
        float stepScale = 1.0;
        bool  accepted = false;
        for (int line = 0; line < 8; line++) {
            vec2 nm; vec3 nc; float nl;
            targetMoments(beta - stepScale * change, axis, nm, nc, nl);
            float ne = length(nm - j);
            if (ne < error) {
                beta -= stepScale * change;
                mean = nm; cov = nc; logZ = nl; error = ne;
                accepted = true;
                break;
            }
            stepScale *= 0.5;
        }
        if (!accepted) break;
    }

    float fraction = error < 2e-6 ? 1.0 - exp(-DT * 8.0 * rho) : 0.0;
    o = page == 0 ? vec4(beta, axis) : vec4(rho, logZ, fraction, error);
}
