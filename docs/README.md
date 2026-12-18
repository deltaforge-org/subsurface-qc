# DeltaForge Subsurface QC: reference

Everything a rule pack can say, and what QC does with it.

| Read | For |
| --- | --- |
| [How QC works](how-qc-works.md) | A run step by step; the formats QC reads, their headers and parts; outcomes, verdicts and the findings table |
| [Rule packs](rule-packs.md) | The pack file: every key of a pack and a rule, `when`, vocabularies, parameters, overrides, a pack in several files, how YAML is read |
| [Check kinds](check-kinds.md) | Every check kind and every argument it takes, with the arguments many share: header fields, columns and selectors, parts, `where`, lists of values |
| [Expressions](expressions.md) | The expression language of `assert`, `when`, `where` and `find_by`: what it reads, operators, functions, how values compare, every error |
| [Master data](master-data.md) | Datasets, lookups, `lookup_found`, `assert` against a row, lists from a dataset, keeping master data current |
| [The command line](command-line.md) | `ssqc` commands, options, the metadata of a file, the report and exit status |
| [The service](service.md) | `ssqc serve`: QC as an HTTP service reading Azure storage, its configuration, endpoints, rules snapshots and reloads, and running it on Azure Container Apps |
| [Python](python.md) | The `deltaforge-subsurface-qc` package: `check`, its results and `to_pandas()`, `metadata`, rule packs and formats from Python |
| [Node.js](node.md) | The `deltaforge-subsurface-qc` npm package: the `ssqc` command, `check` and its results, `metadata`, rule packs and formats from Node.js |

The rule library under [`rules/`](../rules) is written in the same YAML a
business writes its own packs in, and is the largest set of worked examples.
[`examples/`](../examples) holds a file of each format QC reads, with the
outcomes it comes to, and a made-up pack to start from, so `ssqc check
examples/formats --status all` shows QC at work before any file of your own. A
whole estate, master data and all, is
[deltaforge-org/subsurface-qc-estate](https://github.com/deltaforge-org/subsurface-qc-estate).

## The shortest pack

```yaml
pack: acme
formats: [las]
rules:
  - id: acme.curves.gamma_ray
    title: The log carries a gamma ray curve
    severity: error
    category: business
    dimension: completeness
    check: { kind: column_present, columns: [GR] }
```

```sh
ssqc check ./delivery --rules acme.yaml
```

## Writing a pack with an assistant

Give the assistant this folder (or [`llms.txt`](../llms.txt), which indexes it),
the rule library, and a sample of the files and the master data. Ask it to run
`ssqc rules check` on what it writes: every mistake is refused with the
rule, the argument or the place in an expression, and what to write instead, so
the assistant can correct its own pack before it is used on a delivery.

With DeltaForge's MCP server the assistant has all of this as tools, and works
as the author of the suite: the reference (`list_ssqc_docs`), the check kinds
(`ssqc_check_kinds`), the rule library (`ssqc_rule_library`) and the same
review as `rules check` (`ssqc_validate_rules`), given every file of the suite
as text at once. The assistant writes the files and says where each goes and
how to run it; it never opens your files or your master data. You save the
suite, run `ssqc rules check` on it (which also reads the master data), and
run `ssqc check` on a delivery.

## Writing a pack in VS Code

The [DeltaForge extension for VS Code](https://marketplace.visualstudio.com/items?itemName=delta-forge.delta-forge) is where rule packs are easiest
to write. A rule file (a YAML file that declares `pack:` at its left margin) is
helped as it is written, with no DeltaForge account or installation needed:

- the keys of a pack, a rule and a check, the words of each closed list
  (`severity`, `compare`, ...), the check kinds and their arguments, the column
  selectors, and an expression's references and functions are offered, and
  explained on hover;
- the built-in library is offered and explained too: its rule ids (what each
  checks, and the override that changes it), its parameters (each default, and
  the rules that read it), its groups and subgroups, and the versions of each
  format a rule's `versions` names;
- a key a pack, a rule or a check does not take, a key it must give, a word
  that is not one of its list, a check kind, a library name or a version that
  does not exist are marked where they are written, with the one most likely
  meant;
- the outline lists the pack's rules.

The extension also gives GitHub Copilot and Claude Code DeltaForge's MCP
server, so the assistant described above is at hand in the editor. What only
the engine can judge (a pattern, an expression, the master data) is held to it
by `ssqc rules check`, which the assistant's `ssqc_validate_rules` runs too.
