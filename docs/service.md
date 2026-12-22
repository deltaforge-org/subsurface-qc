# The QC service

`ssqc serve` runs the QC engine as an HTTP service for data pipelines. It
answers the two questions a pipeline has before it loads anything:

- **What can I process in this folder?** `POST /v1/folder` answers with a
  short list: the files that are ready, and those kept back with why.
- **Can I process this file?** `POST /v1/file` answers yes or no, with the
  details.

Each file has the same answer both ways. A file it answered for and unchanged
since is not checked again, so a folder of thousands of files is answered in
about the time it takes to list it. What a file holds has a method of its own,
`POST /v1/file/metadata`.

The service says whether a file is good enough, and nothing more: to load a
file, move it, and know which were loaded is the pipeline's. It never changes a
file, reads only under the storage roots its configuration names, and runs only
rules it validated when it loaded them.

A caller that wants every finding of a delivery in one answer, as the command
line gives them, asks for a check instead: `POST /v1/check` answers when it is
done, and `POST /v1/checks` at once with an id to ask again with
([Checks](#checks)).

```sh
SSQC_ROOTS=/mnt/deliveries SSQC_AUTH_TOKENS_ENV=QC_TOKENS ssqc serve
ssqc serve --config service.yaml
ssqc serve --config service.yaml --listen 127.0.0.1:9000
```

It is the same program as the command line, so the one binary of a release is
both. Every release also publishes it as a container image,
`ghcr.io/deltaforge-org/subsurface-qc:<version>` (and `:latest`), signed with
cosign (keyless), with provenance and an SBOM. The image runs
`serve --config /etc/subsurface-qc/service.yaml` unless given another command,
as a non-root user (uid 65532), and listens on 8080. That file sets nothing in
the published image: its settings are the variables a deployment sets, and an
image built on it may put a file of its own there.
[`examples/service/`](../examples/service) holds a configuration and an image
built on it with a business's rules.

```sh
# The command line, from the image, on a folder of this machine
docker run --rm -v "$PWD/delivery:/data" ghcr.io/deltaforge-org/subsurface-qc:<version> check /data
```

## Configuration

The service's settings are its environment variables, as a container platform
sets them: each key below is the variable `SSQC_` and the key in capitals
(`roots` is `SSQC_ROOTS`), and a key of `auth` or `rules_update` is one too,
its whole path so (`SSQC_AUTH_TOKENS_FILE`, `SSQC_RULES_UPDATE_RUN`). A
variable holds its key's value as YAML (or JSON) writes it: a text, a number,
`true` or `false`, a list `[a, b]`, or a mapping `{ run: [git, pull] }`. One
that is empty is not set.

```sh
SSQC_ROOTS='[abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/, /mnt/deliveries]'
SSQC_AUTH_TOKENS='${keyvault:acme-kv/qc-tokens}'
SSQC_RESULTS=abfss://qc-results@acmestorage.dfs.core.windows.net/
SSQC_REPOSITORIES='[{ url: https://github.com/acme/qc-rules, path: rules, app: { id: 123456, key: "${keyvault:acme-kv/qc-rules-app-key}" } }]'
SSQC_RULES_REFRESH_SECONDS=300
```

A secret is never a setting's value: a token, a GitHub App's private key and
the callers' tokens are named where they are kept, as a reference the service
reads when it needs it and holds in memory only. `${keyvault:<vault>/<name>}`
is read from Azure Key Vault with the service's managed identity, the identity
it reads storage with (workload identity on Kubernetes), never a person's
sign-in; the identity needs the Key Vault Secrets User role on the vault.
`${file:<path>}` reads a file a platform mounts, and `${env:<NAME>}` a variable
a platform sets from its own vault ([Secrets](command-line.md#secrets)).

The same settings may be written in one YAML (or JSON) file named with
`--config`, read as strictly as a rule pack. A variable wins over the file's
key, and a variable of a key of `auth` or `rules_update` sets that key within
the file's (a file's `auth: none` gives way to it). `--listen` wins over both.
A variable that begins `SSQC_` and is not a setting, a key the file does not
know, or a value of the wrong kind stops the service before it listens, and
says which. The variables the settings name for the tokens (`tokens_env`) and
for the update program (`rules_update.env`) are read as they say, whatever
their names. `SSQC_CONFIG` names a configuration of the command line
([`ssqc.yaml`](command-line.md#the-configuration-file)): the service never
reads one. The service's first line says where its settings came from.

```yaml
listen: 0.0.0.0:8080
rules: [/srv/qc/rules]
rules_update:
  run: [git, -C, /srv/qc/rules, pull, --ff-only]
  timeout: 120
roots:
  - abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/
  - /mnt/deliveries
auth:
  tokens_env: QC_TOKENS
max_runs: 2
results: abfss://qc-results@acmestorage.dfs.core.windows.net/
rules_refresh_seconds: 300
```

| Key | Default | What it is |
| --- | --- | --- |
| `listen` | `0.0.0.0:8080` | The address and port it listens on. `--listen` takes its place |
| `rules` | none | Rule files, or folders of them, as `--rules` names them: one path or a list. None runs the built-in library alone; with `built_in: false` at least one is needed |
| `rules_update` | none | A program run before the rules are read again on a reload ([Rules](#rules)) |
| `roots` | (required) | The storage a check may read: local folders and Azure locations ([Storage](#storage)) |
| `repositories` | none | The rules repositories on GitHub or GitHub Enterprise Server, private or public, a list (or one alone), each read with a personal access token or a GitHub App: the same key as a desktop's ([The configuration file](command-line.md#the-configuration-file)); their folders are read in the order given, before the files of `rules` ([Rules](#rules)) |
| `auth` | (required) | Who may call it: `none`, or tokens named by `{ tokens: <secret reference> }`, `{ tokens_file: <path> }` or `{ tokens_env: <variable> }`, any of the three ([Who may call it](#who-may-call-it)) |
| `built_in` | `true` | Whether the built-in rule library runs beside the rules. `false` is `--no-built-in` |
| `max_runs` | `2` | How many checks run at once, from 1 to 1024; more wait their turn |
| `queue_seconds` | `30` | How long a check waits for its turn before it is refused with 503, from 0 to 3600 |
| `max_files` | `100000` | The most files one check takes; a location holding more is refused with 413 |
| `run_seconds` | `3600` | How long a check may take, from 1 to 86400; one that takes longer is answered with 504 |
| `jobs` | one per processor | How many files of one check are read at once, as `--jobs` |
| `results` | none | Where the service keeps the QC file and the metadata of each file, what it knows of each folder, and asynchronous checks: a local folder (made when it does not exist) or an Azure location every replica reaches ([What is kept](#what-is-kept)). Without it the questions about folders and files, and `POST /v1/checks`, are refused with 501 |
| `block_on` | `error` | The level of failure that keeps a file back: `warning`, `error` or `critical`. With `error`, errors and critical failures keep a file back, and warnings let it on and are listed. A question may name another |
| `metadata` | `true` | Whether the metadata of each file that is ready is kept beside its QC file, which reads the file once more. With `false` it is made when it is first asked for |
| `settle_seconds` | `0` | How many seconds a file is left alone after its last change before it is checked, from 0 to 86400, for folders whose files are still being written when they are first seen. Azure shows a file once it is written whole; a network folder may not |
| `max_queued` | `32` | How many asynchronous checks one replica holds waiting for their turn, from 1 to 100000; one more is refused with 503 |
| `drain_seconds` | `20` | How long a replica told to stop gives the requests and checks it holds to finish, from 0 to 3600, before it records the asynchronous ones as interrupted ([Stopping](#stopping)) |
| `rules_refresh_seconds` | 300 with `repositories`, else none | Every how many seconds the replica reloads its rules, and the master data beside them, of itself, from 10 to 86400, as `POST /v1/rules/reload` does; `0` for never ([Rules](#rules)) |

`rules_update` takes:

| Key | Default | What it is |
| --- | --- | --- |
| `run` | (required) | The program and its arguments: one text or a list |
| `directory` | the service's own | The folder it runs in |
| `env` | none | Names of environment variables passed to it, beside those every program needs to start (`PATH` and the system's own). Nothing else of the service's environment reaches it, so a token or a storage key does not |
| `timeout` | `300` | How many seconds it may take, from 1 to 86400 |

## Who may call it

Every request under `/v1` carries `Authorization: Bearer <token>`, with a token
the configuration gives:

- `tokens`: where the tokens are kept, as a secret reference: a secret of
  Azure Key Vault read with the service's managed identity
  (`${keyvault:acme-kv/qc-tokens}`), or a file; tokens with commas between
  them or one a line.
- `tokens_file`: a file of tokens, one a line; a line that begins with `#` is a
  comment.
- `tokens_env`: an environment variable of tokens with commas between them (a
  container platform's secret, set as a variable).

Any of them may be given together, and every token of each is taken. A token is at least 16
characters; a shorter one stops the service, as does a configuration that names
a file or variable giving no token. Tokens are compared in a time that does not
depend on where they differ. A request without a token it takes is answered 401
with `WWW-Authenticate: Bearer`.

`auth: none` takes any caller. It is for a service only a gateway reaches, one
that authenticates its callers itself (an API gateway, an internal ingress with
network rules). `/healthz` and `/readyz` never need a token, so a platform's
probes reach them.

## Storage

A root is a location a delivery may be under. A check names its delivery by
`location`, and the service reads it only when it is a root or below one;
anything else is refused with 403, and a location holding `..` with 400.

| A root | What it is |
| --- | --- |
| `/mnt/deliveries` | A local folder, such as a volume mounted into the container. It must exist when the service starts. A location is resolved to its real path, links followed, before it is held to the roots, so a link cannot lead out of one |
| `abfss://<container>@<account>.dfs.core.windows.net/<path>/` | Azure Data Lake Storage Gen2 (`abfs://` too) |
| `az://<container>/<path>/` | Azure Blob Storage, the account from `AZURE_STORAGE_ACCOUNT_NAME` |

A cloud location is compared with its scheme, container and account in lower
case and its path as written. A location that names a folder is listed for its
files (the folders below it too, unless the request says `"recurse": false`);
one that names a file is that file. Each file is read as the command line reads
it: its format from its content, the files no format is found for listed as
skipped, with why.

The service reads Azure storage with the identity it runs as, from its
environment. The first of these that is set is used:

| Set | The identity |
| --- | --- |
| `AZURE_STORAGE_TOKEN` | A bearer token |
| `AZURE_STORAGE_ACCOUNT_KEY` | The account's key |
| `AZURE_CLIENT_ID`, `AZURE_TENANT_ID` and `AZURE_FEDERATED_TOKEN_FILE` | Workload identity (as Kubernetes with Azure workload identity sets them) |
| `AZURE_CLIENT_ID`, `AZURE_CLIENT_SECRET` and `AZURE_TENANT_ID` | A service principal |
| `AZURE_STORAGE_SAS_KEY` | A shared access signature |
| `AZURE_USE_AZURE_CLI=true` | The signed-in Azure CLI (for trying it on a workstation) |
| none of these | The managed identity of where it runs: Container Apps and App Service give it through `IDENTITY_ENDPOINT` and `IDENTITY_HEADER`, a virtual machine through its instance metadata. For a user-assigned identity, set `AZURE_CLIENT_ID` to its client id |

A managed identity is the one to prefer: no secret to keep. The identity needs
the role **Storage Blob Data Reader** on the storage account, or on each
container a root is in; the service only lists and reads its roots.

`results`, when it is an Azure location, is reached the same way, with the same
identity, and is written as well as read: give the identity **Storage Blob Data
Contributor** on the container `results` is in, and keep that container apart
from the deliveries, so the service writes nowhere a delivery is. A local
`results` folder is outside the roots for the same reason.

## Rules

A desktop's `ssqc.yaml` names its rules with the same `repositories`, `rules`,
`rules_update` and `built_in` keys ([The configuration
file](command-line.md#the-configuration-file)), so the same rules repositories serve
both.

`repositories` reads the business's rules from private GitHub repositories with
no git in the image: at the start and on each reload (`POST /v1/rules/reload`,
or every `rules_refresh_seconds`, five minutes unless you say), the commit each one's branch is at is asked of
GitHub and downloaded when it is new. A GitHub App suits a service best: it
belongs to the organization, its key is kept in Key Vault, and each token it
gives lasts an hour and reads only the rules repository. Each repository of the
list names its own `token` or `app`: one may be read with a personal access
token and the next with another GitHub App, and their tokens are never shared.
The Azure template gives the app's identity one Key Vault (`keyVaultResourceId`):
keep every repository's secret there, or grant the identity Key Vault Secrets
User on the other vaults too. When GitHub cannot be
reached, the service reads the commit of each it brought last and says so in its
lines; with none brought yet of one of them, it does not start. Every answer names each
repository and the commit its rules were read at (`rules.repositories`). The service never reads a desktop's `ssqc.yaml`, nor writes one: only
its own settings, its `SSQC_` variables and the file `--config` names.

When it starts, the service reads its rule files and validates them as
`ssqc rules check` does: every file parses, every pack compiles beside
the built-in library for every format it is for, and every dataset a rule reads
is read. Rules that are not sound stop the service, with what is wrong.

What it serves is a snapshot: the packs as they were read, held in memory. A
change to a rule file is not served until a reload validates it. Each snapshot
is named by its **revision**, the SHA-256 of the packs it holds, and every
answer of a check names the revision that judged it, with when it was read, the
files it was read from and the commit of the built-in library.

`POST /v1/rules/reload` reads the rules again. When `rules_update` is given, its
program runs first (a `git pull` of a clone of the rules repository, a copy from
storage, whatever brings the folder up to date; QC itself never runs git). Then
the rules are read and validated, and served only when they are sound. A reload
that fails for any reason (the program failed, a pack is wrong, a dataset is
missing) leaves the last good rules serving, and says why. One reload runs at a
time; checks already running, and asynchronous checks already taken, run with
the rules served when they were taken. Rules read again unchanged are the same
snapshot: its revision and `loaded_at` stay, and the reload answers
`"changed": false`.

A reload reaches the replica that answers it, and no other. With
`rules_refresh_seconds`, every replica reloads of itself on that schedule (the
`rules_update` program, then the read and the validation), so a change merged
to the rules repository reaches every replica within that time with nothing to
call. A refresh that fails is written to the log, the last good rules keep
serving, and the next refresh tries again.

A deployment that bakes its rules into the container image needs no reload: a
new image is a new set of rules.

## Master data

Datasets are read as a check reads them ([Master data](master-data.md)): each
`file` beside the rule file that declares it. They come with the rules, from the
same repository, so a new version of a register reaches every replica as a
changed rule does: within five minutes, with nothing to call. The service never
runs a script; the repository's own job keeps the registers current ([Keeping
master data current](master-data.md#keeping-master-data-current)).

Rules whose master data is not there, or cannot be read, are never served: the
last good ones stay, and the log and the answer of a reload say which register it
is and where it belongs in the repository.

A register older than its `max_age` judges no new file. The files it would have
judged are in `retry`, with why, until it is current; a file judged before by the
same data keeps its answer.

`GET /v1/master-data` says what the rules served read, and the day each is from:

```json
{
  "rules": { "revision": "3f6c...e91a", "repositories": [{ "repository": "github.com/acme/qc-rules, folder rules, at main", "commit": "1a2b3c4d..." }] },
  "master_data": [
    {
      "name": "wells",
      "state": "current",
      "from": "2026-12-20T04:17:09Z",
      "checked_at": "2026-12-20T04:17:09Z",
      "changed_at": "2026-12-18T04:17:11Z",
      "max_age": "48h",
      "too_old": false,
      "rows": 1204,
      "pack": "acme",
      "sha256": "...",
      "in_repository": { "path": "rules/masters/wells.csv", "link": "https://github.com/acme/qc-rules/blob/1a2b3c4d.../rules/masters/wells.csv" }
    }
  ]
}
```

`from` is the day its data is from, `checked_at` when its source was last asked,
`changed_at` when it last changed, and `state` one of [What is there, and how
current](master-data.md#what-is-there-and-how-current), with `why` where there is
something to say.

`fetch` in the configuration (`SSQC_FETCH`) is of release 1.8 and before, when a
check could run the scripts. It is still taken, and does nothing.

## Endpoints

| Method and path | Token | What it does |
| --- | --- | --- |
| `GET /healthz` | no | `ok` while the process is up |
| `GET /readyz` | no | `{ "ready": true, "rules": {...} }`: it holds rules it validated (it does not listen before it does) |
| `GET /v1/version` | yes | The program's version, the built-in library's commit and the rules it serves |
| `GET /v1/formats` | yes | The formats QC reads: `[{ "format", "name", "extensions" }]`, as `ssqc formats` |
| `GET /v1/rules` | yes | The rules a check of one format runs, as `ssqc rules list` |
| `GET /v1/master-data` | yes | The master data the rules read, and the day each register is from ([Master data](#master-data)) |
| `POST /v1/folder` | yes | What can be processed in this folder |
| `POST /v1/file` | yes | Can this file be processed |
| `POST /v1/file/metadata` | yes | What this file holds |
| `GET /v1/answers/{id}` | yes | The answer to a question that took longer than its `wait` |
| `POST /v1/check` | yes | Check a delivery, answered when the check is done, with every finding |
| `POST /v1/checks` | yes | Check a delivery, answered at once with the check's id |
| `GET /v1/checks/{id}` | yes | Where that check is, and its findings once it is done |
| `POST /v1/rules/reload` | yes | Read the rules again, validate them, serve them |

## The questions of a pipeline

A body is a JSON object, sent with `Content-Type: application/json`, of at most
64 KiB; a key it does not take is refused with 422, with the key named. Only
`location` is required.

### What can be processed in this folder

```json
POST /v1/folder
{ "location": "abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/" }
```

```json
{
  "folder": "abfss://deliveries@acmestorage.dfs.core.windows.net/incoming",
  "verdict": "errors",
  "counts": { "ready": 418, "blocked": 2, "retry": 0, "ignored": 1 },
  "ready": [
    {
      "file": "abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/well_17.las",
      "version": "0x8DD20A1B2C3D4E5",
      "size": 48211,
      "verdict": "warnings",
      "warnings": 1,
      "qc_file": "abfss://qc-results@acmestorage.dfs.core.windows.net/files/incoming-1f2e3d4c/well_17.las.qc.json",
      "metadata_file": "abfss://qc-results@acmestorage.dfs.core.windows.net/files/incoming-1f2e3d4c/well_17.las.metadata.json"
    }
  ],
  "blocked": [
    {
      "file": "abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/well_02.las",
      "version": "0x8DD20A1B2C3D111",
      "size": 1044,
      "verdict": "errors",
      "failed": 1,
      "reasons": [
        { "test": "las.curve.index_unit", "title": "The index curve declares its unit", "level": "error", "expected": "a unit", "actual": "none" }
      ],
      "qc_file": "abfss://qc-results@acmestorage.dfs.core.windows.net/files/incoming-1f2e3d4c/well_02.las.qc.json"
    }
  ],
  "retry": [],
  "ignored": [ { "file": ".../readme.txt", "version": "0x8DD20A1B2C3D222", "size": 88, "why": "its content carries no signature of a format QC reads, and its name does not say one" } ],
  "more": false,
  "bookmark": "5d0c8f6e.421",
  "rules": "3f6c...e91a",
  "master_data": [
    { "name": "wells", "file": "...", "sha256": "...", "rows": 1204, "from": "2026-12-20T04:17:09Z", "checked_at": "2026-12-20T04:17:09Z", "changed_at": "2026-12-18T04:17:11Z" }
  ]
}
```

| Key | What it holds |
| --- | --- |
| `ready` | The files that can be processed |
| `blocked` | The files kept back, each with the first three tests that keep it back; all of them, with the places, are in its QC file |
| `retry` | The files that cannot be answered for yet, with why: one that changed while it was checked, was changed less than `settle_seconds` ago, could not be read, or is to be judged by master data older than it may be ([Master data](#master-data)). Ask again |
| `ignored` | The files of no format QC reads |
| `verdict` | The folder as a delivery: the verdict of its worst file judged (`valid`, `warnings`, `errors` or `invalid`), so one file with errors makes a delivery with errors; none when no file was judged |
| `counts` | How many of each are in the folder, whatever part of them the answer lists |
| `master_data` | The master data the rules for these files read, with the day each register is from |
| `more`, `bookmark` | Whether there are more files than the answer lists, and where to go on from ([Only what is new](#only-what-is-new)) |

An entry names the `version` of the file it is about (the storage's ETag, or
its size and time of last change), so a pipeline loads the file that was
checked and not one that replaced it since. `failed`, `warnings` and
`not_checked` are counts, left out when they are 0. An empty folder is answered
with empty lists.

### Only what is new

Give the `bookmark` of an answer back as `since`, and the next answer lists
only the files whose answer is new: files that arrived or changed, and files
that came out otherwise under new rules or new master data.

```json
{ "location": "abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/", "since": "5d0c8f6e.421" }
```

So a pipeline that runs every few minutes keeps the last bookmark, and loads
what is in `ready`. `retry` lists every such file each time. An answer lists at
most `limit` files (2,000 unless the question says, at most 10,000); with
`"more": true`, ask again with its bookmark. Without `since` the answer is of
the whole folder.

### Can this file be processed

```json
POST /v1/file
{ "location": "abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/well_17.las" }
```

```json
{
  "ready": true,
  "state": "ready",
  "file": "abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/well_17.las",
  "version": "0x8DD20A1B2C3D4E5",
  "size": 48211,
  "verdict": "warnings",
  "warnings": 1,
  "qc_file": "...",
  "metadata_file": "...",
  "qc": { "format": "1.0.0", "file": {}, "verdict": "warnings", "ready": true, "summary": {}, "run": {}, "tests": [] }
}
```

`ready` is the answer. `state` is `ready`, `blocked`, `retry` or `ignored`, as
the folder's lists are, and `qc` is the whole [QC file](qc-file.md): its
summary, and every test with its proof.

Some rules look beyond the file: the same log delivered twice, a mnemonic whose
unit differs between the logs of one well. So the file is checked with the
folder it is in beside it, and comes out the same as when the folder is asked
about. For a delivery of several folders, name the folder that holds them all
in `folder`.

### What this file holds

```json
POST /v1/file/metadata
{ "location": "abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/well_17.las" }
```

The answer is the file's [metadata](qc-file.md#the-metadata-file): the numbers to
check an import of it by, which a pipeline compares with what it loaded. They are
few, and in the format's own terms: for a log the curves, the rows, the depth
range, and the main curves with their least, greatest, mean and three values at
known depths. No rule runs. It takes `location`, `as` and `wait`.

### What a question takes

| Key | Default | What it is |
| --- | --- | --- |
| `location` | (required) | The folder, or the file, at or below a root |
| `folder` | the file's own | For a file: the folder whose files it is checked with |
| `recurse` | `true` | Whether the folders below are taken too |
| `since`, `limit` | none, 2,000 | For a folder: [Only what is new](#only-what-is-new) |
| `wait` | 45 | How many seconds to wait for the answer, from 0 to 230 ([A question that takes long](#a-question-that-takes-long)) |
| `force` | `false` | Whether the files are checked again though nothing changed |
| `block_on` | the service's | `warning`, `error` or `critical`: the level of failure that keeps a file back |
| `as`, `packs`, `groups`, `subgroups`, `tests`, `exclude`, `status`, `min_severity`, `parameters` | the service's | The choice of rules, as a check names them ([POST /v1/check](#post-v1check)) |

A question that names its own `block_on` or its own choice of rules is answered
apart from the others: it has its own QC files, and its own bookmark.

### A question that takes long

The first question about a folder checks every file of it, which may take
longer than a caller or a gateway waits. When the answer is not ready within
`wait` seconds it is 202, with `Location: /v1/answers/<id>` and `Retry-After`:

```json
{ "id": "5d0c8f6e-3b1a-4c2e-9f57-2a7d1e0b9c44", "state": "running", "url": "/v1/answers/5d0c8f6e-3b1a-4c2e-9f57-2a7d1e0b9c44" }
```

`GET` that address answers 202 until the answer is ready, and then the answer
itself, with the status and the body the question would have had. Any replica
answers it. Azure Data Factory's web activity, Logic Apps and Durable Functions
follow such an answer by themselves. What was checked is kept as the run goes
on, so a run that was stopped is taken up by the next question where it ended.

### What is checked again

A file answered for is not checked again, nor opened, while it and what judged
it are the same:

- **The file**: its path, size and last change, and on Azure its ETag, told from
  the folder's listing.
- **The rules**: the rules served, the library, and the choice of rules.
- **The master data** its rules read. Each register is read for every question,
  so a new version is seen as soon as the rules repository has it and can put
  right a file that failed for want of it.
- **The other files** its rules look at: a file of the same name or the same
  size, for the rules that find a file delivered twice; any file of the folder,
  for the rules that hold the logs of one well to each other.

When one of them changes, the files it can affect are checked again, and no
others. `force` checks again whatever.

### What is kept

In `results`, under `files/`, each file's last QC file, and its metadata once
it is ready, at the path the file has below its root:
`files/<root>/<path>.qc.json` and `files/<root>/<path>.metadata.json`. The
answers name them as `qc_file` and `metadata_file`. They stay when the pipeline
moves or deletes the file itself, so they can be stored with what was loaded:
see [The QC file in OSDU](qc-file.md#the-qc-file-in-osdu).

What is known of a folder is one document under `index/`. Deleting it makes the
next question check the whole folder. Replicas that answer about one folder at
the same time never lose each other's ([On several nodes](#on-several-nodes)).

### On several nodes

Every node of the service has the same base: the `results` location, and the
place the rules come from. What one node learned of a file, every other node
knows.

- **Any node answers any question.** Files asked about one at a time spread over
  the nodes, and none is checked twice. A folder question is run by the node
  that took it, so for a folder of very large files, ask about its files in
  parallel (`POST /v1/file`) and let the nodes share them.
- **Two nodes never lose each other's.** Each writes what it knows only over the
  version it read, and else reads again and adds to it.
- **All judge by the same rules.** Keep them in one place: your repositories
  (`repositories`), or the image every node runs. When a node finds that another
  judged a file by rules or master data it has not read yet, it reads them again
  before it answers, so no node undoes what a newer one said.

`results` must then be an Azure location. A local folder takes no conditional
write, so it is for a service of one node.

### In a pipeline

| | |
| --- | --- |
| **On a schedule** | Ask about the folder with the last bookmark, load each file of `ready`, tell someone of each of `blocked`, keep the new bookmark |
| **On each file that arrives** (a storage event) | Ask about the file, and load it when `ready` is `true` |
| **A file was put right** | Nothing to do: its version changed, so the next question checks it |
| **The rules or the master data changed** | Nothing to do: the files they affect are in the next answer. A file already loaded and now in `blocked` is the pipeline's to act on |

In Azure Data Factory, a web activity asks about the folder, and a ForEach runs
over `@activity('QC').output.ready`. An answer of a web activity is at most
4 MB, which 2,000 files are well within; a folder of more is read page by page
in an Until activity, with the bookmark in a variable.

```python
answer = call("POST", "/v1/folder", {"location": FOLDER, "since": last_bookmark})
for entry in answer["ready"]:
    load(entry["file"], entry["version"])
for entry in answer["blocked"]:
    tell(entry["file"], entry["reasons"])
last_bookmark = answer["bookmark"]
```

## Checks

### POST /v1/check

The body is a JSON object, sent with `Content-Type: application/json`, of at
most 64 KiB; a key it does not take is refused with 422, with the key named.

```json
{
  "location": "abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/2026-12-08/",
  "packs": ["acme"],
  "min_severity": "warning",
  "parameters": { "las.depth_tolerance": 0.01 },
  "outcomes": "fail"
}
```

| Key | Default | The command line's |
| --- | --- | --- |
| `location` | (required) | The paths of `check`: a file, or a folder, at or below a root |
| `as` | every format | `--as` |
| `recurse` | `true` | `--no-recurse` when `false` |
| `packs` | `all` | `--packs` |
| `groups` | the default set | `--group` |
| `subgroups` | the default set | `--subgroup` |
| `tests` | all | `--test` |
| `exclude` | none | `--exclude` |
| `status` | `active` | `--status` |
| `min_severity` | `info` | `--min-severity` |
| `parameters` | none | `--set`: a mapping of each parameter's full name to its value (a number, a text, a boolean or a list) |
| `outcomes` | `all` | `--outcomes` |
| `examples` | 5 | `--examples` |

`packs`, `groups`, `subgroups`, `tests`, `exclude`, `status` and
`outcomes` take a text with commas between names, or a list of names. Whether
the built-in library runs are the
configuration's, not a request's. A check reads every file of the location each
time.

The answer, with status 200 whatever the findings are:

```json
{
  "location": "abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/2026-12-08/",
  "rules": {
    "revision": "3f6c...e91a",
    "loaded_at": "2026-12-08T09:14:02.118+00:00",
    "files": ["/srv/qc/rules/acme/wells.yaml"],
    "library": "6370b98a7a323410baec041137072ad357a6099e"
  },
  "summary": {
    "files": 12, "invalid": 1, "with_errors": 2, "with_warnings": 3, "valid": 6,
    "findings": 840, "pass": 790, "fail": 31, "not_applicable": 19, "not_evaluated": 0,
    "failed_critical": 1, "failed_error": 9, "failed_warning": 21, "failed_info": 0,
    "line": "12 files (1 invalid, 2 with errors, 3 with warnings, 6 valid), 840 findings: 790 pass, 31 fail (1 critical, 9 error, 21 warning, 0 info), 19 not applicable, 0 not evaluated"
  },
  "findings": [ { "file_path": "...", "verdict": "invalid", "outcome": "fail", "rule_id": "acme.well.known", "...": "..." } ],
  "skipped": [ { "path": "...readme.txt", "why": "its content carries no signature of a format QC reads, and its name does not say one" } ],
  "datasets": [ { "name": "wells", "file": "/srv/qc/rules/acme/masters/wells.csv", "rows": 1204, "columns": 9, "bytes": 88211, "sha256": "...", "from": "2026-12-20T04:17:09Z", "checked_at": "2026-12-20T04:17:09Z", "changed_at": "2026-12-18T04:17:11Z", "too_old": false, "line": "..." } ],
  "errors": [],
  "seconds": 4.2
}
```

`findings` are the rows of the [findings table](how-qc-works.md#findings), each
an object of its columns, in the order the engine gives them: the worst file
first, and under each file what failed first. They are what
`ssqc check --format json` writes for the same delivery and rules.
`errors` names a file that could not be checked, with why; `datasets` names
every dataset the check read, with the SHA-256 of the file, so an answer says
exactly which version of the master data judged it.

Deciding what the findings mean (fail a pipeline, quarantine a delivery) is the
caller's, as `--fail-on` is the command line's: `summary.failed_error` and
`summary.failed_critical` say it in one look.

### Asynchronous checks

`POST /v1/checks` takes the body `POST /v1/check` takes, and validates it the
same way before it answers: a location under no root, an option named wrongly,
a body that is not a check are refused at once, with the statuses of
[Status codes](#status-codes), and nothing is recorded. A check it takes is
answered with 202, `Location: /v1/checks/<id>`, and:

```json
{
  "id": "5d0c8f6e-3b1a-4c2e-9f57-2a7d1e0b9c44",
  "state": "queued",
  "location": "abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/2026-12-08/",
  "url": "/v1/checks/5d0c8f6e-3b1a-4c2e-9f57-2a7d1e0b9c44",
  "rules": { "revision": "3f6c...e91a", "loaded_at": "...", "files": ["..."], "library": "..." },
  "submitted_at": "2026-12-08T09:20:11.402Z"
}
```

The id is a random UUID. Each check is one JSON document, `checks/<id>.json` in
`results`, written whole by the replica that took the check each time it moves
on. `GET /v1/checks/{id}` reads it from there, so whichever replica a request
reaches answers it, and it answers 200 with the document whatever the check's
state:

```json
{
  "id": "5d0c8f6e-3b1a-4c2e-9f57-2a7d1e0b9c44",
  "state": "done",
  "location": "abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/2026-12-08/",
  "request": { "location": "abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/2026-12-08/", "packs": ["acme"] },
  "replica": "subsurface-qc--r7-6d9f8b6c5-qwz2m (process 1)",
  "rules": { "revision": "3f6c...e91a", "...": "..." },
  "submitted_at": "2026-12-08T09:20:11.402Z",
  "started_at": "2026-12-08T09:20:11.455Z",
  "heartbeat_at": "2026-12-08T09:31:40.118Z",
  "finished_at": "2026-12-08T09:31:40.118Z",
  "result": { "location": "...", "rules": {}, "summary": {}, "findings": [], "skipped": [], "datasets": [], "errors": [], "seconds": 688.6 }
}
```

`request` is the body as it was sent; `replica` names the replica that holds
the check (its host, which in a container is the replica's name, and its
process). `result`, once the check is done, is what `POST /v1/check` answers
for the same request, so a caller reads the findings of both the same way.

| `state` | What it means |
| --- | --- |
| `queued` | Taken, waiting for one of its replica's `max_runs` turns |
| `running` | Running |
| `done` | Done: `result` holds its findings, whatever they are |
| `failed` | It could not be made: `error` holds `status`, the status `POST /v1/check` would have answered (404 for a cloud location holding no file, 413 past `max_files`, 422 for a dataset that cannot be read, 504 past `run_seconds`, ...), and `message` |
| `interrupted` | Its replica was told to stop before it finished ([Stopping](#stopping)); submit it again |
| `lost` | Its replica stopped without saying so (killed, out of memory, its machine gone): see below; submit it again |

While a check waits or runs, its replica writes its document again every 15
seconds, with the time in `heartbeat_at`. A check recorded as `queued` or
`running` whose `heartbeat_at` is more than 90 seconds old is answered as
`lost`, with why in `error.message`; nothing is written for it, so a document
read later that its replica did finish shows how it ended. A check waits for a
turn on the replica that took it: replicas started later take new checks, not
those already waiting.

The service never removes a document. Keep `results` the size you want with
the storage's own retention: on Azure a lifecycle management rule that deletes
the checks (what is under `checks/`) some days after they were last modified, on a local folder a scheduled job that does the same. Leave
`files/` and `index/` out of it ([What is kept](#what-is-kept)).

## The rules served

### GET /v1/rules

The query takes `format` (`las` by default), `packs`, `groups`, `subgroups`,
`tests`, `exclude`, `status` and `min_severity`, as the request of a check
does (names with commas between them). The answer is `{ "format", "rules",
"revision" }`, `rules` an object of the columns of `ssqc rules list`
for each rule: `rule_id`, `pack`, `group`, `subgroup`, `status`, `severity`,
`category`, `dimension` and `title`.

### POST /v1/rules/reload

No body. When the rules are sound the answer is 200 with `{ "rules": {...},
"changed": true, "report": [...] }`, `changed` whether the rules differ from
those served before, `report` the rows of `ssqc rules check` as
objects of `subject`, `result`, `rules` and `message`. When they are not it is
422 with `{ "error", "report" }`, the report saying what is wrong, and the last
good rules keep serving. When the `rules_update` program fails it is 502, with
its status and the end of what it wrote.

## Status codes

Every answer other than 200 is `{ "error": "<why>" }`.

| Status | When |
| --- | --- |
| 202 | `POST /v1/checks` took the check; or the answer to a question is not ready yet, and `Location` says where to ask again |
| 400 | The body is not JSON, a query of `/v1/rules` has a key it does not take, or the request names an option wrongly: an unknown format, a parameter that is a mapping, a location holding `..`, a path that is not UTF-8; or the id of `GET /v1/checks/{id}` is not a UUID |
| 401 | No token, or one the service does not take |
| 403 | The location is under none of the roots |
| 404 | A local location that does not exist, or for a check a cloud one that holds no file; a file asked about that is not there; or no check or question has the id |
| 413 | The location holds more than `max_files` files, or the body is larger than 64 KiB |
| 415 | A check's body is not sent as `application/json` |
| 422 | The body is not a check (a key it does not take, a value of the wrong kind, no `location`), or the run could not be made with these rules (a rule option that is wrong, a dataset that cannot be read), or a reload's rules are not sound |
| 501 | A question about a folder or a file, `POST /v1/checks` or `GET /v1/checks/{id}`, of a service whose configuration names no `results` |
| 502 | A cloud location could not be listed, the `rules_update` program failed, or a check's document could not be written to or read from `results` |
| 503 | `max_runs` checks are running and this one waited `queue_seconds` for its turn, or `max_queued` asynchronous checks wait on this replica already, or the service is stopping; `Retry-After: 10` |
| 504 | The check took longer than `run_seconds` |

A check `POST /v1/checks` took that then fails is answered 200 by
`GET /v1/checks/{id}`, with `"state": "failed"` and the status it failed with
in `error.status`.

## Running it

The service writes one line on standard error for every request (its status,
method, path and time), for every check (the location, the rules revision and
the summary), for each asynchronous check it takes and ends, and for every
change of the rules it serves, each beginning with the time.

Each instance runs `max_runs` checks at once, each reading `jobs` files at once;
a check of a large delivery is mostly reading, so size the instance's
processors and memory for `max_runs` deliveries at a time, and add instances
for more. Instances share `results` ([On several nodes](#on-several-nodes)) and
each holds its own snapshot of the rules, so after a change of rules let
`rules_refresh_seconds` reload them, reload every instance, or roll out a new
image. An instance that has not reloaded yet does so when a question shows it
that another has.

### Stopping

The service stops on an interrupt (Ctrl-C), on Linux a termination signal
(what a container platform sends), and on Windows a Ctrl-Break. It then takes
no more checks (503) and gives the requests and the asynchronous checks it
holds `drain_seconds` to finish. Those still unfinished then are stopped: each
asynchronous one is recorded as `interrupted`, so its caller submits it again,
and a request still open is closed. The records take a moment to write, and
the service waits up to 15 seconds for them, so give the platform's grace
period (the time between its signal and its kill) some seconds more than
`drain_seconds`. On Azure Container Apps it is the app's
`terminationGracePeriodSeconds`, 30 seconds unless it is set, ten more than the
default `drain_seconds`. A replica killed before its records are written leaves
its checks to be found `lost`.

### On Azure Container Apps

[`deploy/azure`](../deploy/azure/README.md) deploys all of it in one step, as a
Bicep template ([`main.bicep`](../deploy/azure/main.bicep), the template the
Azure Marketplace offer is packaged from) or the same deployment in Terraform
([`deploy/azure/terraform`](../deploy/azure/terraform)): the app with its
managed identity, probes and both scale rules, a storage account for the
deliveries and the asynchronous checks that takes no key, the role assignments,
and Log Analytics. The template sets these settings from its parameters as the
app's `SSQC_` variables, and the callers' tokens as a secret, so the published
image runs as it is, with the built-in library. Your rules come from your
repositories (`repositories` in `serviceSettings`), or from an image built FROM
it. `keyVaultResourceId` gives the app's identity the Key Vault Secrets User
role on the vault its references name, and `tokensKeyVaultSecretUrl` takes the
callers' tokens from that vault, so they never pass through the deployment.
The commands below do the same by hand.

For your own rules, build an image on the published one with them
([`examples/service/Dockerfile`](../examples/service/Dockerfile)) and push it
to a registry the app can pull from (give `az containerapp create` the
registry's credentials as that registry requires); with the built-in library
alone, use the published image. Then:

```sh
az containerapp env create --name qc --resource-group qc-rg --location westeurope

az containerapp create --name subsurface-qc --resource-group qc-rg --environment qc \
  --image acmeregistry.azurecr.io/subsurface-qc:<version> \
  --system-assigned \
  --ingress internal --target-port 8080 \
  --secrets qc-tokens=<one or more tokens, with commas between them> \
  --env-vars QC_TOKENS=secretref:qc-tokens SSQC_AUTH_TOKENS_ENV=QC_TOKENS \
    SSQC_ROOTS=abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/ \
    SSQC_RULES=/srv/qc/rules \
  --cpu 2 --memory 4Gi \
  --min-replicas 1 --max-replicas 5 \
  --scale-rule-name checks --scale-rule-type http --scale-rule-http-concurrency 2

az role assignment create --role "Storage Blob Data Reader" \
  --assignee "$(az containerapp show --name subsurface-qc --resource-group qc-rg --query identity.principalId -o tsv)" \
  --scope "$(az storage account show --name acmestorage --resource-group data-rg --query id -o tsv)"
```

With `SSQC_AUTH_TOKENS_ENV=QC_TOKENS`, the tokens are the app's secret. The system-assigned identity reads the storage: nothing
else to configure, no key. For asynchronous checks, give the same identity the
results container:

```sh
az role assignment create --role "Storage Blob Data Contributor" \
  --assignee "$(az containerapp show --name subsurface-qc --resource-group qc-rg --query identity.principalId -o tsv)" \
  --scope "$(az storage account show --name acmestorage --resource-group data-rg --query id -o tsv)/blobServices/default/containers/qc-results"
```

Point the app's probes at `/healthz` (liveness) and `/readyz` (readiness) on
port 8080:

```yaml
probes:
  - type: Liveness
    httpGet: { path: /healthz, port: 8080 }
  - type: Readiness
    httpGet: { path: /readyz, port: 8080 }
```

`--ingress internal` keeps the service inside the environment's network, for
pipelines in it (Data Factory, Functions, a job); `external` with tokens, or
behind API Management, for callers outside it.

#### Scaling behind the ingress

The ingress spreads requests over the replicas, and ends any request that has
not been answered within 240 seconds. A check answered when done must
finish within that, and a check cut off by it is stopped. So through the
ingress, send `POST /v1/check` only for deliveries that check in a few minutes
at most, and everything else to `POST /v1/checks`: it is answered at once, and
`GET /v1/checks/{id}` is answered by whichever replica it reaches, from
`results`.

The HTTP scale rule counts the requests open at once, so it sees the checks
answered when done, but not the asynchronous ones, whose requests are answered
at once while their checks run. Scale on processors too, which the checks keep
busy: a rule on CPU utilization beside the HTTP one. `az containerapp create`
and `update` give an app one rule, so put both in the app's YAML
(`az containerapp show --name subsurface-qc --resource-group qc-rg -o yaml`),
under `properties.template`, and apply it with
`az containerapp update --name subsurface-qc --resource-group qc-rg --yaml app.yaml`:

```yaml
properties:
  template:
    terminationGracePeriodSeconds: 30
    scale:
      minReplicas: 1
      maxReplicas: 5
      rules:
        - name: checks
          http:
            metadata:
              concurrentRequests: "2"
        - name: cpu
          custom:
            type: cpu
            metadata:
              type: Utilization
              value: "70"
```

Set `concurrentRequests` to `max_runs`. A replica takes up to `max_queued`
asynchronous checks beyond the `max_runs` it runs, and they wait there for it;
a replica the rules add takes the checks sent after it starts. A CPU rule
never scales to zero, so `minReplicas` is at least 1. With
`rules_refresh_seconds`, every replica keeps its rules current, as many as
there are.

### Calling it

```sh
curl -sS -X POST https://subsurface-qc.internal.example/v1/check \
  -H "Authorization: Bearer $QC_TOKEN" -H "Content-Type: application/json" \
  -d '{"location": "abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/2026-12-08/", "outcomes": "fail"}'
```

```python
import json, os, urllib.request

request = urllib.request.Request(
    "https://subsurface-qc.internal.example/v1/check",
    data=json.dumps({"location": "abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/2026-12-08/"}).encode(),
    headers={"Authorization": "Bearer " + os.environ["QC_TOKEN"], "Content-Type": "application/json"},
)
with urllib.request.urlopen(request, timeout=3700) as answer:
    result = json.load(answer)
summary = result["summary"]
if summary["failed_critical"] or summary["failed_error"]:
    raise SystemExit("the delivery failed QC: " + summary["line"])
```

A check answers when it is done, so give the call a timeout longer than
`run_seconds`, and through a gateway with a request limit (the 240 seconds of
the Container Apps ingress) ask for an asynchronous check instead:

```python
import json, os, time, urllib.request

BASE = "https://subsurface-qc.internal.example"
TOKEN = os.environ["QC_TOKEN"]


def call(method, path, body=None):
    request = urllib.request.Request(
        BASE + path,
        method=method,
        data=json.dumps(body).encode() if body is not None else None,
        headers={"Authorization": "Bearer " + TOKEN, "Content-Type": "application/json"},
    )
    with urllib.request.urlopen(request, timeout=60) as answer:
        return json.load(answer)


check = call("POST", "/v1/checks", {"location": "abfss://deliveries@acmestorage.dfs.core.windows.net/incoming/2026-12-08/"})
while True:
    status = call("GET", check["url"])
    if status["state"] not in ("queued", "running"):
        break
    time.sleep(10)
if status["state"] != "done":
    raise SystemExit("the check is " + status["state"] + ": " + status["error"]["message"])
summary = status["result"]["summary"]
if summary["failed_critical"] or summary["failed_error"]:
    raise SystemExit("the delivery failed QC: " + summary["line"])
```

A 503 on `POST /v1/checks` (the replica holds `max_queued` checks, or is
stopping) carries `Retry-After`; sent again, it may reach another replica.
`interrupted` and `lost` checks are submitted again the same way.
