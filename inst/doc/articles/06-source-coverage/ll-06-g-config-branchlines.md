# LL 06 G-CONFIG-BRANCHLINES mapping


## Scope

Branchline configurations, sections, material, dimensions and storage.

ROS LL **4.2.0**: **10 fields**, including **1 mandatory fields**.

Source coverage remains open: section-level data availability and population need verification with Pascal.

Use [the sheet index](https://ultreia-io.github.io/ros.form.observe/ll-sheet-reviews.html) and [export design](https://ultreia-io.github.io/ros.form.observe/export-design.html) for context.

## Database destination and import obligation

[Database review](https://ultreia-io.github.io/ros.form.observe/ll-database-import.html#g-config-branchlines) records this sheet's tables and dependencies.

**Empty sheet, structurally: Yes.** See the linked database review for the conditions.

## Mandatory fields first

`ros.form.model/inst/models/4.2.0/ll-form.yaml` defines these names, types and requirements.

**M** means `mandatory: true`; **O** means `mandatory` is omitted and defaults to false.

First establish a source or an agreed reporting rule for every mandatory field.

| ROS field          | Required | Type   | ROS catalogue / fixed values |
| ------------------ | -------- | ------ | ---------------------------- |
| `observed_trip_id` | M        | string | —                            |

<details>
<summary>Optional fields (9)</summary>

| ROS field                                 | Required | Type   | ROS catalogue / fixed values                |
| ----------------------------------------- | -------- | ------ | ------------------------------------------- |
| `branchline_configuration_id`             | O        | string | —                                           |
| `branchline_section_id`                   | O        | string | —                                           |
| `branchline_material_type`                | O        | string | `refs_fishery.line_material_types` / `code` |
| `branchline_length_m`                     | O        | number | —                                           |
| `branchline_diameter_cm`                  | O        | number | —                                           |
| `additional_branchline_details_storage_1` | O        | string | `refs_fishery.branchline_storages` / `code` |
| `additional_branchline_details_storage_2` | O        | string | `refs_fishery.branchline_storages` / `code` |
| `additional_branchline_details_storage_3` | O        | string | `refs_fishery.branchline_storages` / `code` |
| `additional_branchline_details_storage_4` | O        | string | `refs_fishery.branchline_storages` / `code` |

</details>

Parent: **O-INFO**, linked through `observed_trip_id`.

The model declares a warning when all nine optional configuration and storage fields are empty in a row.

The configuration ID is one of the fields accepted by that rule.

## Working hypothesis and open source questions

The discussion with Philippe suggested a provisional scope of trip ID plus branchline configuration ID.

This remains a working hypothesis. The availability and export scope of the other eight fields are open.

ObServe may contain relevant diameter, material, length or other fields; their ROS applicability is unverified.

Check whether the model represents ROS branchline sections and whether the relevant fields are populated.

The meaning and granularity of candidate fields must be checked against ROS branchline section requirements.

## Philippe’s existing export

* Diameter is fixed to 0.12 cm and storage to TU; only MON material is recoded to NL.
* R expands composition rows by section count and constructs section identifiers.

These legacy choices do not establish whether suitable source information exists or is populated.

## Questions to review with Pascal

1. Does the ObServe model contain the section-level detail requested by ROS for branchline configurations?
2. Which candidate fields, including diameters, represent that detail and are actually populated?
3. What can be exported beyond the trip ID and branchline configuration ID?
4. How should configuration identifiers be represented and linked from set-level sheets?

Keep these source questions open with Pascal before selecting any remaining ROS questions for Emmanuel (IOTC).

Source coverage, final field selection, identifier mapping and delivery levels remain open.

## Evidence

Philippe sources refer to `ros_ll_iotc_v2.1`; R line numbers refer to `r-script/ros_ll_iotc_v2.1.R`.

R lines 352-402; branchline query.

* `sql-queries/observe_ll_branchline.sql`

The functional review explicitly left source availability and population unconfirmed, pending review with Pascal.

See the [catalogue correspondence inventory](https://ultreia-io.github.io/ros.form.observe/ll-reference-correspondences.html) for catalogue issues.

## Working analysis: exportable data without assumptions

This is a proposed scope based on recorded facts and justified conversions. Existing decisions above still apply.

The live-data check below measures this selection. Missing required values and reporting rules remain unresolved.

### What can be populated

* Preserve actual source configuration records and their links to sets for traceability.
* A stable exported configuration ID is possible once the source record's ROS configuration meaning is confirmed.
* Keep whole-line and component measurements available for review with Pascal.

### What stays unresolved

* Do not interpret longline sections as sections of an individual branchline.
* Do not generate section IDs, diameters, storage or geometry from counts or whole-line lengths.
* Map optional material and dimensions only for source components proven to describe the corresponding ROS section.

### Complete-row assessment

Trip ID plus a verified configuration ID could satisfy the model without inventing section detail.

That remains conditional on Pascal's granularity review; even the two-ID scope is not yet an approved mapping.

## Live-data check: 2025 selection

[Measured scope and evidence](https://ultreia-io.github.io/ros.form.observe/ll-live-data-coverage.html): 67 trips, 461 sets and 8,703 catch rows.

The scope includes 17 observer-monitored trips and 50 self-reporting trips. These are different collection methods.

* Every set has one global branchline composition with 100% proportion, length and MON leader material.
* Lengths range from 1.5 to 17.1 m; separate leader length is populated on 147 of 461 compositions.
* The 209,430 individual branchline records have no populated branchline/leader lengths or leader material.
* Global composition is real data; translating it into ROS section configuration still requires Pascal's review.

## Agreed minimal export

Export only the trip ID and branchline configuration ID, with one row per distinct pair.

Philippe's query supplies the composition identifier through the set and activity links to the trip.

Exclude missing composition IDs from this configuration export; do not create a configuration from a null left join.

The configuration ID satisfies the form's minimum-information rule; section fields can remain empty.

ROS permits a configuration without section rows, provided its required gear-specification parent exists.

Map source IDs to ROS integer keys and configuration numbers during import; do not insert ObServe IDs as integers.

This is structural compatibility, not an executed import validation. IRD must confirm section-detail availability.
