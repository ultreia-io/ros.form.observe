# 03 — Catalogues

[Architecture overview](https://ultreia-io.github.io/ros.form.observe/export-design.html).

This topic covers obtaining and preparing both code-list and registry catalogues.

## ObServe code-list catalogue — How do we obtain or build it? {#observe-code-list-catalogue-how-do-we-obtain-or-build-it}

Each country may manage its own referential independently of the IRD.

**Level 1 — catalogue extracted from the source database**

Use SQL queries to extract the referential from the ObServe database used for the export.

R code builds the catalogue using the existing `form.model` APIs.

This level requires neither a public catalogue nor synchronization with the IRD.

**Level 2 — public, versioned catalogue**

Use a public, versioned ObServe catalogue.

The source database must then be synchronized with the selected catalogue using ObServe's referential synchronization.

The exporter does not perform synchronization itself.

Technical IDs (`topiaId`) remain stable within the selected referential across databases and catalogue versions.

Select an explicit catalogue version compatible with ObServe 10.0, record it, and reuse its snapshot throughout the export.

**Rules shared by both levels**

Unused entries are disabled through their `status` field, never removed from the catalogue.

Disabled entries remain resolvable for historical observations; their status alone does not invalidate an export.

Report any referenced ID missing from that catalogue as an inconsistency; do not silently substitute another entry.

People and vessels belong to the separate registry catalogue and retain its access controls.

## Catalogues

Each gear has a catalogue configuration under `inst/10.0/<gear>/catalogues-configuration.yaml`, shared by its ROS form versions.

LL includes `common` and `ll_*` tables; PS includes `common` and `ps_*` tables.

* `code_lists`: catalogue codes such as species, countries, harbours and activity types.
* `registries`: people, vessels and other registry tables, including `common.person` and `common.vessel`.

The lookup definitions come from the frozen `20261112T184113Z` catalogue snapshot.

Set the catalogue locations in `observe-catalogues-sources.yaml`.

Only definitions are packaged; catalogue data and persistent caches remain outside the package.

[Download the ObServe 10.0 LL catalogue configuration](https://ultreia-io.github.io/ros.form.observe/10.0/ll/catalogues-configuration.yaml).

[Download the ObServe 10.0 PS catalogue configuration](https://ultreia-io.github.io/ros.form.observe/10.0/ps/catalogues-configuration.yaml).

This separates code correspondence from matching people and vessels to the corresponding ROS registry records.

An ObServe person may be an observer, captain or data-entry operator; its role determines the target mapping.

Extracted foreign-key values remain ObServe IDs. Catalogue lookups use the source column name `topiaid`.

Use `ros.form.model` for target ROS catalogue values and lookup policies.

Existing catalogue aliases and mapping-owned correspondences are distinct; both are covered by the shared design.

Some mappings need catalogue tables reached through a linked record, such as a harbour's country.

Each sheet review must identify those dependencies so catalogue preparation can include them.

## Shared mapping design

Code lists and registries use the same generic lookup and mapping mechanisms.

Read the [mapping design](https://ultreia-io.github.io/ros.form.observe/mapping-design.html) for direct lookups, aliases, business rules and their shared context.

Configured lookups may use exact matching or normalized-name matching; ambiguous results remain explicit.

The design also records coverage of encountered values, delivery scopes, result handling and version traceability.

Concrete mappings are specified in [04 — Code lists](https://ultreia-io.github.io/ros.form.observe/04-references-code-lists.html)
and [05 — Registries](https://ultreia-io.github.io/ros.form.observe/05-references-registries.html).


## Configure hosted catalogues {#configure-hosted-catalogues}

For an ObServe catalogue hosted over HTTPS, save its locations in `observe-catalogues-sources.yaml`. Use the publication that matches the source database.

```yaml
schema_version: "1.0.0"
catalogues:
  code_lists:
    url: https://catalogues.example.org/observe/10.0/code_lists/
  registries:
    url: https://catalogues.example.org/observe/10.0/registries/
    user: !env OBSERVE_REGISTRY_USER
    password: !env OBSERVE_REGISTRY_PASSWORD
```

Set the environment variables named in the ObServe sources file before preparing the export.

For the ROS target, the default sources file supplied by `ros.form.model` selects the official IOTC code lists and private ROS registries on `data.iotc.org`. The [export preparation guide](https://ultreia-io.github.io/ros.form.observe/01_prepare_export.html#catalogue-sources) shows how to copy it into the workspace.
