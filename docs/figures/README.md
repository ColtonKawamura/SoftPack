# The figures on the docs site

Every plot on the site is drawn by SoftPack itself, from data a SoftPack run produced. There
is no plotting library and no Python anywhere in this repository: `src/plot.jl` writes the
figure as SVG, with labels typeset from the same `$...$` spelling the pages use.

Each figure is three files:

| Piece | What it is |
|:---|:---|
| `runs/<name>.jl` | the run script: calls `pack()`, writes `data/<name>.csv`, prints the numbers the page quotes |
| `data/<name>.csv` | the measured data, committed, so a figure can be redrawn without a run |
| `fig_<name>.jl` | the figure script: reads the CSV, writes the SVG into `docs/src/` |

Redraw one figure from its committed data:

```bash
julia --project=. docs/figures/fig_steps_max.jl
```

Remeasure its data, then redraw it:

```bash
julia --project=. docs/figures/runs/steps_max.jl
julia --project=. docs/figures/fig_steps_max.jl
```

## The figures

| Figure | Page it is on | Run script | Data | Figure script |
|:---|:---|:---|:---|:---|
| `pack/options/steps-max.svg` | `pack/options/steps_max.md` | `runs/steps_max.jl` | `data/steps_max.csv` | `fig_steps_max.jl` |

The 3D renders, the posters and the movies are not plots: they come from `render_frame!` in
`src/movie.jl` (the movies from `pack(movie = Movie(...))`), and they carry no axes or text.
