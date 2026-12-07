# LL 07 G-CONFIG-MITIGATION-DEVICES mapping


## Scope

Trip-level tori-line details and other mitigation-device configuration.

ROS LL **4.2.0**: **17 fields**, including **6 mandatory fields**.

Initial review recorded. Source coverage, equipment applicability and row presence remain open.

Use [the sheet index](https://ultreia-io.github.io/ros.form.observe/ll-sheet-reviews.html) and [export design](https://ultreia-io.github.io/ros.form.observe/export-design.html) for context.

## Database destination and import obligation

[Database review](https://ultreia-io.github.io/ros.form.observe/ll-database-import.html#g-config-mitigation-devices) records this sheet's tables and dependencies.

**Empty sheet, structurally: Yes.** See the linked database review for the conditions.

## Mandatory fields first

`ros.form.model/inst/models/4.2.0/ll-form.yaml` defines these names, types and requirements.

**M** means `mandatory: true`; **O** means `mandatory` is omitted and defaults to false.

First establish a source or an agreed reporting rule for every mandatory field.

| ROS field                                       | Required | Type    | ROS catalogue / fixed values           |
| ----------------------------------------------- | -------- | ------- | -------------------------------------- |
| `observed_trip_id`                              | M        | string  | —                                      |
| `tori_line_details_tori_line_length_m`          | M        | number  | —                                      |
| `tori_line_details_streamer_type`               | M        | string  | `refs_fishery.streamer_types` / `code` |
| `tori_line_details_streamer_line_length_max_m`  | M        | number  | —                                      |
| `tori_line_details_streamer_number_per_line`    | M        | integer | —                                      |
| `tori_line_details_tori_line_attached_height_m` | M        | number  | —                                      |

<details>
<summary>Optional fields (11)</summary>

| ROS field                                           | Required | Type    | ROS catalogue / fixed values               |
| --------------------------------------------------- | -------- | ------- | ------------------------------------------ |
| `tori_line_details_streamer_reach_surface`          | O        | string  | `refs_data.logical_responses` / `code`     |
| `tori_line_details_streamer_line_length_min_m`      | O        | number  | —                                          |
| `tori_line_details_distance_between_streamers_m`    | O        | number  | —                                          |
| `tori_line_details_towed_objects_type`              | O        | string  | —                                          |
| `tori_line_details_towed_objects_number`            | O        | integer | —                                          |
| `tori_line_details_tori_line_sketch_in_trip_report` | O        | string  | `refs_data.logical_responses` / `code`     |
| `other_mitigation_devices_device_1`                 | O        | string  | `refs_fishery.mitigation_devices` / `code` |
| `other_mitigation_devices_device_2`                 | O        | string  | `refs_fishery.mitigation_devices` / `code` |
| `other_mitigation_devices_device_3`                 | O        | string  | `refs_fishery.mitigation_devices` / `code` |
| `other_mitigation_devices_device_4`                 | O        | string  | `refs_fishery.mitigation_devices` / `code` |
| `other_mitigation_devices_device_5`                 | O        | string  | `refs_fishery.mitigation_devices` / `code` |

</details>

Parent: **O-INFO**, linked through `observed_trip_id`.

## Source candidates

* Set-to-mitigation references can establish recorded mitigation categories.
* Tori-line dimensions, streamer design, sketches and towed-object details need additional evidence.

## Philippe’s existing export

* The trip query returns NULL for its tori-line and other-device columns.
* The 4.2.0 model includes a sketch field absent from that legacy selection.

## Questions for the sheet review

Apply the shared [row-presence review](https://ultreia-io.github.io/ros.form.observe/09-database-import.html#sheet-row-presence) to this sheet.

Distinguish mandatory fields in a reported row from any requirement to create that row.

1. Identify sources for the six mandatory fields, including the trip ID, and clarify equipment applicability.
2. Separate trip-level equipment configuration from set-level deployment observations.
3. Agree device and streamer correspondences after source coverage is established.
4. Determine whether a row is required when no tori line is fitted or its details are unavailable.

All decisions remain open. No level 1 or level 2 mapping is fixed by this preparation.

## Evidence

Philippe sources refer to `ros_ll_iotc_v2.1`; R line numbers refer to `r-script/ros_ll_iotc_v2.1.R`.

R lines 404-431; trip query mitigation configuration section.

* `sql-queries/observe_ll_trip.sql`

Source field candidates use ObServe 10.0 and the current four-sheet intermediate model.

See the [catalogue correspondence inventory](https://ultreia-io.github.io/ros.form.observe/ll-reference-correspondences.html) for catalogue issues.

## Working analysis: exportable data without assumptions

This is a proposed scope based on recorded facts and justified conversions. Existing decisions above still apply.

The live-data check below measures this selection. Missing required values and reporting rules remain unresolved.

### What can be populated

* Retain the shared trip ID and recorded mitigation categories as source evidence.
* Map an other-device code only where the recorded category identifies the same ROS device.
* Keep set-level use separate from the trip-level device configuration requested here.

### What stays unresolved

* Category membership supplies neither tori-line dimensions nor streamer type, count or attachment height.
* No measured source has yet been established for the five required equipment details.
* Leave optional measurements, sketches and towed-object details empty without supporting observations.
* Do not infer absent equipment from an empty association or invent configuration details from typical practice.

### Complete-row assessment

A complete row is not established: the mandatory tori-line details need a source or a reporting-policy decision.

Database omission is possible. Emmanuel must clarify reporting when equipment is absent or its details are unknown.

## Live-data check: 2025 selection

[Measured scope and evidence](https://ultreia-io.github.io/ros.form.observe/ll-live-data-coverage.html): 67 trips, 461 sets and 8,703 catch rows.

The scope includes 17 observer-monitored trips and 50 self-reporting trips. These are different collection methods.

* The set-to-mitigation association contains no rows for the selected trips or the wider five-programme scope.
* This supplies no tori-line dimensions or configuration evidence, and does not establish equipment absence.
* The five required device details remain unsupported by the sources inspected here.

## Agreed export scope

Leave G-CONFIG-MITIGATION-DEVICES without data rows for the current export; no ID-only placeholder row.

An ID-only row lacks five mandatory configuration values and violates the form's required-field rules.

Omitting the row avoids generating an incomplete record; this is a validation requirement, not a display preference.

No usable tori-line configuration details were found in the inspected sources; this does not prove device absence.

Philippe instead writes trip IDs with NULL device details. His code does not leave the sheet entirely empty.

The database permits omission. Empty-sheet acceptance by the form validator is confirmed by the project owner.

## ObServe tori-line check

The ObServe 10.0 schema and model contain no dedicated tori-line configuration table or fields identified by this review.

The frozen IRD catalogue contains mitigation type `08`, "Tori lines", linked to fishing sets in observation and logbook.

This records a mitigation category, not line length, streamer type, streamer length/count or attachment height.

No matching tori-line equipment or characteristics were found in the inspected frozen equipment references.

Generic equipment measurement structures exist, but do not establish a populated mapping for these five values.

[Discussion with IRD](https://ultreia-io.github.io/ros.form.observe/ird-discussion.html) asks about observer records and an ObServe model extension.
