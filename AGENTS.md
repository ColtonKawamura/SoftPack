# SoftPack: agent instructions

Julia package that makes jammed packings of soft particles with `pack()`. Pre-release
(`0.1.0-DEV`).

At the start of a session, read `AGENTS.md`, `SPEC.md`, `ARCHITECTURE.md`, then the
section of `DECISIONS.md` you are about to touch. Report which of them is missing; do not
recreate one from guesswork. At the end, update `DECISIONS.md`, and `SPEC.md` or
`ARCHITECTURE.md` if they changed.

## Where things are

| You need | Read |
|---|---|
| What it does, how to call it | `README.md` |
| What `pack()` must do, and what it is not for | `SPEC.md` (a draft until the maintainer confirms it) |
| Which file owns what, how `pack()` flows, how to add a setting | `ARCHITECTURE.md` |
| Why a setting has its default, with sources | `DECISIONS.md`, one `§N` per topic |
| The same, with derivations | the wiki, `../SoftPack.wiki` (separate repo, one page per `§`, its own `AGENTS.md`) |
| User-facing pages for every option | `docs/src/` (Documenter site) |
| Notation | the wiki's `Notation` page |

- `DECISIONS.md` is about 110 KB. Read the section you are touching (`grep -n '^## '`),
  never the whole file.
- Decisions still open are marked `PROVISIONAL` in the source: `grep -rn PROVISIONAL src`.
- Section numbers (`§N`) appear in `src/` headers and in test names, so
  `grep -rn "§8" src test` finds everything a decision touches.
- There is no progress file. Task history lives on the maintainer's private task board,
  not in this repository.

## Commands

```bash
julia --project -e 'using Pkg; Pkg.test()'        # test suite (CI adds --threads=2)
julia --project=. benchmarks/factorial.jl all     # every legal combination of options
julia --project=. benchmarks/coverage.jl          # one run per setting
julia --project=docs docs/make.jl                 # build the docs site
julia --project=. docs/figures/fig_steps_number_max.jl    # redraw one docs figure from its CSV
julia --project=. docs/figures/runs/steps_number_max.jl   # remeasure that figure's data
julia docs/scripts/citations.jl                    # check the "Cited in" lists; --write rewrites them
```

## Rules

1. **Never commit to `main` without approval.** Work on a branch, then present the diff,
   the preview and the checks in the chat as the pull request. Push the branch to `main`
   only after Colton says *approved*. The wiki is the exception: it has no PR workflow and
   is pushed to `master` (see its `AGENTS.md`), after that change has reached `main`.
2. **Commit as** `Colton Kawamura <48538658+ColtonKawamura@users.noreply.github.com>`.
   Set it repo-locally; never use a machine or auto-generated identity.
3. **North American spelling everywhere**: code, identifiers, docstrings, docs, filenames,
   commit messages. color, neighbor, analyze, behavior, normalize, gray, toward. Verbatim
   quotations and published titles keep the source's spelling.
4. **A change in behavior changes `DECISIONS.md` in the same PR.** `read_design_revision()`
   hashes that file and every output file records it, so the document and the code must
   not drift.
5. **Every default has a reason**: a citation with the quoted sentence, or the words
   **SoftPack choice** with a one-sentence reason.
6. **Notation**: $\gamma$ is a dashpot coefficient (force per velocity), $r$ a damping rate,
   $\zeta$ a damping ratio, $\boldsymbol\Gamma = a\mathbf M + b\mathbf K$ the damping
   matrix. $c$ is a wave speed, never damping.
7. **Math in markdown** is `$...$` inline and `$$...$$` on its own lines, never inside a
   code block. Check that GitHub renders it.
8. **No task keys or private board references in any file of this repository.**
9. **Stage explicit paths.** The checkout may be shared with another session; never
   `git add -A`.
