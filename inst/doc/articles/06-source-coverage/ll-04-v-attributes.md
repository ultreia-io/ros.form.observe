# LL 04 V-ATTRIBUTES mapping


## Scope

Vessel dimensions, machinery, preservation, storage, electronics and waste management.

ROS LL **4.2.0** has **41 fields**. The trip ID is the only mandatory field.

Use [the sheet index](https://ultreia-io.github.io/ros.form.observe/ll-sheet-reviews.html) and [export design](https://ultreia-io.github.io/ros.form.observe/export-design.html) for context.

## Agreed export scope

Write one row per trip. Use the ObServe vessel record to fill gross tonnage, length overall,
hull material, main engine make and main engine power in kW. Leave the other fields blank.

See [the export decisions](https://ultreia-io.github.io/ros.form.observe/ll-export-decisions.html#v-attributes) for the sources and conversions.

## Database destination and import obligation

[Database review](https://ultreia-io.github.io/ros.form.observe/ll-database-import.html#v-attributes) records this sheet's tables and dependencies.

**Empty sheet, structurally: Yes.** See the linked database review for the conditions.

## Mandatory fields first

`ros.form.model/inst/models/4.2.0/ll-form.yaml` defines these names, types and requirements.

**M** means `mandatory: true`; **O** means `mandatory` is omitted and defaults to false.

The model marks `observed_trip_id` as mandatory.

| ROS field          | Required | Type   | ROS catalogue / fixed values |
| ------------------ | -------- | ------ | ---------------------------- |
| `observed_trip_id` | M        | string | —                            |

<details>
<summary>Optional fields (40)</summary>

| ROS field                                              | Required | Type    | ROS catalogue / fixed values                      |
| ------------------------------------------------------ | -------- | ------- | ------------------------------------------------- |
| `vessel_attributes_gross_tonnage`                      | O        | integer | —                                                 |
| `vessel_attributes_loa_m`                              | O        | number  | —                                                 |
| `vessel_attributes_hull_material`                      | O        | string  | `refs_fishery.hull_material_types` / `code`       |
| `vessel_attributes_main_engine_1_make`                 | O        | string  | —                                                 |
| `vessel_attributes_main_engine_1_power_value`          | O        | integer | —                                                 |
| `vessel_attributes_main_engine_1_power_unit`           | O        | string  | Allowed: `kW`, `hp`, `bhp`                        |
| `vessel_attributes_main_engine_2_make`                 | O        | string  | —                                                 |
| `vessel_attributes_main_engine_2_power_value`          | O        | integer | —                                                 |
| `vessel_attributes_main_engine_2_power_unit`           | O        | string  | Allowed: `kW`, `hp`, `bhp`                        |
| `vessel_attributes_fish_storage_capacity_m3`           | O        | number  | —                                                 |
| `vessel_attributes_fish_preservation_methods_method_1` | O        | string  | `refs_fishery.fish_preservation_methods` / `code` |
| `vessel_attributes_fish_preservation_methods_method_2` | O        | string  | `refs_fishery.fish_preservation_methods` / `code` |
| `vessel_attributes_fish_preservation_methods_method_3` | O        | string  | `refs_fishery.fish_preservation_methods` / `code` |
| `vessel_attributes_fish_preservation_methods_method_4` | O        | string  | `refs_fishery.fish_preservation_methods` / `code` |
| `vessel_attributes_fish_storage_types_type_1`          | O        | string  | `refs_fishery.fish_storage_types` / `code`        |
| `vessel_attributes_fish_storage_types_type_2`          | O        | string  | `refs_fishery.fish_storage_types` / `code`        |
| `vessel_attributes_fish_storage_types_type_3`          | O        | string  | `refs_fishery.fish_storage_types` / `code`        |
| `vessel_attributes_autonomy_range_value`               | O        | number  | —                                                 |
| `vessel_attributes_autonomy_range_unit`                | O        | string  | Allowed: `days`, `nm`                             |
| `vessel_electronics_gnss`                              | O        | string  | `refs_data.logical_responses` / `code`            |
| `vessel_electronics_vms`                               | O        | string  | `refs_data.logical_responses` / `code`            |
| `vessel_electronics_ais`                               | O        | string  | `refs_data.logical_responses` / `code`            |
| `vessel_electronics_radars`                            | O        | string  | `refs_data.logical_responses` / `code`            |
| `vessel_electronics_track_plotter`                     | O        | string  | `refs_data.logical_responses` / `code`            |
| `vessel_electronics_depth_sounder`                     | O        | string  | `refs_data.logical_responses` / `code`            |
| `vessel_electronics_sonar`                             | O        | string  | `refs_data.logical_responses` / `code`            |
| `vessel_electronics_doppler_current_meter`             | O        | string  | `refs_data.logical_responses` / `code`            |
| `vessel_electronics_xbt`                               | O        | string  | `refs_data.logical_responses` / `code`            |
| `vessel_electronics_vhf_radios`                        | O        | string  | `refs_data.logical_responses` / `code`            |
| `vessel_electronics_hf_radios`                         | O        | string  | `refs_data.logical_responses` / `code`            |
| `vessel_electronics_satcom`                            | O        | string  | `refs_data.logical_responses` / `code`            |
| `vessel_electronics_fis`                               | O        | string  | `refs_data.logical_responses` / `code`            |
| `waste_management_details_1_category_1`                | O        | string  | `refs_fishery.waste_categories` / `code`          |
| `waste_management_details_1_storage_disposal_method_1` | O        | string  | `refs_fishery.waste_disposal_methods` / `code`    |
| `waste_management_details_2_category_2`                | O        | string  | `refs_fishery.waste_categories` / `code`          |
| `waste_management_details_2_storage_disposal_method_2` | O        | string  | `refs_fishery.waste_disposal_methods` / `code`    |
| `waste_management_details_3_category_3`                | O        | string  | `refs_fishery.waste_categories` / `code`          |
| `waste_management_details_3_storage_disposal_method_3` | O        | string  | `refs_fishery.waste_disposal_methods` / `code`    |
| `waste_management_details_4_category_4`                | O        | string  | `refs_fishery.waste_categories` / `code`          |
| `waste_management_details_4_storage_disposal_method_4` | O        | string  | `refs_fishery.waste_disposal_methods` / `code`    |

</details>

Parent: **O-INFO**, linked through `observed_trip_id`.

## ObServe source

`common.vessel` provides the exported attributes. Hull material and engine make use their
linked catalogue entries.

## Philippe’s existing export

* Several equipment flags are fixed; VMS is inferred from vessel length.
* Second-engine, preservation, storage, autonomy and waste fields are returned as NULL.
* Engine power uses powerCv with a fixed HP unit; the target unit enum is kW, hp or bhp.

## Deferred ROS database consolidation

Consolidate vessel attributes in the ROS database from RAV separately from the ObServe workbook export.

Future consolidation will require a review of RAV field coverage, units, freshness and vessel matching.

## Evidence

Philippe sources refer to `ros_ll_iotc_v2.1`; R line numbers refer to `r-script/ros_ll_iotc_v2.1.R`.

R lines 264-334; vessel query V-ATTRIBUTES section.

* `sql-queries/observe_ll_vessel.sql`

Source field candidates use ObServe 10.0 and the current four-sheet intermediate model.

See the [catalogue correspondence inventory](https://ultreia-io.github.io/ros.form.observe/ll-reference-correspondences.html) for catalogue issues.

## Live-data check: 2025 selection

[Measured scope and evidence](https://ultreia-io.github.io/ros.form.observe/ll-live-data-coverage.html): 67 trips, 461 sets and 8,703 catch rows.

The scope includes 17 observer-monitored trips and 50 self-reporting trips. These are different collection methods.

This earlier check did not profile optional vessel attributes.
