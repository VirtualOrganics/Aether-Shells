// Vibrations NA + Responsive Edges — Arc Formations
// Adapted from "Vibrations NA + Responsive Edges" (fXySRz) by Chimel.
//
// Replaces the three triangles with two curved arc formations in independent
// periodic 64x64 worlds:
//   Panel 0 (left):  Non-parallel arc pair forming a converging curved funnel
//   Panel 1 (right): Full circular ring of 14 curved vane arcs (swirl funnels)
//
// Channels (identical to fXySRz):
//   Buffer A: iChannel0 = Buffer D, iChannel1 = Buffer A
//   Buffer B: iChannel0 = Buffer D, iChannel1 = Buffer A
//   Buffer C: iChannel0 = Buffer B, iChannel1 = Buffer A
//   Buffer D: iChannel0 = Buffer B, iChannel1 = Buffer C
//   Image:    iChannel0 = Buffer D, iChannel1 = Buffer A

// --- CONFIGURATION (edit here and restart) ---
const bool  ECONOMY          = false; // true: force 64x64 grid even in large viewports
const bool  RESPONSIVE_EDGE  = true;  // edge coherence responds to incoming order & shear
const bool  UNIFORM_MEDIUM   = false; // true: reference run with no seeded arcs
const int   PULSE_FRAME      = -1;    // set to 1 to inject a single momentum pulse after init
const int   ALIGN_MODE       = 0;     // 0: tangential (along arcs), 1: normal, 2: vertical
const int   VIEW_MODE        = 0;     // 0: density, 1: structure phi, 2: stress, 3: coherence
const bool  SHOW_ARROWS      = true;
const bool  SHOW_BARS        = true;
const bool  MOUSE_PROBE      = true;  // drag on either panel to inject momentum (no mass)

// --- ARC FORMATION GEOMETRY ---
const float FUNNEL_ANGLE_DEG = 42.0;  // Panel 0: relative rotation between the two arcs
const float THROAT_GAP       = 6.5;   // Panel 0: centerline gap at the narrow right throat
const int   RING_VANES       = 14;    // Panel 1: number of arcs around the full circle
const float RING_TILT_DEG    = 14.0;  // Panel 1: counterclockwise swirl tilt of each arc

// --- SIMULATION CONSTANTS ---
const int   NUM_PANELS = 2;
const float WORLD_SIZE = 64.0;
const float VIEW_SPAN  = 56.0;
const float PI         = 3.14159265359;
const float C          = 4.0;
const float DT         = 0.003;
const float uG         = 18.0;
const float uYield     = 8.0;
const float uDensity   = 2.0;
const float uAlignment = 2.0;
const float uEdge      = RESPONSIVE_EDGE ? 1.0 : 0.0;
const float uReference = UNIFORM_MEDIUM  ? 1.0 : 0.0;
const float uView      = float(VIEW_MODE);
const float uArrows    = SHOW_ARROWS ? 1.0 : 0.0;
const float uBars      = SHOW_BARS   ? 1.0 : 0.0;

int   panel      = 0;
int   sourceMode = 0;
int   NX         = 128;
int   NY         = 128;
float H          = 0.5;
vec2  WORLD      = vec2(WORLD_SIZE);
bool  live       = true;

// 3-tier automatic resolution scaling based on viewport buffer capacity:
//   Fine   (128x128, H=0.500): needs 262,144 texels (fits default 800x450 = 360,000)
//   Medium ( 96x 96, H=0.667): needs 147,456 texels (fits 640x360 = 230,400)
//   Coarse ( 64x 64, H=1.000): needs  65,536 texels (fits small previews)
void configure(ivec2 size) {
    int capacity = size.x * size.y;
    if (!ECONOMY && capacity >= NUM_PANELS * 128 * 128 * 8) {
        NX = 128; NY = 128;
    } else if (!ECONOMY && capacity >= NUM_PANELS * 96 * 96 * 8) {
        NX = 96; NY = 96;
    } else {
        NX = 64; NY = 64;
    }
    H     = WORLD_SIZE / float(NX);
    WORLD = vec2(WORLD_SIZE);
    live  = capacity >= NUM_PANELS * NX * NY * 8;
}

vec4 readIndex(sampler2D t, int n) {
    int width = textureSize(t, 0).x;
    return texelFetch(t, ivec2(n % width, n / width), 0);
}

ivec2 wrap(ivec2 p) {
    return ((p % ivec2(NX, NY)) + ivec2(NX, NY)) % ivec2(NX, NY);
}

int cellIndex(ivec2 p) {
    p = wrap(p);
    return panel * NX * NY + p.x + p.y * NX;
}

ivec2 decodeCell(int cell) {
    panel = cell / (NX * NY);
    cell %= NX * NY;
    return ivec2(cell % NX, cell / NX);
}

