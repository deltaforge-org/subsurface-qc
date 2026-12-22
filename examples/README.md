# Examples

Everything here runs from the root of this repository with the `ssqc` program
of a release, with nothing else to set up.

| Folder | What it shows | Try |
| --- | --- | --- |
| [`formats/`](formats) | One small file of each of the 23 formats QC reads | `ssqc check examples/formats --status all` |
| [`rules/`](rules) | A business's own pack: a header value from a list, a curve that must be there, a value range and a curve unit | `ssqc rules check examples/rules` |
| [`service/`](service) | The configuration and container image of `ssqc serve` | see [`docs/service.md`](../docs/service.md) |
| [`github/`](github) | The scheduled job that keeps a rules repository's master data up to date, so nobody who checks has to | see [Keeping master data current](../docs/master-data.md#keeping-master-data-current) |
| [`expected/`](expected) | What `formats/` comes to with the rule library this release embeds | compare with `--format json` |

Every name and value in these files is made up, or written for the DeltaForge
demos by generators that follow the published standards; none is third-party
data.

These examples are generic: none is any company's. A company's own rules,
registers and deliveries belong in a fork of this repository, kept apart from
everything generic; [deltaforge-org/subsurface-qc-estate](https://github.com/deltaforge-org/subsurface-qc-estate)
is one, of a made-up operator, with its master data, a delivery of five
formats and the service that checks it.
