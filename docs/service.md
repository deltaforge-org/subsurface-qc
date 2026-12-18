# The QC service

`ssqc serve` runs the QC engine as an HTTP service. A caller names a
delivery by where it is stored, and gets back the findings the command line
gives for it: the same run, the same rules, the same JSON. The service never
changes a file, reads only under the storage roots its configuration names, and
runs only rules it validated when it loaded them.

A check is asked for in one of two ways. `POST /v1/check` answers when the
check is done, for a check that ends within the caller's patience and its
gateway's request limit. `POST /v1/checks` answers at once with the check's id;
the findings are written to the service's results storage, and
`GET /v1/checks/{id}` reads them from any replica, so a service of many
replicas behind a load balancer runs checks of any length.

```sh
ssqc serve --config service.yaml
ssqc serve --config service.yaml --listen 127.0.0.1:9000
```

It is the same program as the command line, so the one binary of a release is
both. Every release also publishes it as a container image,
`ghcr.io/deltaforge-org/subsurface-qc:<version>` (and `:latest`), signed with
cosign (keyless), with provenance and an SBOM. The image runs
`serve --config /etc/subsurface-qc/service.yaml` unless given another command,
as a non-root user (uid 65532), and listens on 8080.
[`examples/service/`](../examples/service) holds a configuration and an image
built on it with a business's rules.

```sh
# The command line, from the image, on a folder of this machine
docker run --rm -v "$PWD/delivery:/data" ghcr.io/deltaforge-org/subsurface-qc:<version> check /data
```

## Configuration

One YAML (or JSON) file, read as strictly as a rule pack: a key it does not
know, or a value of the wrong kind, stops the service before it listens.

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
results: abfss://qc-results@acmestorage.dfs.core.windows.net/checks/
rules_refresh_seconds: 300
```

| Key | Default | What it is |
| --- | --- | --- |
| `listen` | `0.0.0.0:8080` | The address and port it listens on. `--listen` takes its place |
| `rules` | none | Rule files, or folders of them, as `--rules` names them: one path or a list. None runs the built-in library alone; with `built_in: false` at least one is needed |
| `rules_update` | none | A program run before the rules are read again on a reload ([Rules](#rules)) |
| `roots` | (required) | The storage a check may read: local folders and Azure locations ([Storage](#storage)) |
| `auth` | (required) | Who may call it: `none`, or `{ tokens_file: <path> }`, or `{ tokens_env: <variable> }`, or both keys ([Who may call it](#who-may-call-it)) |
| `built_in` | `true` | Whether the built-in rule library runs beside the rules. `false` is `--no-built-in` |
| `fetch` | `false` | Whether a dataset's fetch program is run before the dataset is read ([Master data](#master-data)) |
| `max_runs` | `2` | How many checks run at once, from 1 to 1024; more wait their turn |
| `queue_seconds` | `30` | How long a check waits for its turn before it is refused with 503, from 0 to 3600 |
| `max_files` | `100000` | The most files one check takes; a location holding more is refused with 413 |
| `run_seconds` | `3600` | How long a check may take, from 1 to 86400; one that takes longer is answered with 504 |
| `jobs` | one per processor | How many files of one check are read at once, as `--jobs` |
| `results` | none | Where asynchronous checks are kept: a local folder (made when it does not exist) or an Azure location every replica reaches ([Asynchronous checks](#asynchronous-checks)). Without it `POST /v1/checks` is refused with 501 |
| `max_queued` | `32` | How many asynchronous checks one replica holds waiting for their turn, from 1 to 100000; one more is refused with 503 |
| `drain_seconds` | `20` | How long a replica told to stop gives the requests and checks it holds to finish, from 0 to 3600, before it records the asynchronous ones as interrupted ([Stopping](#stopping)) |
| `rules_refresh_seconds` | none | Every how many seconds the replica reloads its rules of itself, from 10 to 86400, as `POST /v1/rules/reload` does ([Rules](#rules)) |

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

- `tokens_file`: a file of tokens, one a line; a line that begins with `#` is a
  comment.
