# Contributing

## Dependencies (`.scad-libs/`)
- Shared libraries are **not** committed here; they come from
  [Zaephor/openscad-libs](https://github.com/zaephor/openscad-libs), pinned by
  [scad.toml](scad.toml) / [scad.lock](scad.lock).
- After cloning (and whenever `scad.toml` changed upstream of you), run:
  `scripts/materialize --locked`.
- To bump or add a library: edit `scad.toml`, run `scripts/materialize`
  (online), commit the refreshed `scad.lock` with your change.
- To develop against a local checkout, create a (gitignored)
  `scad.local.toml` override — never commit it. Details and field-by-field
  formats: [docs/DEPENDENCIES.md](docs/DEPENDENCIES.md).

## Projects (`projects/<name>/`)
- Required: `README.md` (embeds >=1 image from `renders/`), `PRINTING.md`.
- Single-part: entry `<name>.scad`. Multipart: entry `assembly.scad` + `parts/`.
- Multipart `assembly.scad` MUST expose `explode = 0; // [0:0.01:1]` and one
  `show_<part> = true;` per part; each part offsets along its own vector scaled
  by `explode` (0 = assembled, 1 = exploded).
- Create with `make new-project NAME=<name> [MULTIPART=1]`.

## Before pushing
- `scripts/materialize --locked` — the store must match the committed lock.
- `make check` — conventions + compile must pass.
- Every `.scad` under `projects/` must open with
  `// SPDX-License-Identifier: CC-BY-NC-SA-4.0` on line 1; `make check`
  enforces it and the scaffolding templates already emit it.
- `make render P=<project>` — refresh renders (CI also regenerates on `main`).
- `make test` — tooling test suite.
- If you add or remove a project — or materially change a library dependency —
  update the top-level `README.md` Projects list in the same change. (The top
  README is the repo's index; keep it in sync so it doesn't drift.)

### Rendering locally without a GPU (dind)

`make render` uses OpenSCAD's GL preview and needs an X/GL stack; it segfaults in
GL-less sandboxes. To render there, use the dind sidecar:

    make render-dind P=<project>     # one project
    make render-dind-all             # every project

This runs the same pipeline inside a Docker container (OpenSCAD 2021.01 + xvfb +
software GL), matching CI output. Run `scripts/materialize` first — the dind
tar-pipe ships `.scad-libs/` into the container. CI (`render.yml`) renders
natively with its own xvfb and does not use this path.

## License and contributions

This repository is licensed under [CC BY-NC-SA
4.0](LICENSE); commercial use is retained by the author and available by
arrangement (see the top-level [README](README.md#license)).

By submitting a contribution — pull request, patch, or otherwise — you grant the
repository owner a perpetual, worldwide, irrevocable, royalty-free right to use,
modify, and relicense that contribution, **including under commercial terms**.
You keep your own copyright and may use your contribution however you like. This
grant exists so the commercial tier stays viable without having to track down
every past contributor.
