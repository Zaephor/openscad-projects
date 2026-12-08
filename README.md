# openscad-projects

Printable, parametric **OpenSCAD projects**. The shared libraries they import
live in [Zaephor/openscad-libs](https://github.com/zaephor/openscad-libs) and
are pinned here via `scad.toml` / `scad.lock`, materialized into `.scad-libs/`
by `scripts/materialize` (see [docs/DEPENDENCIES.md](docs/DEPENDENCIES.md)).

## Quick start

```bash
scripts/materialize --locked   # fill .scad-libs/ from scad.lock (CI mode)
make help                      # list all targets
make run P=<project>           # open a project in OpenSCAD (OPENSCADPATH preset)
make render P=<project>        # regenerate a project's render
make new-project NAME=bar [MULTIPART=1]
make check                     # lint conventions + compile-check all .scad
make test                      # tooling test suite
make list                      # list projects
```

`scripts/openscad.sh` points `OPENSCADPATH` at `.scad-libs/`, so projects
import the shared libraries by folder name, byte-identical to upstream:

```scad
use <fans/fans.scad>;
```

## Projects

None yet — the twelve ports land in their own tickets. Scaffold with
`make new-project NAME=<name> [MULTIPART=1]`; see [CONTRIBUTING.md](CONTRIBUTING.md).

## Shared libraries (via `.scad-libs/`)

Pinned in [scad.toml](scad.toml), resolved in [scad.lock](scad.lock):

- `connectors` — connector body/shell envelope dimensions for PC/SBC panel + slot connectors.
- `drives` — storage-drive mechanical envelopes.
- `fans` — PC fan frame sizes + mount hole geometry.
- `heatset` — brass heat-set insert data + geometry (M2–M6).
- `honeycomb` — self-supporting hex-hole vent cutter.
- `keystone` — keystone-jack snap footprint (opening/cutout/insert).
- `motherboards` — mini-ITX/microATX/ATX mounting reference.
- `pcie-bracket` — PCIe low-profile + full-height expansion-slot brackets.
- `rack-support` — rear-support plate + slide-in tongue/slot mating interface for rack10 device trays.
- `rack10` — 10-inch mini-rack reference (LabRax/DeskPi/TecMojo).
- `sbc` — SBC mechanical reference (Raspberry Pi B/Zero families + BPI-R4).

## License

Copyright (c) 2026 Zaephor.

Licensed under [Creative Commons Attribution-NonCommercial-ShareAlike 4.0
International](LICENSE) (`CC-BY-NC-SA-4.0`). You may use, modify, print, and
share this work for **non-commercial** purposes, with attribution, and any
derivative you share must carry the same license.

**Commercial use** — selling prints, bundling this work into a product, or any
other revenue-generating use — is **not** granted by the public license. It is
available separately: [open an
issue](https://github.com/Zaephor/openscad-projects/issues) to discuss terms.

**Dimensional data is not claimed.** The measured values in `RESEARCH.md` files
(upstream, in `openscad-libs`) and returned by data accessors (`rack10_u()`,
`keystone_pitch()`, and the rest) are facts about physical objects, not
creative expression. Reuse the numbers for any purpose, commercial included.
What the license covers is the expression around them: prose, organization,
provenance analysis, and all geometry code.

**Third-party sources.** External references are cited for provenance in the
upstream library repo (see its `docs/LIBRARY-AUTHORING.md`), which is a
convention independent of licensing. Where third-party *code* is ever
incorporated, its own license notice is preserved alongside it — for example
[spuder/10-Inch-Rack-OpenSCAD](https://github.com/spuder/10-Inch-Rack-OpenSCAD)
(MIT, © 2025 Spencer Owen).

See [CONTRIBUTING.md](CONTRIBUTING.md) for conventions.
