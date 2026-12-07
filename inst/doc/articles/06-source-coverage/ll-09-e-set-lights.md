# LL 09 E-SET-LIGHTS mapping


## Scope

Light type, colour and number for each set.

ROS LL **4.2.0**: **5 fields**, including **5 mandatory fields**.

Initial source review recorded. Count rules and code conversions remain subject to agreement.

Use [the sheet index](https://ultreia-io.github.io/ros.form.observe/ll-sheet-reviews.html) and [export design](https://ultreia-io.github.io/ros.form.observe/export-design.html) for context.

## Database destination and import obligation

[Database review](https://ultreia-io.github.io/ros.form.observe/ll-database-import.html#e-set-lights) records this sheet's tables and dependencies.

**Empty sheet, structurally: Yes.** See the linked database review for the conditions.

## Mandatory fields first

`ros.form.model/inst/models/4.2.0/ll-form.yaml` defines these names, types and requirements.

**M** means `mandatory: true`; **O** means `mandatory` is omitted and defaults to false.

First establish a source or an agreed reporting rule for every mandatory field.

| ROS field          | Required | Type    | ROS catalogue / fixed values          | Source candidate                                | Assessment                                                                          |
| ------------------ | -------- | ------- | ------------------------------------- | ----------------------------------------------- | ----------------------------------------------------------------------------------- |
| `observed_trip_id` | M        | string  | —                                     | `set.activity -> activity.trip`                 | Reuse the trip ID rule shared with O-INFO and E-SET.                                |
| `set_id`           | M        | string  | —                                     | `set.topiaId`                                   | Reuse the E-SET ID; do not independently renumber lights.                           |
| `type`             | M        | string  | `refs_fishery.light_types` / `code`   | `set.lightsticksType`                           | Resolve topiaId through the source catalogue, then recode; mixed type remains open. |
| `colour`           | M        | string  | `refs_fishery.light_colours` / `code` | `set.lightsticksColor`                          | Resolve topiaId, then recode; other, mixed and unknown must be distinguished.       |
| `number_of_lights` | M        | integer | —                                     | `lightsticksPerBasketCount * totalBasketsCount` | Existing SQL derivation; confirm its meaning and missing-value policy.              |

This sheet has no optional fields in the 4.2.0 model.

Parent: **E-SET**, linked through `observed_trip_id`, `set_id`.

## Source coverage

The current set extraction already includes both reference IDs and both inputs used to calculate the count.

No extra source table is needed for this initial mapping. Source presence does not prove populated observations.

In ObServe 10.0, these four columns on `ll_observation.fishingSet` are nullable.

The reviewed observation table has no separate `totalLightsticksCount` column; the logbook model is a different source.

The count formula assumes that the recorded lights-per-basket value applies to the baskets included in the total.

If either operand is NULL, Philippe's SQL produces NULL. Missing values must not silently become zero.

The ObServe observation editor enables type and colour only when lights per basket is positive.

This supports distinguishing confirmed absence from unavailable information; it does not establish export rules.

The source stores one type and one colour per set, with explicit mixed categories in its code lists.

ROS keys a light row by trip, set, type and colour. Splitting a mixed source category needs counts for each combination.

Those counts cannot be recovered from the four extracted fields alone.

No trip observations were queried; actual field completeness and use of mixed categories remain unmeasured.

## Catalogue correspondences

The frozen IRD catalogue has three light types and nine colours; ROS has four types and five colours.

The following candidates use the catalogue codes and names, not technical ObServe IDs.

| Source entries             | ROS candidate          | Assessment                                                             |
| -------------------------- | ---------------------- | ---------------------------------------------------------------------- |
| Types `CH`, `EL`           | `CL`, `EL`             | Names agree: chemical and electrical.                                  |
| Type `MX`                  | Legacy `OT`            | Mixed chemical/electrical; a single other row loses detail.            |
| Colours `B`, `G`, `R`, `Y` | `BU`, `GR`, `RD`, `YL` | Names agree: blue, green, red and yellow.                              |
| Colours `O`, `P`, `W`      | Legacy `OT`            | Known orange, pink and white; other is a candidate to confirm.         |
| Colour `VAR`               | Legacy `OT`            | Mixed colours; no per-colour count is provided by these source fields. |
| Colour `UNK`               | Unresolved             | Unknown is not the same information as a known other colour.           |

ROS light colours contain no dedicated unknown code in the inspected snapshot; agree an accepted representation.

Some ROS colour descriptions disagree with their code/name pairs; log this under Reference Data quality review.

Specifically, the descriptions for OT, RD and YL do not match their names in the inspected catalogue.

## Philippe’s existing export

SQL obtains source catalogue codes and calculates lights per basket multiplied by the total number of baskets.

R maps chemical to CL, electrical to EL, and mixed type to OT.

It maps blue, green, red and yellow directly; orange, pink, white, mixed and unknown all become OT.

Unmatched types or colours become NA. The missing-value checks print rows but do not reject or remove them.

Only membership in the selected E-SET IDs filters light rows; there is no zero-light filter in this block.

The SQL also joins branchline compositions. Multiple compositions can therefore repeat a set's light data.

The lights block does not deduplicate these rows; the new set extraction does not include that composition join.

Preserve the ROS trip/set/type/colour key without duplicating counts or inventing a mixed-category breakdown.

## Questions for the sheet review

1. Confirm that lights per basket multiplied by total baskets represents the reported number of lights for the set.
2. Distinguish zero lights, a missing count, and a positive count with missing type or colour.
3. Agree simple recodes and treatment of known other colours, mixed values and unknown colour.
4. Decide how mixed types/colours are represented when counts by combination are unavailable.
5. Clarify reporting requirements with Emmanuel; database omission is already structurally permitted.

All decisions remain open. No level 1 or level 2 mapping is fixed by this preparation.

## Evidence

Philippe sources refer to `ros_ll_iotc_v2.1`; R line numbers refer to `r-script/ros_ll_iotc_v2.1.R`.

R lines 528-565; `sql-queries/observe_ll_set.sql` lines 47-50 and 90-92.

Current extraction: `inst/10.0/ll/sql/ll_observation.fishingSet.sql`.

It includes the count inputs, reference IDs and activity link.

Source model: `inst/10.0/ll/form.yaml`, set fields.

ObServe DDL: `empty-schema-PG.sql` in the 10.0 migration, line 115 (`ll_observation.fishingSet`).

Editor evidence: observation `FishingSetUI.jcss`, lines 60-65, in the LL datasource editor module.

IRD snapshot: `20261112T184113Z`, tables `ll_common.lightstickstype` and `ll_common.lightstickscolor`.

ROS snapshot: `code_lists--b7c000cba93d`, tables `refs_fishery.light_types` and `refs_fishery.light_colours`.

See the [catalogue correspondence inventory](https://ultreia-io.github.io/ros.form.observe/ll-reference-correspondences.html) for catalogue issues.

## Working analysis: exportable data without assumptions

This is a proposed scope based on recorded facts and justified conversions. Existing decisions above still apply.

The live-data check below measures this selection. Missing required values and reporting rules remain unresolved.

### What can be populated

* Retain the verified trip/set IDs and the actual recorded light type and colour.
* Simple candidates are CH to CL, EL to EL, and B/G/R/Y to BU/GR/RD/YL, subject to matching their definitions.
* Use lights per basket times basket count only if those values describe the actual distribution for the whole set.
* Calculate from set-level inputs once, without multiplying counts through composition joins.

### What stays unresolved

* A mixed type or colour does not give separate counts for each ROS type/colour combination.
* Do not replace a missing factor by zero or divide a mixed total arbitrarily.
* An unknown colour is not a known Other colour; the target snapshot provides no generic unknown-colour code.

### Complete-row assessment

The five required values can be supplied for simple recorded categories once the count's meaning is confirmed.

Mixed, unknown or incomplete records still need a reporting rule; complete coverage has not been demonstrated.

## Live-data check: 2025 selection

[Measured scope and evidence](https://ultreia-io.github.io/ros.form.observe/ll-live-data-coverage.html): 67 trips, 461 sets and 8,703 catch rows.

The scope includes 17 observer-monitored trips and 50 self-reporting trips. These are different collection methods.

* Light type and colour are populated for 457 of 461 sets; lights-per-basket and basket counts exist for all.
* Four sets record zero lights per basket. Verify consistency and meaning before deciding row presence.
* Population alone does not validate the count formula or resolve mixed and unknown categories.
