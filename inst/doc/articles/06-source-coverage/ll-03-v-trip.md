# LL 03 V-TRIP mapping


## Scope

Vessel departure and return locations and dates.

ROS LL **4.2.0**: **11 fields**, including **1 mandatory fields**.

Review in progress. Source candidates and legacy behaviour remain subject to review.

Use [the sheet index](https://ultreia-io.github.io/ros.form.observe/ll-sheet-reviews.html) and [export design](https://ultreia-io.github.io/ros.form.observe/export-design.html) for context.

## Database destination and import obligation

[Database review](https://ultreia-io.github.io/ros.form.observe/ll-database-import.html#v-trip) records this sheet's tables and dependencies.

**Empty sheet, structurally: Yes.** See the linked database review for the conditions.

## Mandatory fields first

`ros.form.model/inst/models/4.2.0/ll-form.yaml` defines these names, types and requirements.

**M** means `mandatory: true`; **O** means `mandatory` is omitted and defaults to false.

First establish a source or an agreed reporting rule for every mandatory field.

| ROS field          | Required | Type   | ROS catalogue / fixed values |
| ------------------ | -------- | ------ | ---------------------------- |
| `observed_trip_id` | M        | string | —                            |

<details>
<summary>Optional fields (10)</summary>

| ROS field                         | Required | Type      | ROS catalogue / fixed values    |
| --------------------------------- | -------- | --------- | ------------------------------- |
| `vessel_departure_port_country`   | O        | string    | `refs_admin.countries` / `code` |
| `vessel_departure_port_port`      | O        | string    | `refs_admin.ports` / `code`     |
| `vessel_departure_port_latitude`  | O        | latitude  | —                               |
| `vessel_departure_port_longitude` | O        | longitude | —                               |
| `vessel_departure_date_time`      | O        | datetime  | —                               |
| `vessel_return_port_country`      | O        | string    | `refs_admin.countries` / `code` |
| `vessel_return_port_port`         | O        | string    | `refs_admin.ports` / `code`     |
| `vessel_return_port_latitude`     | O        | latitude  | —                               |
| `vessel_return_port_longitude`    | O        | longitude | —                               |
| `vessel_return_date_time`         | O        | datetime  | —                               |

</details>

Parent: **O-INFO**, linked through `observed_trip_id`.

## Source candidates

* The trip sheet supplies startDate, endDate, departureHarbour and landingHarbour.
* Harbour and country references provide port codes, country codes and harbour coordinates.

## Philippe’s existing export

* The R code reuses the trip query and inserts fixed times into the two date-only values.
* Ports are reformatted by inserting a space in the LOCODE.

## Agreed rule: vessel departure and return times

Use fixed times with the vessel trip dates when exporting V-TRIP:

* `vessel_departure_date_time`: `trip.startDate` at **00:00 UTC**.
* `vessel_return_date_time`: `trip.endDate` at **23:59 UTC**.

The fixed times complete the date-only source values for reporting.

This decision applies to V-TRIP; the separate O-INFO observer-date decision remains open.

## Questions for the sheet review

Resolve mandatory-field coverage first; review optional information afterwards.

Identify any at-sea departure or return cases outside the harbour-based source coverage.

## Evidence

Philippe sources refer to `ros_ll_iotc_v2.1`; R line numbers refer to `r-script/ros_ll_iotc_v2.1.R`.

R lines 231-262; trip query date and harbour columns.

* `sql-queries/observe_ll_trip.sql`

Source field candidates use ObServe 10.0 and the current four-sheet intermediate model.

See the [catalogue correspondence inventory](https://ultreia-io.github.io/ros.form.observe/ll-reference-correspondences.html) for catalogue issues.

## Working analysis: exportable data without assumptions

This is a proposed scope based on recorded facts and justified conversions. Existing decisions above still apply.

The live-data check below measures this selection. Missing required values and reporting rules remain unresolved.

### What can be populated

* Retrieve departure and landing harbour, their country, and the recorded vessel trip dates.
* Match ports by verified UN/LOCODE correspondence and countries by their actual codes.
* Report harbour coordinates as port coordinates when the linked reference identifies that port.

### Explicit convention already agreed

Use departure at 00:00 UTC and return at 23:59 UTC as reporting conventions for the date-only trip fields.

### What stays unresolved

* Do not derive at-sea locations from port coordinates or invent a port for a missing harbour link.
* Leave optional values empty when a reference cannot be matched or the endpoint is not established.

### Complete-row assessment

Only the shared trip ID is mandatory. A row can contain just the supported optional values and the agreed times.

## Live-data check: 2025 selection

[Measured scope and evidence](https://ultreia-io.github.io/ros.form.observe/ll-live-data-coverage.html): 67 trips, 461 sets and 8,703 catch rows.

The scope includes 17 observer-monitored trips and 50 self-reporting trips. These are different collection methods.

* Both port links, their LOCODEs and their coordinates are populated on all 67 trips.
* These are usable source values for port matching; correspondence to the ROS registry still needs confirmation.
* Retain the agreed 00:00/23:59 convention. Recorded dates do not establish a time-zone convention.
