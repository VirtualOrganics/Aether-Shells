// Vibrations NA + Responsive Edges — Arc Formations
// Left panel:  Non-parallel arc pair forming a converging curved funnel
// Right panel: Full circular formation of 14 curved vane arcs
//
// Green shows density near its local reference, blue below and red above.
// Dark arrows show collective movement; pale bars show alignment axes.
// Drag with the mouse on either panel to inject a momentum-only probe.
// Edit ALIGN_MODE, VIEW_MODE, FUNNEL_ANGLE_DEG, THROAT_GAP, RING_VANES in Common.
//
// iChannel0: Buffer D (current); iChannel1: Buffer A (current).

vec4 state(ivec2 p)  { return readIndex(iChannel1, cellIndex(p)); }
vec4 moment(ivec2 p) { return readIndex(iChannel0, cellIndex(p) * 8 + 6); }

vec4 sampleMom(vec2 p) {
    vec2  x = p / H - 0.5;
    ivec2 i = ivec2(floor(x));
    vec2  t = fract(x);
    return mix(
        mix(moment(i), moment(i + ivec2(1, 0)), t.x),
        mix(moment(i + ivec2(0, 1)), moment(i + ivec2(1, 1)), t.x),
        t.y
    );
}

vec4 sampleState(vec2 p) {
    vec2  x = p / H - 0.5;
    ivec2 i = ivec2(floor(x));
    vec2  t = fract(x);
    return mix(
        mix(state(i), state(i + ivec2(1, 0)), t.x),
        mix(state(i + ivec2(0, 1)), state(i + ivec2(1, 1)), t.x),
        t.y
    );
}

float seg(vec2 p, vec2 a, vec2 b) {
    vec2 d = b - a;
    return length(p - a - d * clamp(dot(p - a, d) / max(dot(d, d), 1e-9), 0.0, 1.0));
}

void mainImage(out vec4 o, vec2 frag) {
    configure(textureSize(iChannel0, 0));
    sourceMode = 0;

    vec2 p, localFrag; float scale, panelWidth;
    screenToWorld(frag, iResolution.xy, panel, p, scale, localFrag, panelWidth);
    float aa = 1.0 / scale;

    o = vec4(0.035, 0.065, 0.065, 1.0);
    if (any(lessThan(p, vec2(0.0))) || any(greaterThanEqual(p, WORLD))) return;

    vec4 m, s;
    if (live) {
        m = sampleMom(p);
        s = sampleState(p);
    } else {
        float seed; vec2 qSeed;
        evaluateGeometry(panel, p, seed, qSeed);
        m = vec4(1.0 + (uDensity - 1.0) * seed, 0.0, 0.0, 0.15 * seed);
        s = vec4(seed, 0.0, 0.0, 1.0);
    }

    vec3  colour = vec3(22.0, 151.0, 104.0) / 255.0;
    float excess = m.x - (1.0 + (uDensity - 1.0) * s.x);

    if (uView < 0.5) {
        colour = mix(
            colour,
            excess < 0.0 ? vec3(0.08, 0.30, 0.80) : vec3(0.92, 0.24, 0.13),
            clamp(abs(excess) * 2.5, 0.0, 1.0)
        );
        colour = mix(colour, vec3(0.69, 0.78, 0.64), 0.48 * s.x);
    } else if (uView < 1.5) {
        colour = mix(vec3(0.025, 0.14, 0.16), vec3(0.63, 0.76, 0.61), s.x);
    } else if (uView < 2.5) {
        colour = mix(vec3(0.025, 0.15, 0.17), vec3(0.94, 0.54, 0.18), clamp(length(s.yz) * s.x / 6.0, 0.0, 1.0));
    } else {
        vec3 cohCol = mix(vec3(0.88, 0.25, 0.22), vec3(0.24, 0.86, 0.68), s.w);
        colour = mix(vec3(0.03, 0.12, 0.14), cohCol, clamp(s.x * 1.3 + 0.12, 0.0, 1.0));
    }

    // Lattice overlays (alignment bars + collective velocity arrows)
    float cellStep = 1.4;
    vec2  anchor   = (floor(p / cellStep) + 0.5) * cellStep;
    vec2  local    = (p - anchor) / cellStep;
    float aaCell   = aa / cellStep;

    vec2 q;
    if (live) {
        q = readIndex(iChannel0, cellIndex(ivec2(anchor / H)) * 8 + 7).xy;
    } else {
        float seedA; vec2 qSeedA;
        evaluateGeometry(panel, anchor, seedA, qSeedA);
        q = 0.15 * seedA * qSeedA;
    }

    float order = length(q);
    if (uBars > 0.5 && order > 0.025) {
        float a = 0.5 * atan(q.y, q.x);
        vec2  d = 0.42 * min(order * 2.0, 1.0) * vec2(cos(a), sin(a));
        float l = seg(local, -d, d);
        colour = mix(colour, vec3(0.97, 0.98, 0.88), 1.0 - smoothstep(0.024, 0.024 + aaCell, l));
    }

    vec2  v     = live ? sampleMom(anchor).yz / C : vec2(0.0);
    float speed = length(v) * C;
    if (uArrows > 0.5 && speed > 0.012) {
        vec2  u    = normalize(v), w = vec2(-u.y, u.x);
        float len  = min(0.88, 2.6 * speed);
        vec2  tip  = 0.5 * len * u, tail = -tip;
        float h    = min(0.18, 0.32 * len);
        float d    = min(
            seg(local, tail, tip),
            min(seg(local, tip, tip - h * u + 0.5 * h * w), seg(local, tip, tip - h * u - 0.5 * h * w))
        );
        colour = mix(colour, vec3(0.018, 0.09, 0.085), 1.0 - smoothstep(0.021, 0.021 + aaCell, d));
    }

    if ((panel > 0 && localFrag.x < 1.0) || (panel < 1 && localFrag.x > panelWidth - 1.0)) {
        colour = vec3(0.28, 0.42, 0.35);
    }

    o = vec4(colour, 1.0);
}
