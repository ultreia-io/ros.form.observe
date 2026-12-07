# 01 — Prepare the export

This example prepares an ObServe 10.0 longline export to ROS LL 4.2.0.

## Install and load the packages

Install `pak` from CRAN if needed.

```r
# Install the package installer.
install.packages("pak", repos = "https://cloud.r-project.org")
```

```r
# Install the exporter and its dependencies.
pak::pkg_install("ultreia-io/ros.form.observe@develop")
```

```r
# Load the ObServe exporter.
library(ros.form.observe)
```

## Set up the workspace

Create a workspace such as `ros-exports/` for the catalogue settings and ObServe connection files.

### Catalogue sources

Use ObServe catalogue data that correspond to your source database. This example uses a local copy of the ObServe catalogues and the official IOTC catalogues for the ROS target.

Save this as `observe-catalogues-sources.yaml`.

```yaml
schema_version: "1.0.0"
catalogues:
  code_lists:
    url: catalogues/observe/code_lists/
  registries:
    url: catalogues/observe/registries/
```

The ObServe paths are relative to this YAML file. For an HTTPS ObServe source, see [Configure hosted catalogues](https://ultreia-io.github.io/ros.form.observe/03-references.html#configure-hosted-catalogues).

From the workspace directory, copy the packaged ROS catalogue settings to the filename the exporter uses.

```r
file.copy(
  system.file("catalogues-sources.yaml", package = "ros.form.model", mustWork = TRUE),
  "ros-catalogues-sources.yaml"
)
```

The export uses the public IOTC code lists and private ROS registries on `data.iotc.org`. If R prompts for `ROS_REGISTRY_PASSWORD`, enter your IOTC registry password.

### Public API

Save this connection as `observe-main.public-api.yaml` at the workspace root.

```yaml
url: https://observe.example.org/api/public
login: your_observe_login
database: observe_main
password: !env OBSERVE_API_PASSWORD
```

### PostgreSQL

Install the PostgreSQL driver if needed.

```r
# Install the optional PostgreSQL driver.
pak::pkg_install("RPostgres")
```

Save this connection as `observe-main.postgresql.yaml` at the workspace root.

```yaml
host: db.example.org
port: 5432
dbname: observe_main
user: your_observe_login
password: !env OBSERVE_DB_PASSWORD
```

## Prepare a batch

Create a batch directory such as `ll-2026/` inside the workspace.
Save the following example as `ll-2026/export-runner.yaml` and replace the example dates and META values.

```yaml
observe_version: "10.0"
ros_form_version: "4.2.0"
gear: ll
main_fishing_gear: DL
observe_trip_source: observe-main.public-api
trips:
  start_date: "2025-06-09"
  end_date: "2025-06-22"
  programme_ids:
    - "fr.ird.referential.ll.common.Program#1239832686139#0.1"
meta:
  liaison_officer_full_name: "Enter the name listed in the ROS focal point registry"
  liaison_officer_email: "liaison@example.org"
  organisation_name: "Observer programme"
  organisation_email: "programme@example.org"
  finalisation_date: "2026-01-15"
  submission_date: "2026-01-20"
  reporting_year: 2025
  reporting_entity: "EU"
  reporting_country_code: "FRA"
  data_source: "OB"
```

Both dates are inclusive. Omit `programme_ids` to select trips from every programme.

`gear` selects the form model. Set `main_fishing_gear` to the ROS code for the gear used on all trips
in this batch. This example uses `DL` (Drifting longlines).

Use your ROS focal point name and email and the codes from the ROS catalogues. `organisation_email` is optional.

The export rules preserve `form_identifier` and `form_revision` from the ROS form template.

Set `observe_trip_source` to the connection filename without `.yaml`. For PostgreSQL, use `observe-main.postgresql`.
Set the password environment variable for the selected connection before extracting trips.

### Load the export context

From the workspace directory, prepare the batch.

```r
# Prepare or reuse the shared files and load the batch context.
export_context <- ros.form.observe::prepare_export("ll-2026/export-runner.yaml")
```

The context holds both form models, the selected catalogue tables, the mapping, the row and field rules
and the META values.

Save the prepared context once. It contains the ObServe and ROS catalogue records and the correspondences used to translate values between them.

```r
saveRDS(export_context, "ll-2026/export-context.rds")
```

In later sessions, load the same context before exporting trips.

```r
export_context <- readRDS("ll-2026/export-context.rds")
```
The export rules, mapping and correspondences are specific to an ObServe and ROS version pair.
Each batch has its own ObServe sources and ROS output.
Workbooks and validation reports go under `output/` during export.

## Directory layout

```text
ros-exports/
├── observe-catalogues-sources.yaml
├── ros-catalogues-sources.yaml
├── catalogues/
│   └── observe/
│       ├── code_lists/
│       └── registries/
├── observe-main.public-api.yaml
├── observe-main.postgresql.yaml
├── inputs/
│   └── ll/
│       ├── observe-10.0/
│       │   ├── observe-form.yaml
│       │   ├── sql/
│       │   └── ros-4.2.0/
│       │       ├── export.yaml
│       │       ├── mapping.yaml
│       │       └── correspondences/
│       └── ros-4.2.0/
│           ├── ros-form.yaml
│           └── ros-form-empty.xlsx
└── ll-2026/
    ├── export-context.rds
    ├── export-runner.yaml
    ├── sources/
    │   ├── selected-trip-ids.csv
    │   └── trips/
    │       ├── <topiaId>/
    │       └── <topiaId>.Rds
    └── output/
        └── <topiaId>/
            ├── ros-form.xlsx
            └── validation/
```

Continue with trip extraction through the [Public API](https://ultreia-io.github.io/ros.form.observe/02_extracting_trips_public_api.html)
or [PostgreSQL](https://ultreia-io.github.io/ros.form.observe/02_extracting_trips_postgresql.html).
