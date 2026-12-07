# Getting started

## About this guide

Understand how ObServe data relates to ROS forms and the packages used by the exporter.

## Export scope

The first export target is ObServe 10.0 to ROS longline 4.2.0.

Shared operations must also support purse-seine forms, with separate mappings for each fishing gear.

## Export resources

Resources are grouped by ObServe version, gear and, for mappings, ROS form version.

```text
inst/
  10.0/
    ll/
      form.yaml
      catalogues-configuration.yaml
      sql/
      4.2.0/
        mapping.yaml
    ps/
      form.yaml
      catalogues-configuration.yaml
      sql/
```

Each gear's `catalogues-configuration.yaml` defines its common and gear-specific catalogue lookups, shared by ROS form versions.

LL includes `common` and `ll_*` tables; PS includes `common` and `ps_*` tables.

Each gear's `form.yaml` describes extracted ObServe records; `sql/` contains one query per source-model sheet.

Sheet names use `schema.table`, for example `ll_observation.fishingSet` or `ps_common.trip`.

Each sheet has a SQL file with the same qualified name and a `.sql` extension.

The PS model and queries cover all 40 tables owned by `ps_common.trip`.

[PS extraction details](https://ultreia-io.github.io/ros.form.observe/ps-extraction.html).

The source model and queries are shared by all ROS form versions supported for that ObServe version and gear.

Each ROS form version has its own `mapping.yaml` and companion correspondence files.

Catalogue data remain outside the package.

Set the catalogue locations in `observe-catalogues-sources.yaml`.

Each source location supplies its `catalogue.yaml`, `catalogue.csv` and catalogue tables.

Catalogue lookup declarations use the catalogues' `topiaid` spelling; extracted record fields retain `topiaId`.

## Export stages

1. Select the source trips and the target ROS form model.
2. Extract the ObServe records required by each sheet.
3. Apply field mappings and resolve catalogue values through the configured catalogues.
4. Populate the matching Excel form template.
5. Validate the populated form and report any findings.

## Related packages

* `ros.form.model` defines the target form structure and its catalogue lookups.
* `form.tools` writes values into the form template.
* `ros.form.validation` checks the populated form.