- `tokens_env`: an environment variable of tokens with commas between them (a
  container platform's secret, set as a variable).

Both may be given, and every token of both is taken. A token is at least 16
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
`file` beside the rule file that declares it, read once a check and held in
memory while it runs.

With `fetch: false` (the default) no fetch program runs: the service reads each
dataset's file as it is. This is the service to run when the files are kept
current from outside it, by the program `rules_update` runs or by a job that
writes the folder the rules are in.

With `fetch: true` each dataset's fetch program runs before the dataset is
read, at the start of every check that reads it, under the contract of
[Keeping master data current](master-data.md#keeping-master-data-current). The
program runs inside the service's container, so whatever it needs (Python, its
packages, network access to the master) must be in the image. Two checks that
run at once may both run it; it writes `QC_DATASET_OUT`, never the file itself,
and QC renames the new version over the file only once it is read as the
dataset, so each check reads one whole version.

## Endpoints

| Method and path | Token | What it does |
| --- | --- | --- |
| `GET /healthz` | no | `ok` while the process is up |
| `GET /readyz` | no | `{ "ready": true, "rules": {...} }`: it holds rules it validated (it does not listen before it does) |
| `GET /v1/version` | yes | The program's version, the built-in library's commit and the rules it serves |
| `GET /v1/formats` | yes | The formats QC reads: `[{ "format", "name", "extensions" }]`, as `ssqc formats` |
| `GET /v1/rules` | yes | The rules a check of one format runs, as `ssqc rules list` |
| `POST /v1/check` | yes | Check a delivery, answered when the check is done |
| `POST /v1/checks` | yes | Check a delivery, answered at once with the check's id |
| `GET /v1/checks/{id}` | yes | Where that check is, and its findings once it is done |
| `POST /v1/rules/reload` | yes | Read the rules again, validate them, serve them |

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

`packs`, `groups`, `subgroups`, `tests`, `exclude`, `status` and `outcomes` take
a text with commas between names, or a list of names. Whether the built-in
library runs, and whether fetch programs run, are the configuration's, not a
request's.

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
  "datasets": [ { "name": "wells", "file": "/srv/qc/rules/acme/masters/wells.csv", "rows": 1204, "columns": 9, "bytes": 88211, "sha256": "...", "fetched": null, "line": "..." } ],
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

The id is a random UUID. Each check is one JSON document, `<id>.json` in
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
the storage's own retention: on Azure a lifecycle management rule on the
container that deletes blobs some days after they were last modified, on a
local folder a scheduled job that removes old files.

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
| 202 | `POST /v1/checks` took the check |
| 400 | The body is not JSON, a query of `/v1/rules` has a key it does not take, or the request names an option wrongly: an unknown format, a parameter that is a mapping, a location holding `..`, a path that is not UTF-8; or the id of `GET /v1/checks/{id}` is not a UUID |
| 401 | No token, or one the service does not take |
| 403 | The location is under none of the roots |
| 404 | A local location that does not exist, or a cloud one that holds no file; or no check has the id |
| 413 | The location holds more than `max_files` files, or the body is larger than 64 KiB |
| 415 | A check's body is not sent as `application/json` |
| 422 | The body is not a check (a key it does not take, a value of the wrong kind, no `location`), or the run could not be made with these rules (a rule option that is wrong, a dataset that cannot be read), or a reload's rules are not sound |
| 501 | `POST /v1/checks` or `GET /v1/checks/{id}` of a service whose configuration names no `results` |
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
for more. Instances share only `results`: each holds its own snapshot of the
rules, so after a change of rules reload every instance, let
`rules_refresh_seconds` do it, or roll out a new image.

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
and Log Analytics. The template writes this configuration from its parameters,
so the published image runs as it is, with the built-in library; an image built
FROM it carries your rules. The commands below do the same by hand.

Build an image on the published one with the configuration and the rules
([`examples/service/Dockerfile`](../examples/service/Dockerfile)), push it to
a registry the app can pull from (give `az containerapp create` the registry's
credentials as that registry requires), then:

```sh
az containerapp env create --name qc --resource-group qc-rg --location westeurope

az containerapp create --name subsurface-qc --resource-group qc-rg --environment qc \
  --image acmeregistry.azurecr.io/subsurface-qc:<version> \
  --system-assigned \
  --ingress internal --target-port 8080 \
  --secrets qc-tokens=<one or more tokens, with commas between them> \
  --env-vars QC_TOKENS=secretref:qc-tokens \
  --cpu 2 --memory 4Gi \
  --min-replicas 1 --max-replicas 5 \
  --scale-rule-name checks --scale-rule-type http --scale-rule-http-concurrency 2

az role assignment create --role "Storage Blob Data Reader" \
  --assignee "$(az containerapp show --name subsurface-qc --resource-group qc-rg --query identity.principalId -o tsv)" \
  --scope "$(az storage account show --name acmestorage --resource-group data-rg --query id -o tsv)"
```

With `auth: { tokens_env: QC_TOKENS }` in the image's configuration, the tokens
are the app's secret. The system-assigned identity reads the storage: nothing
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