void screenToWorld(vec2 frag, vec2 res, out int outPanel, out vec2 outP, out float outScale, out vec2 outLocal, out float outPanelW) {
    outPanelW = res.x * 0.5;
    outPanel  = frag.x < outPanelW ? 0 : 1;
    outLocal  = vec2(frag.x - float(outPanel) * outPanelW, frag.y);
    outScale  = min(outPanelW / VIEW_SPAN, res.y / VIEW_SPAN);
    outP      = (outLocal - 0.5 * vec2(outPanelW, res.y)) / outScale + WORLD * 0.5;
}

const vec2 E[24] = vec2[24](
    vec2( 1.000000000000,  0.000000000000),
    vec2( 0.965925826289,  0.258819045103),
    vec2( 0.866025403784,  0.500000000000),
    vec2( 0.707106781187,  0.707106781187),
    vec2( 0.500000000000,  0.866025403784),
    vec2( 0.258819045103,  0.965925826289),
    vec2( 0.000000000000,  1.000000000000),
    vec2(-0.258819045103,  0.965925826289),
    vec2(-0.500000000000,  0.866025403784),
    vec2(-0.707106781187,  0.707106781187),
    vec2(-0.866025403784,  0.500000000000),
    vec2(-0.965925826289,  0.258819045103),
    vec2(-1.000000000000,  0.000000000000),
    vec2(-0.965925826289, -0.258819045103),
    vec2(-0.866025403784, -0.500000000000),
    vec2(-0.707106781187, -0.707106781187),
    vec2(-0.500000000000, -0.866025403784),
    vec2(-0.258819045103, -0.965925826289),
    vec2(-0.000000000000, -1.000000000000),
    vec2( 0.258819045103, -0.965925826289),
    vec2( 0.500000000000, -0.866025403784),
    vec2( 0.707106781187, -0.707106781187),
    vec2( 0.866025403784, -0.500000000000),
    vec2( 0.965925826289, -0.258819045103)
);

const vec2 Q[24] = vec2[24](
    vec2( 1.000000000000,  0.000000000000),
    vec2( 0.866025403784,  0.500000000000),
    vec2( 0.500000000000,  0.866025403784),
    vec2( 0.000000000000,  1.000000000000),
    vec2(-0.500000000000,  0.866025403784),
    vec2(-0.866025403784,  0.500000000000),
    vec2(-1.000000000000,  0.000000000000),
    vec2(-0.866025403784, -0.500000000000),
    vec2(-0.500000000000, -0.866025403784),
    vec2(-0.000000000000, -1.000000000000),
    vec2( 0.500000000000, -0.866025403784),
    vec2( 0.866025403784, -0.500000000000),
    vec2( 1.000000000000, -0.000000000000),
    vec2( 0.866025403784,  0.500000000000),
    vec2( 0.500000000000,  0.866025403784),
    vec2( 0.000000000000,  1.000000000000),
    vec2(-0.500000000000,  0.866025403784),
    vec2(-0.866025403784,  0.500000000000),
    vec2(-1.000000000000,  0.000000000000),
    vec2(-0.866025403784, -0.500000000000),
    vec2(-0.500000000000, -0.866025403784),
    vec2(-0.000000000000, -1.000000000000),
    vec2( 0.500000000000, -0.866025403784),
    vec2( 0.866025403784, -0.500000000000)
);

// D stores six population packs plus cached movement and alignment (8 slots/cell).
// B stores six transported packs plus ONE force fit per cell (7 slots/cell).
vec4 pop(sampler2D f, ivec2 p, int pack) {
    int cell = cellIndex(p);
    if (sourceMode == 0) return readIndex(f, cell * 8 + pack);
    vec4 a = readIndex(f, cell * 7 + pack), fit = readIndex(f, cell * 7 + 6);
    for (int j = 0; j < 4; j++) a[j] *= exp(dot(fit.xy, E[4 * pack + j]) - fit.z);
    return a;
}

// Exact rounded circular arc SDF + local tangent nematic vector qTan = (cos 2*tan, sin 2*tan).
float sdRoundedArc(vec2 p, vec2 center, float radius, float midAngle, float halfSpan, float halfThick, out vec2 qTan) {
    vec2 d = p - center;
    float ca = cos(midAngle), sa = sin(midAngle);
    float u =  d.x * ca + d.y * sa;
    float v = -d.x * sa + d.y * ca;
    float ang = atan(v, u);
    float radialAng = midAngle + clamp(ang, -halfSpan, halfSpan);
    qTan = vec2(-cos(2.0 * radialAng), -sin(2.0 * radialAng));

    float av = abs(v);
    vec2 sc = vec2(cos(halfSpan), sin(halfSpan));
    float centerDist = (abs(ang) < halfSpan)
        ? abs(length(d) - radius)
        : length(vec2(u, av) - radius * sc);
    return centerDist - halfThick;
}

