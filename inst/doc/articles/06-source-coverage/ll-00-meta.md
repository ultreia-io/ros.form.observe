# LL 00 META mapping


## Scope

Reporting metadata, form identity and reporting authority.

ROS LL **4.2.0**: **12 fields**, including **11 mandatory fields**.

The batch YAML supplies META values shared by all trip forms. The template supplies the form identifier and revision.

Use [the sheet index](https://ultreia-io.github.io/ros.form.observe/ll-sheet-reviews.html) and [export design](https://ultreia-io.github.io/ros.form.observe/export-design.html) for context.

## Database entry point

META introduces `ros_common.observation_dataset`, then `ros_common.trip` through its dataset FK.

[Database review](https://ultreia-io.github.io/ros.form.observe/ll-database-import.html#meta) records the entry point and its required database links.

Metadata is required for a new dataset; detailed input rules remain deferred.

## Mandatory fields first

`ros.form.model/inst/models/4.2.0/ll-form.yaml` defines these names, types and requirements.

**M** means `mandatory: true`; **O** means `mandatory` is omitted and defaults to false.

First establish a source or an agreed reporting rule for every mandatory field.

| ROS field                   | Required | Type    | ROS catalogue / fixed values         |
| --------------------------- | -------- | ------- | ------------------------------------ |
| `form_identifier`           | M        | string  | Allowed: `ROS-LL`                    |
| `form_revision`             | M        | string  | Allowed: `4.2.0`                     |
| `liaison_officer_full_name` | M        | string  | `ros_meta.focal_point` / `full_name` |
| `liaison_officer_email`     | M        | email   | `ros_meta.focal_point` / `email`     |
| `organisation_name`         | M        | string  | —                                    |
| `finalisation_date`         | M        | date    | —                                    |
| `submission_date`           | M        | date    | —                                    |
| `reporting_year`            | M        | integer | —                                    |
| `reporting_entity`          | M        | string  | `refs_admin.entities` / `code`       |
| `reporting_country_code`    | M        | string  | `refs_admin.countries` / `code`      |
| `data_source`               | M        | string  | `refs_data.data_sources_ro` / `code` |

<details>
<summary>Optional fields (1)</summary>

| ROS field            | Required | Type  | ROS catalogue / fixed values |
| -------------------- | -------- | ----- | ---------------------------- |
| `organisation_email` | O        | email | —                            |

</details>

## Source candidates

* The export preserves the form identifier and revision from the selected ROS template.
* Reporting contacts, organisation and submission details require explicit export metadata.
* Reporting data source is supplied with the common metadata; no trip-based derivation is agreed.

## Philippe’s existing export

* The R script sets metadata from configuration, fixed values and the current date; there is no META SQL query.
* Its comments field is not an active field in the 4.2.0 model reviewed here.

## Deferred questions for the sheet review

Resolve mandatory-field coverage first; review optional information afterwards.

1. Confirm registry correspondence and validation for the user-supplied liaison-officer details.
2. Agree reporting year and entity when a complete exported trip crosses a calendar boundary.
3. Distinguish finalisation and submission dates from an automatic export execution date.

The metadata input source is agreed; field-level review and delivery levels remain deferred.

## Evidence

Philippe sources refer to `ros_ll_iotc_v2.1`; R line numbers refer to `r-script/ros_ll_iotc_v2.1.R`.

R lines 89-101; configuration lines 44-50.

Source field candidates use ObServe 10.0 and the current four-sheet intermediate model.

See the [catalogue correspondence inventory](https://ultreia-io.github.io/ros.form.observe/ll-reference-correspondences.html) for catalogue issues.
