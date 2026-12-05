# Figures

*Up:* [Reference](naming.md)

Every plot in this documentation is drawn by SoftPack, from data a SoftPack run produced.
`SoftPack` carries its own SVG writer, so a figure needs no plotting library and no TeX: a
label is written the way the pages write math, `raw"$P\,d^{2-D}/k$"`, and the writer turns it
into typeset runs.

```julia
using SoftPack

packing = pack(particles_count = 128, seed = 1)
t = packing.trace

fig = figure(width = 760, height = 400)
ax = axis!(fig, 0.13, 0.16, 0.82, 0.76;
           xlim = (0, maximum(t.steps)), ylim = (1e-16, 1e2), yscale = :log,
           xlabel = raw"step", ylabel = raw"$\mathrm{max}\,|F_i|/\langle f_n\rangle$")
lines!(ax, t.steps, t.residual; color = :blue)
save(fig, "residual.svg")
```

## The run trace

Every run records its own history, whether or not a figure asks for it: `packing.trace`
holds `steps`, `pressure`, `fraction`, `residual`, `acceleration` and `energy`, one sample
every 20 steps, thinned to 4,000 rows by halving the interval when the buffer fills. It is
output, not run state: it is not written to a restart file and it does not change the
trajectory (see `DECISIONS.md` §11).

| Field | What it is |
|:---|:---|
| `steps` | the absolute step count of the sample |
| `pressure` | the contact pressure, $P\,d^{2-D}/k$ |
| `fraction` | the packing fraction $\varphi$ |
| `residual` | $\max_i \lvert F_i\rvert / \max(\langle f_n\rangle, f_\text{floor})$, the scale of the force criterion (§5) |
| `acceleration` | $\max_i \lvert F_i\rvert / m_i$, the Leiden test's quantity |
| `energy` | the mean kinetic energy per particle |

## The writer

| Call | What it draws |
|:---|:---|
| `figure(; width, height)` | an empty canvas, in px |
| `axis!(fig, left, bottom, width, height; xlim, ylim, xscale, yscale, xlabel, ylabel, title)` | a panel at fractions of the canvas: frame, ticks, labels |
| `lines!(ax, xs, ys; color, width, dash, label, marker)` | a polyline in data coordinates |
| `scatter!(ax, xs, ys; color, size, label)` | filled circles |
| `band!(ax; y0, y1, color, alpha)` | a shaded horizontal band, for a tolerance |
| `text!(ax, x, y, label; color, size, anchor)` | a typeset label at a data point |
| `legend!(ax)` | a box naming the series that carry a `label` |
| `save(fig, path)` | write the figure as SVG |

A log axis ticks at whole decades and a linear axis at 1-2-5 steps, and the label of a large
or small number is typeset as a power of ten, `$1.2\times10^{4}$`, never `1.2e4`.

## What a label may contain

- `$...$` delimits math; outside it a label is upright prose.
- Inside math a Latin letter is an italic variable, digits and punctuation are upright.
- `^` and `_` raise and shrink the next group: `$d^{2-D}$`, `$\varphi_c$`.
- `\alpha` … `\omega`, `\Gamma` … `\Omega` give the Greek letters; `\times`, `\cdot`, `\pm`,
  `\langle`, `\rangle`, `\to`, `\approx`, `\infty` and friends give the symbols.
- `\mathrm{target}` sets a word upright, `\mathtt{friction\_coefficient}` sets a code
  identifier in the mono face with an escaped underscore.
- `\,` is a thin space, `-` becomes a math minus.

The output is ASCII: every symbol is written as an XML entity, so no literal Unicode math
reaches a file.

## Where the figures on this site come from

Each one is three pieces under `docs/figures/`: a run script that writes its CSV, the CSV
itself, and a figure script that draws the SVG. `docs/figures/README.md` lists them and the
commands.

Three-dimensional renders and movies do not use this writer: they come from
`render_frame!` (see [Images and movies](rendering.md)).