void evaluateGeometry(int whichPanel, vec2 p, out float phi, out vec2 qAxis) {
    if (uReference > 0.5) {
        phi = 0.0;
        qAxis = vec2(-1.0, 0.0);
        return;
    }

    float bestD = 1e9;
    vec2  bestQ = vec2(-1.0, 0.0);
    float feather = 0.52;

    if (whichPanel == 0) {
        // Panel 0: Non-parallel arc pair forming a curved converging funnel
        float rArc      = 14.2;
        float halfSpan  = radians(46.0);
        float halfThick = 1.10;
        feather         = 0.55;

        float mid1      = radians(90.0);
        vec2  c1        = vec2(32.0, 29.8);
        vec2  rightTip1 = c1 + rArc * vec2(cos(mid1 - halfSpan), sin(mid1 - halfSpan));

        float mid2      = mid1 + radians(FUNNEL_ANGLE_DEG);
        vec2  rightTip2 = rightTip1 - vec2(0.0, THROAT_GAP);
        vec2  c2        = rightTip2 - rArc * vec2(cos(mid2 - halfSpan), sin(mid2 - halfSpan));

        vec2 leftTip1 = c1 + rArc * vec2(cos(mid1 + halfSpan), sin(mid1 + halfSpan));
        vec2 leftTip2 = c2 + rArc * vec2(cos(mid2 + halfSpan), sin(mid2 + halfSpan));
        vec2 bboxMin  = min(min(leftTip1, rightTip1), min(leftTip2, rightTip2));
        vec2 bboxMax  = max(max(c1 + vec2(0.0, rArc), rightTip1), max(leftTip2, rightTip2));
        vec2 shift    = vec2(32.0, 32.0) - 0.5 * (bboxMin + bboxMax);
        c1 += shift;
        c2 += shift;

        vec2 q1, q2;
        float d1 = sdRoundedArc(p, c1, rArc, mid1, halfSpan, halfThick, q1);
        float d2 = sdRoundedArc(p, c2, rArc, mid2, halfSpan, halfThick, q2);
        if (d1 < d2) { bestD = d1; bestQ = q1; }
        else         { bestD = d2; bestQ = q2; }
    } else {
        // Panel 1: Full circular formation of N curved vane arcs
        vec2  O         = vec2(32.0, 32.0);
        float rIn       = 10.6;
        float rOut      = 21.0;
        float halfSpan  = radians(49.0);
        float halfThick = 0.72;
        float tiltRad   = radians(RING_TILT_DEG);
        feather         = 0.46;

        float stepAng = 2.0 * PI / float(RING_VANES);
        for (int i = 0; i < RING_VANES; i++) {
            float a    = float(i) * stepAng + 0.14;
            vec2  pIn  = O + rIn  * vec2(cos(a), sin(a));
            vec2  pOut = O + rOut * vec2(cos(a + tiltRad), sin(a + tiltRad));
            vec2  ch   = pOut - pIn;
            float len  = length(ch);
            vec2  uDir = ch / len;
            vec2  nCCW = vec2(-uDir.y, uDir.x);

            float rArc     = (0.5 * len) / sin(halfSpan);
            float dCenter  = rArc * cos(halfSpan);
            vec2  center   = 0.5 * (pIn + pOut) + dCenter * nCCW;
            float midAngle = atan(-nCCW.y, -nCCW.x);

            vec2 qTmp;
            float di = sdRoundedArc(p, center, rArc, midAngle, halfSpan, halfThick, qTmp);
            if (di < bestD) { bestD = di; bestQ = qTmp; }
        }
    }

    phi = 1.0 - smoothstep(-feather, feather, bestD);
    if      (ALIGN_MODE == 0) qAxis =  bestQ;
    else if (ALIGN_MODE == 1) qAxis = -bestQ;
    else                      qAxis =  vec2(-1.0, 0.0);
}

void moments(sampler2D f, ivec2 p, out float rho, out vec2 mean, out vec2 axis) {
    rho = 0.0; mean = vec2(0.0); axis = vec2(0.0);
    for (int k = 0; k < 6; k++) {
        vec4 a = pop(f, p, k);
        for (int j = 0; j < 4; j++) {
            rho  += a[j];
            mean += a[j] * E[k * 4 + j];
            axis += a[j] * Q[k * 4 + j];
        }
    }
    mean /= max(rho, 1e-12);
    axis /= max(rho, 1e-12);
}

vec4 initialPop(ivec2 p, int pack) {
    float phi; vec2 qAxis;
    evaluateGeometry(panel, (vec2(p) + 0.5) * H, phi, qAxis);
    float rho = 1.0 + (uDensity - 1.0) * phi;
    vec4 o;
    for (int j = 0; j < 4; j++) {
        o[j] = rho * (1.0 + 2.0 * 0.15 * phi * dot(qAxis, Q[pack * 4 + j])) / 24.0;
    }
    return o;
}
