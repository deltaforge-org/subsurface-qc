# One file of each format

A small file of each of the 23 formats QC reads, to try it on before any
delivery of your own. From the root of this repository:

```sh
ssqc check examples/formats --status all
ssqc check examples/formats/segy --status all
ssqc check examples/formats --status all --format json --output findings.json
```

Each file is checked as the format its content is, by the built-in rule
library. Most formats' packs are still in development, and `--status all` runs
them beside the active ones; without it a check runs the active rules only.
What each file comes to with `--status all` and the library this release
embeds is in [`../expected/formats.json`](../expected/formats.json): its
verdict, and every rule that did not pass.

| Folder | File | What it is | Verdict |
| --- | --- | --- | --- |
| `ags4` | `2026-06-16_wtg_campaign_b.ags` | AGS4 ground investigation data of a wind farm site | warnings: a value is not listed in its `ABBR` group |
| `bingrid` | `2026-07-20_hild_west_3d_processing.p611` | IOGP P6/11 bin grid of a 3D survey | valid |
| `dlis` | `NH-21_run2.dlis` | DLIS wireline log pass | valid |
| `eclipse` | `2026-03-11_HM12.INIT` | ECLIPSE INIT file of a simulation run | valid; the grid and summary rules do not apply to an INIT file |
| `eclipsedeck` | `nordland_sector.DATA` | ECLIPSE input deck, its include files written in place so it stands alone | valid |
| `geotiff` | `2026-03-12_dem_n01e01.tif` | GeoTIFF elevation tile | valid |
| `grdecl` | `fault_block.grdecl` | GRDECL corner-point grid of a fault block | valid |
| `irap` | `base_reservoir.irap` | Irap classic surface | valid |
| `las` | `P12-07_2003_v2_0.las` | LAS 2.0 well log | valid |
| `lis` | `2026-03-09_norddemo4_run2.lis` | LIS tape image of a logging run | valid |
| `p2nav` | `2026-08-04_hw26m_1002.p211` | IOGP P2/11 raw positioning | valid |
| `resqml` | `skarvtind_sector.epc` | RESQML package, with its arrays in `skarvtind_sector.h5` beside it | valid |
| `rmswell` | `T-1.rmswell` | RMS well file | valid |
| `roff` | `2026-04-04_top_reservoir.roffasc` | ROFF file, ASCII | valid |
| `segd` | `2026-03-12_fr_1044.segd` | SEG-D field record | valid |
| `segy` | `HX-07_ieee32.sgy` | SEG-Y with IEEE float samples | valid; an info finding: its binary header declares no measurement system |
| `sgz` | `isbre_near.sgz` | SGZ, ZFP-compressed seismic | valid |
| `shapefile` | `licences.shp` | Shapefile of licence outlines, with its `.shx`, `.dbf` and `.prj` | valid |
| `ukooa` | `demo_survey.p190` | UKOOA P1/90 navigation | valid |
| `vds` | `hild_west_vint_zip.vds` | VDS volume, zip-compressed | valid |
| `witsml` | `2026-06-03_C-9_mechanics.xml` | WITSML log | valid |
| `zgy` | `2026-09-01_hild_west_fullstack_int16.zgy` | ZGY seismic volume, 16-bit samples | valid |
| `zmap` | `top_reservoir.zmap` | ZMAP+ grid | valid |

The `.h5`, `.shx` and `.dbf` files are read with the file they belong to, and
a check lists them as skipped.

Every file here was written for the DeltaForge demos, by generators that follow
the published standards; none is third-party data. Names of real places and
fields are labels only: no value in these files was measured.
