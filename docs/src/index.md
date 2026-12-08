# SoftPack

SoftPack is a Julia package for generating jammed packings of soft particles for granular and soft-matter simulations.
The goal is one well-documented, reproducible place to make packings, so that packings used across studies are built the same way and described by the same metadata.

!!! warning "In development"
    SoftPack is in active development (`0.1.0-DEV`) and should not be used for production
    research yet. Calls, defaults and file formats may change without notice until the
    first stable release.

Status: the engine implements every setting of the design; the pages describe the interface.

```@raw html
<video autoplay loop muted playsinline poster="benchmarks/packing_poster.png" width="100%">
  <source src="benchmarks/packing.mp4" type="video/mp4">
  The poster frame shows the finished packing; the movie needs a browser that plays MP4.
</video>
```

*The default `pack()`: 256 frictionless Hookean disks, compressed from $\varphi = 0.25$ to
$P = 10^{-4}$, ending at $\varphi = 0.8387$ and $z = 4.016$.*

## Start here

SoftPack has two functions you call. Each page opens with every default written out and goes deeper only as far as you follow the links.

- [`pack()`](pack/index.md): create a packing. It starts from the call with every default, then lists every option, then each option's choices, then each choice's own settings.
- [`write_packing()`](write_packing/index.md): save a packing to disk. It starts from the call with every default, then each option.

## Packing studio

An in-development, invite-only app runs `pack()` on the server and draws the packing in the
browser: choose the particle count, dimension, friction, diameter ratio and seed, and it
returns the packing, its diagnostics and a CSV file. Nothing to install, and every result
records its seed and the commit that made it.

[Open the packing studio](https://softpack-874ien.console.engicloud.ai) — access is by
invitation while the app is in development.

![The packing studio showing a 256-disk packing, its form and its diagnostics](assets/engicloud/packing-studio-2d.png)

*The 2D view: the default 256 disks at $\varphi = 0.8387$ and $z = 4.016$, with the run
trace and a CSV download.*

![The packing studio showing 256 spheres in a rotatable 3D view](assets/engicloud/packing-studio-3d.png)

*The 3D view: 256 Hookean spheres drawn as a rotatable projection.*

## Benchmarks

- [Benchmarks](benchmarks/index.md): how SoftPack compares with the jamming and friction literature, with figures, tables and a packing movie.

## Reference

- [Naming rules](reference/naming.md): how keywords and types are named.
- [Units and length unit](reference/units.md): the units every page uses.
- [Theory pages](reference/theory.md): models, derivations and worked numbers behind the defaults.
- [Notation](reference/notation.md): every symbol, its meaning, and its units under each contact law.
- [References](reference/references.md): the full citation list, with the pages that use each source.

## Roadmap

- [Roadmap](roadmap.md): planned particle shapes (cylinders, user-defined shapes) and what the design keeps open for them.

## Conventions

- **Notation** follows [Notation](reference/notation.md): $\gamma$ is a dashpot coefficient (force per velocity), rates are $r$ and $a$, and $c$ is never damping.
- **Equations** are LaTeX: inline `$...$`, display `$$...$$`.
- **Sources** are cited by key, for example [Somfai2005], with the full citation at the bottom of the pages that carry a reference list; the complete list is on the [References](reference/references.md) page.
- **Quotes** are copied verbatim from the sources' full texts and keep the sources' own symbols.
- **SoftPack choice** marks a decision with no literature source, and **SoftPack note** marks our own derivation, estimate or unit conversion.

## Where these pages live

The pages are Markdown files in `docs/src/` of the [SoftPack repository](https://github.com/ColtonKawamura/SoftPack), and this site is built from them with Documenter.jl.
The [design document](https://github.com/ColtonKawamura/SoftPack/blob/main/DECISIONS.md) states each decision with its reasons and sources.
