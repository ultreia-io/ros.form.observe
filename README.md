# ros.form.observe

Trip extraction saves one CSV per source table through a database connection or the ObServe public API.

See `inst/doc/source-loading.md` for YAML configuration, session credentials and one-trip examples.

[![Build](https://img.shields.io/github/actions/workflow/status/ultreia-io/ros.form.observe/R-CMD-check-linux-release.yaml?branch=develop&label=Build&logo=githubactions&logoColor=white)](https://github.com/ultreia-io/ros.form.observe/actions/workflows/R-CMD-check-linux-release.yaml?query=branch%3Adevelop)
[![Website](https://img.shields.io/badge/website-documentation-blue?logo=readthedocs&logoColor=white)](https://ultreia-io.github.io/ros.form.observe/index.html)
[![License](https://img.shields.io/badge/license-GPL--3-blue?logo=gnu&logoColor=white)](https://github.com/ultreia-io/ros.form.observe/blob/main/LICENSE)

[![Latest release](https://img.shields.io/github/v/release/ultreia-io/ros.form.observe?sort=date&label=Latest%20release&color=blue&logo=github&logoColor=white)](https://github.com/ultreia-io/ros.form.observe/releases/latest)
[![CRAN release](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fcrandb.r-pkg.org%2Fros.form.observe&query=%24.Version&label=CRAN%20release&color=brightgreen&logo=r&logoColor=white)](https://CRAN.R-project.org/package=ros.form.observe)

[![Coverage develop](https://img.shields.io/codecov/c/github/ultreia-io/ros.form.observe/develop?label=coverage%20develop&logo=codecov)](https://app.codecov.io/gh/ultreia-io/ros.form.observe/tree/develop)
[![Coverage main](https://img.shields.io/codecov/c/github/ultreia-io/ros.form.observe/main?label=coverage%20main&logo=codecov)](https://app.codecov.io/gh/ultreia-io/ros.form.observe/tree/main)

## About this project

> `ros.form.observe` populates ROS forms from ObServe data.

Read the [Terminology](https://ultreia-io.github.io/ros.form.observe/terminology.html) for the concepts used here.

A ROS form is an Excel workbook used to report observations from fishing trips.

ObServe records the source observations. This package connects those records to the fields of the selected ROS form.

The design separates shared export operations from the mappings specific to longline and purse-seine forms.

## Installation

Install the latest version available on CRAN:

```r
# Install ros.form.observe from CRAN.
install.packages("ros.form.observe")
```

Alternatively, install the latest GitHub release:

```r
# Install the package installation tool.
install.packages("pak")
# Install the latest GitHub release and its dependencies.
pak::pak("ultreia-io/ros.form.observe@*release")
```

For the development version:

```r
# Install the development version and its dependencies.
pak::pak("ultreia-io/ros.form.observe@develop")
```

## Getting started

Follow the [Getting started guide](https://ultreia-io.github.io/ros.form.observe/ros.form.observe.html)
to understand the export scope and the role of the related packages.

## Live example

Follow [Prepare the export][live-example] to set up the inputs, catalogues and ObServe connection.

Then select, extract and load trips through the [public API][ll-trip-public-api] or [PostgreSQL][ll-trip-postgresql].

[live-example]: https://ultreia-io.github.io/ros.form.observe/01_prepare_export.html

## Load source data

Use `observe_sql_extract_trip_csv()` with a DBI connection.

Use `observe_public_api_extract_trip_csv()` with an ObServe public API session.

The [trip-loading guide][source-loading] covers PostgreSQL and the public API.

[ll-trip-public-api]: https://ultreia-io.github.io/ros.form.observe/02_extracting_trips_public_api.html
[ll-trip-postgresql]: https://ultreia-io.github.io/ros.form.observe/02_extracting_trips_postgresql.html
[source-loading]: https://ultreia-io.github.io/ros.form.observe/articles/source-loading.html

## Documentation

### Docs

- [Terminology](https://ultreia-io.github.io/ros.form.observe/terminology.html) — the concepts used in ObServe exports.

### Guides

- [Getting started](https://ultreia-io.github.io/ros.form.observe/ros.form.observe.html) — understand the export scope and the related packages.
- [Live example](https://ultreia-io.github.io/ros.form.observe/01_prepare_export.html) — prepare the inputs, catalogues and ObServe connection.
- [Load source data](https://ultreia-io.github.io/ros.form.observe/articles/source-loading.html) — load trips from PostgreSQL or the ObServe public API.

### R API

- [R API reference](https://ultreia-io.github.io/ros.form.observe/reference/index.html) — trip selection, extraction and export functions.

### For developers

- [Contributing](https://ultreia-io.github.io/ros.form.observe/CONTRIBUTING.html) — prepare and submit a change.
- [Maintainer guide](https://ultreia-io.github.io/ros.form.observe/DEVELOPMENT.html) — run local checks and prepare a release.
- [CI workflows](https://github.com/ultreia-io/ros.form.observe/blob/develop/.github/CI.md) — follow the platform checks, site deployment and release workflows.

## Related packages

* [ros.form.model](https://ultreia-io.github.io/ros.form.model/) supplies versioned ROS form definitions and catalogue configuration.
* [form.tools](https://ultreia-io.github.io/form.tools/) populates Excel form templates.
* [ros.form.validation](https://ultreia-io.github.io/ros.form.validation/) validates populated ROS forms.
