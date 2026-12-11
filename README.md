# Aether Shells

Interactive GPU (**WebGL2 `RGBA32F`**) continuum simulations of curved **2D arc** and **3D spherical-cap shell** formations embedded in a dense, nematically aligned vibrating medium with **responsive edges**.

Built as an evolution of the Shadertoy studies [*Vibrations NA + Responsive Edges*](https://shadertoy.com/view/fXySRz) (2D triangles) and [*3D Cones + Vibrations NA + RE*](https://shadertoy.com/view/NXVXzh) (3D cones).

> **Live Demo (GitHub Pages):** Run the apps directly in your browser:
> - **3D Aether Shells (main app):** [virtualorganics.github.io/Aether-Shells/](https://virtualorganics.github.io/Aether-Shells/)
> - **2D Arc Formations:** [virtualorganics.github.io/Aether-Shells/arcs-2d.html](https://virtualorganics.github.io/Aether-Shells/arcs-2d.html)
>
> *(Requires a browser with WebGL2 and `EXT_color_buffer_float` support.)*

---

## What Is Modelled

Rather than imposing fixed solid collision walls, the shells and arcs are **made of the same continuum medium**:

- **Discrete-velocity kinetic medium:**
  - **3D (`index.html`):** 50 weighted spatial velocity directions (`C = 4`, octahedral quadrature exact to degree 11) with conservative minmod-limited linear upwind transport, a 3×3 traceless nematic alignment tensor $\mathbf{Q} = \langle\mathbf{e}\mathbf{e}^T\rangle - \tfrac{1}{3}\mathbf{I}$, and momentum-preserving exponential-tilting Newton fits.
  - **2D (`arcs-2d.html`):** 24 planar directions with doubled-angle nematic order $\mathbf{Q}$ across two side-by-side periodic worlds.
- **Responsive edges:** Edge coherence $w \in [0,1]$ tracks whether upwind arriving vibrations agree with local directional order. Compatible dense arrivals reinforce $w$ (sharpening alignment and shear rigidity); conflicting arrivals and shear disrupt $w$ (relaxing stored stress and loosening boundaries).
- **Sharp shell transport & material tuning (3D):** Clamped MacCormack advection for $\phi$, $w$, and elastic stress $\mathbf{s}$; tunable outer BGK collision rate $\omega_{\text{out}}$ (lower outer viscosity), internal bulk stiffness $K_{\text{bulk}}$ (acoustic reflection impedance with $c_{s,\text{in}} < C$), **Cohesion** vs. **Wear & Tear**, a **Face-Blind Growth / Crumble** interface migration pass (Allen–Cahn / Barkley-style curvature tension competing with local pressure excess $\rho - \rho_{\text{ref}}$ and edge coherence $w - \bar{w}$, with optional mass balance and nematic rim guard), live GPU-reduced **Center-of-Mass / Dome-axis / Volume / Gyration Radius** telemetry, and clean wave probes (**Wave 1A Push** and zero-net-momentum **Standing 1B**).

---

## Included Formations

### 3D Shells (`index.html`)
1. **Circle Ring** — `6–20` hollow spherical-cap shells arranged around a ring with adjustable radius, cap depth, shell size, and four twist modes: *Progressive radial*, *Helical cant (around tangent spine)*, *Uniform radial*, and *Progressive in-plane*.
2. **Trefoil / Spiral Knot** — Up to `32` shells spaced evenly by true 3D arc length along closed $(p, q)$ torus knots — **Trefoil Knot (2, 3)**, **Spiral Torus (1, 1)**, **Double/Triple Spiral**, and **Cinquefoil (2, 5)** — with every shell opening forward along the knot's 3D tangent.
3. **2-Shell Funnel** — A zoomed-in non-parallel pair of 3D shells forming a curved converging channel with adjustable funnel angle, relative twist, and throat gap.
4. **Single Shell** — One isolated 3D spherical-cap shell centered at the origin with adjustable radius, wall thickness, cap depth, and tilt/orientation presets (`Dome ↑`, `Mouth ←`, `Mouth →`, `Bowl ↑`) for testing single-shell self-organization and concave vs. convex wave interaction.

### 3D Visualization Modes
- **Density / Pressure** (relative to local reference $\rho_{\text{ref}} = 1 + (\rho_{\text{shell}} - 1)\phi$, plus amber softened edges)
- **Flow Speed $|\mathbf{v}|$**
- **Flow Direction (3D hue + Z luminance)**
- **Axial Pumping ($v_z$)**
- **Vorticity & Helicity ($\nabla \times \mathbf{v}$ and $\mathbf{v}\cdot(\nabla\times\mathbf{v})$)**
- **Nematic Order ($S$)**
- **Elastic Stress & Edge Coherence ($w$)**

Supports volumetric raymarching, orbit/zoom camera, optional `XY` / `XZ` / `YZ` cross-section slices with projected velocity arrows & alignment bars, **Section 2D** mode, and a `t = 0` reference outline overlay.

### 2D Arc Formations (`arcs-2d.html` + `shadertoy/2d-arcs/`)
- Side-by-side non-parallel **Arc Pair Funnel** and **14-Arc Full Circle** formations with interactive click-and-drag momentum-only probing.
- Ready-to-use Shadertoy tabs (`Common.glsl`, `BufferA–D.glsl`, `Image.glsl`) and full Shadertoy JSON export in [`shadertoy/2d-arcs/`](./shadertoy/2d-arcs/).

---

## Running Locally

Because everything is self-contained HTML + WebGL2 shaders, serve the folder with any static HTTP server:

```bash
python3 -m http.server 8000
```

Then open `http://localhost:8000/` (3D Shells) or `http://localhost:8000/arcs-2d.html` (2D Arcs).
