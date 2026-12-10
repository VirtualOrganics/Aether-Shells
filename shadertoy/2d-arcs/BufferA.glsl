// Buffer A: Structure (phi), traceless elastic stress (sy, sz), edge coherence (w).
// iChannel0: Buffer D (previous); iChannel1: Buffer A (previous).
#define uF iChannel0

vec4 state(ivec2 p)  { return readIndex(iChannel1, cellIndex(p)); }
vec4 moment(ivec2 p) { return readIndex(iChannel0, cellIndex(p) * 8 + 6); }

void initialStructure(out vec4 o, vec2 pos) {
    float phi; vec2 qAxis;
    evaluateGeometry(panel, pos, phi, qAxis);
    float rho = 1.0 + (uDensity - 1.0) * phi;
    // Initial prestress balances the seeded nematic pressure anisotropy to leading order.
    o = vec4(phi, 8.0 * rho * 0.15 * qAxis, 1.0);
}

float edgeWeight(ivec2 p) {
    vec2 g = vec2(
        state(p + ivec2(1, 0)).x - state(p - ivec2(1, 0)).x,
        state(p + ivec2(0, 1)).x - state(p - ivec2(0, 1)).x
    ) / (2.0 * H);
    return clamp(2.0 * H * length(g), 0.0, 1.0);
}

vec4 interpolated(vec2 x) {
    ivec2 p = ivec2(floor(x));
    vec2  t = fract(x);
    return mix(
        mix(state(p), state(p + ivec2(1, 0)), t.x),
        mix(state(p + ivec2(0, 1)), state(p + ivec2(1, 1)), t.x),
        t.y
    );
}

void mainImage(out vec4 o, vec2 frag) {
    configure(ivec2(iResolution.xy));
    sourceMode = 0;
    int storage = int(frag.x) + int(frag.y) * int(iResolution.x);
    if (!live || storage >= NUM_PANELS * NX * NY) { o = vec4(0.0); return; }

    ivec2 p = decodeCell(storage);
    if (iFrame == 0) {
        initialStructure(o, (vec2(p) + 0.5) * H);
        return;
    }

    vec4 m = moment(p);
    vec4 s = interpolated(vec2(p) - DT * m.yz / H);
    vec2 dx = (moment(p + ivec2(1, 0)).yz - moment(p - ivec2(1, 0)).yz) / (2.0 * H);
    vec2 dy = (moment(p + ivec2(0, 1)).yz - moment(p - ivec2(0, 1)).yz) / (2.0 * H);

    float phi       = clamp(s.x, 0.0, 1.0);
    float spin      = 0.5 * (dx.y - dy.x);
    float edge      = edgeWeight(p);
    float coherence = clamp(s.w, 0.0, 1.0);

    if (uEdge > 0.5) {
        float rho; vec2 mean, axis;
        moments(uF, p, rho, mean, axis);

        // Directional influx from upwind neighbours, using the same transport stencil.
        float incoming = 0.0;
        vec2  incomingQ = vec2(0.0);
        for (int k = 0; k < 6; k++) {
            vec4 fxm = pop(uF, p - ivec2(1, 0), k);
            vec4 fxp = pop(uF, p + ivec2(1, 0), k);
            vec4 fym = pop(uF, p - ivec2(0, 1), k);
            vec4 fyp = pop(uF, p + ivec2(0, 1), k);
            for (int j = 0; j < 4; j++) {
                int  n = 4 * k + j;
                vec2 e = E[n];
                float fx = e.x > 0.0 ? fxm[j] : (e.x < 0.0 ? fxp[j] : 0.0);
                float fy = e.y > 0.0 ? fym[j] : (e.y < 0.0 ? fyp[j] : 0.0);
                float fIn = abs(e.x) * fx + abs(e.y) * fy;
                incoming  += fIn;
                incomingQ += fIn * Q[n];
            }
        }
        incomingQ /= max(incoming, 1e-8);

        float agreement   = clamp(dot(incomingQ, axis) / (max(length(axis), 0.03) * 0.15), 0.0, 1.0);
        float packed      = clamp((rho - 1.0) / max(uDensity - 1.0, 0.1), 0.0, 1.0);
        float compression = max(0.0, -dx.x - dy.y);
        float shear       = length(vec2(dx.x - dy.y, dx.y + dy.x));

        float reinforce   = 2.0 * packed * agreement * (1.0 + compression);
        float disrupt     = 2.0 * (1.0 - agreement) * (1.0 + compression) + shear;
        float rate        = reinforce + disrupt;
        float equilibrium = reinforce / max(rate, 1e-8);
        coherence = mix(coherence, equilibrium, 1.0 - exp(-DT * edge * rate));
    }

    float rigidity = uEdge > 0.5 ? mix(1.0, coherence, edge) : 1.0;
    vec2  trial    = s.yz + DT * (uG * phi * rigidity * vec2(dx.x - dy.y, dy.x + dx.y)
                                  + 2.0 * spin * vec2(-s.z, s.y));
    if (uEdge > 0.5) trial *= exp(-DT * 3.0 * edge * (1.0 - coherence));

    // Yielding relaxes excess stress and weakens structure continuously.
    float magnitude = length(trial);
    float excess    = max(0.0, magnitude - uYield);
    float fraction  = 1.0 - exp(-DT * 7.0 * excess / max(uYield, 0.1));
    trial *= 1.0 - fraction;
    float damage = DT * 0.10 * excess * phi;
    phi = max(0.0, phi - damage);

    o = vec4(phi, trial, coherence);
}
