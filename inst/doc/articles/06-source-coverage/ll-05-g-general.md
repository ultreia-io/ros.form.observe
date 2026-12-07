# LL 05 G-GENERAL mapping


## Scope

Trip-level special equipment and machinery.

ROS LL **4.2.0**: **4 fields**, including **4 mandatory fields**.

Initial review recorded. Equipment mappings and delivery levels remain open.

Use [the sheet index](https://ultreia-io.github.io/ros.form.observe/ll-sheet-reviews.html) and [export design](https://ultreia-io.github.io/ros.form.observe/export-design.html) for context.

## Database destination and import obligation

[Database review](https://ultreia-io.github.io/ros.form.observe/ll-database-import.html#g-general) records this sheet's tables and dependencies.

**Empty sheet, structurally: Yes, with a parent record if needed.** See the linked database review for the conditions.

## Mandatory fields first

`ros.form.model/inst/models/4.2.0/ll-form.yaml` defines these names, types and requirements.

**M** means `mandatory: true`; **O** means `mandatory` is omitted and defaults to false.

First establish a source or an agreed reporting rule for every mandatory field.

| ROS field                                             | Required | Type   | ROS catalogue / fixed values           |
| ----------------------------------------------------- | -------- | ------ | -------------------------------------- |
| `observed_trip_id`                                    | M        | string | —                                      |
| `special_equipment_or_machinery_line_setter_shooter`  | M        | string | `refs_data.logical_responses` / `code` |
| `special_equipment_or_machinery_line_hauler`          | M        | string | `refs_data.logical_responses` / `code` |
| `special_equipment_or_machinery_bait_casting_machine` | M        | string | `refs_data.logical_responses` / `code` |

This sheet has no optional fields in the 4.2.0 model.

Parent: **O-INFO**, linked through `observed_trip_id`.

## Source candidates

* The set sheet contains shooterUsed; mitigation types include line-shooter and bait-casting categories.
* Additional vessel equipment evidence may be relevant to trip-level machinery availability.

## Philippe’s existing export

* The trip query fixes line-setter/shooter to FALSE, line-hauler to TRUE and bait-casting machine to FALSE.

## Review position

Missing equipment information may use the appropriate ROS missing-data code.

* `NAV`: the information was not collected.
* `UNK`: the information could not be determined or observed at collection time.

The choice for each source case and the rules for deriving trip-level responses remain open.

## Questions for the sheet review

Review all sheets before consolidating the questions to raise with Emmanuel (IOTC).

1. Distinguish equipment present on the trip from equipment used during an individual set.
2. Agree how set observations support a trip-level response.
3. Determine which missing-data code is justified for each source case.
4. Establish reliable evidence for the line hauler and bait-casting machine.

The missing-data principle is accepted; equipment mappings and level 1 / level 2 scope remain open.

## Evidence

Philippe sources refer to `ros_ll_iotc_v2.1`; R line numbers refer to `r-script/ros_ll_iotc_v2.1.R`.

R lines 336-350; trip query G-GENERAL section.

* `sql-queries/observe_ll_trip.sql`

Source field candidates use ObServe 10.0 and the current four-sheet intermediate model.

See the [catalogue correspondence inventory](https://ultreia-io.github.io/ros.form.observe/ll-reference-correspondences.html) for catalogue issues.

Missing-data definitions come from `refs_data.logical_responses` in the frozen ROS code-list catalogue.

## Working analysis: exportable data without assumptions

This is a proposed scope based on recorded facts and justified conversions. Existing decisions above still apply.

The live-data check below measures this selection. Missing required values and reporting rules remain unresolved.

### What can be populated

* Retain positive, recorded use of a shooter or bait-casting device as evidence about that trip's equipment.
* Report TRUE only after confirming that the source device and the ROS equipment have the same meaning.
* Use NAV or UNK only when the relevant absence-of-information reason is established and the field permits it.

### What stays unresolved

* An unused device or empty mitigation selection does not establish that equipment was absent from the vessel.
* A default-false source flag is not by itself a documented negative observation.
* No direct line-hauler evidence has been established; do not retain Philippe's constant TRUE.

### Complete-row assessment

All three equipment responses are mandatory. Equipment identity, positive evidence and missing-data policy remain gates.

## Live-data check: 2025 selection

[Measured scope and evidence](https://ultreia-io.github.io/ros.form.observe/ll-live-data-coverage.html): 67 trips, 461 sets and 8,703 catch rows.

The scope includes 17 observer-monitored trips and 50 self-reporting trips. These are different collection methods.

* Shooter use is recorded on 21 sets: one OB set and 20 SR sets.
* Those positive flags are evidence of use, subject to matching the source device to the ROS equipment.
* No selected mitigation categories were found; this does not establish absence of bait-casting equipment.
* Line-hauler evidence and missing-information responses remain unresolved.
