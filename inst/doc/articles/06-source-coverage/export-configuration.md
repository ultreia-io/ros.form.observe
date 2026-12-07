# LL exporter configuration draft

The draft covers all **19 sheets and 285 fields** in ROS LL 4.2.0, using the ObServe 10.0 LL source model.

[Download export.yaml](https://ultreia-io.github.io/ros.form.observe/10.0/ll/4.2.0/export.yaml).

The configuration uses `form.tools` export schema `1.0.0`. The ROS callback implementations are a separate step.

## Location and responsibility

```text
inst/10.0/ll/
  form.yaml
  catalogues-configuration.yaml
  sql/
  4.2.0/
    mapping.yaml
    export.yaml
```

`form.yaml` describes source records and their parents. `catalogues-configuration.yaml` describes ObServe catalogues.

`mapping.yaml` declares catalogue correspondences. `export.yaml` declares target rows and field calculations.

The target model is `models/4.2.0/ll-form.yaml` from `ros.form.model`.

The export context supplies the source and target form models from the prepared inputs.

The context supplies the catalogue configurations as `observe` and `ros`.

These names bind the two configurations used by `mapping.yaml`; catalogue data remains outside this package.

No source table is renamed to its target. Target sheet and field names are the configuration entry points.

## Reading a field declaration

This entry copies a recorded value into its destination:

```yaml
sheets:
  E-SET:
    rows:
      rule: each_set
      inputs:
        records: {sheet: ll_observation.fishingSet, within: ll_common.trip}
    fields:
      number_total_hooks_set:
        rule: copy
        inputs:
          value: {field: totalHooksCount}
```

`rows` describes which source records produce target rows. `fields` describes values within each row.

`inputs` names the values supplied to a rule. A field input uses the sheet at
`rows.inputs.records.sheet` by default. Set `sheet` when the input reads another source sheet.

`parameters` contains explicit rule options. `note` records a missing decision or a reporting limitation.

| Status        | Meaning                                                              |
| ------------- | -------------------------------------------------------------------- |
| `specified`   | A concrete rule is proposed; data may still be missing or invalid.   |
| `pending`     | The source, semantics, correspondence or reporting decision is open. |
| `unavailable` | No usable source has been identified for this field.                 |
| `omitted`     | An explicit scope decision leaves this field or sheet empty.         |

A field defaults to `specified`. If it has no `rule`, the exporter looks for a callback registered
under the exact field name. The set counts, vessel flag and fishing master's nationality use this
convention. Shared field rules and active row rules name their callbacks explicitly. The exporter
checks the callback names when it prepares the plan.
Set `pending`, `unavailable`, or `omitted` explicitly.

Pass the export context's `row_rules` and `field_rules` separately to `form.tools::prepare_form_export()`.
Row rules are shared across gears. Field rules combine shared callbacks with those for the selected gear.

`export_ros_trip()` runs the prepared export plan and passes the assembled tables to
`finalize_ros_trip()`. The finalizer applies the rules in the export context in order.
Each rule takes the current export result and the export context and returns the updated result.

1. Look up the IOTC observer ID using the exported name.
2. Recover a missing IOTC vessel number using IMO or IRCS.
3. Copy fishing master details to the skipper fields.
4. Fill departure and return countries from the ROS port catalogue.
5. Build the final trip ID and update its keys across the ROS sheets.

Declare a field with no usable source as `{status: unavailable}`. The sheet article explains the source limitation.

An unresolved row rule or shared identity affects its dependent fields, even when their rules are specified.

Pending declarations must not activate provisional assumptions when a future engine reads the configuration.

`inputs: {}` makes an absent source explicit. It is not a request to populate a default value.

META uses `fields_from: meta` to fill one fixed block from the batch YAML by field name.
Its `preserve_fields` list keeps the form identifier and revision from the template.

## Source navigation

Every source sheet name includes its schema, for example `ll_observation.fishingSet`.

A binding without `within` refers to the current source row or its unique owning ancestor.

Owning paths come from `parent_key` in the source model. Missing or broken links remain unresolved.

For example, a set reaches its trip through `fishingSet.activity`, then `activity.trip`.

`within` selects related records owned by the named current row or ancestor, including indirect descendants.

It returns a collection, including an empty one. It must not select the first record or join unrelated collections.

A row rule retains its source keys. Grouping must retain all contributing records for later field rules and diagnostics.

The SSI rules receive `catch.branchline` as `branchline_id`. Their `branchline_fields` parameter lists the fields to read.

The callback follows `catch.branchline` to `branchline.topiaId`.

This optional link is not the catch's owning parent. A linked branchline must belong to the same source set.

No link means no individual branchline input; it must not silently select a set composition.

Model bindings use `model: target`; caller bindings use `input`. Neither claims an ObServe source sheet.

## Rules and catalogue correspondences

Each `rule` names a callback supplied by the caller. The callback notes below record the intended behavior.

The proposed callback receives named inputs, generic context and parameters, and returns one field result.

Context provides model relationships, source records, prepared catalogue lookups and shared exported identities.

Row callbacks return source-backed row contexts. They must not multiply animals through independent collection joins.

Result diagnostics distinguish missing input, no match, ambiguity and execution failure.

Preserve source keys, rule names and catalogue versions with every result.

The caller decides whether an unresolved result blocks a field, row or trip export.

The mapping uses the target field's declared catalogue lookup, including configured aliases and name matching.

`catalogue_mapping` delegates to `form.model` using `parameters.target` and the separate `mapping.yaml`.

Other callbacks may use those same lookups after calculations. An ambiguous lookup never chooses its first candidate.

Resolve only catalogue values present in the input. Initial CSVs cover 28 pairs from the saved 2020–2025 trips.

Additional catalogue candidates are separate in `correspondences-extended/`; `mapping.yaml` does not select them.

Unmapped values, ambiguous target codes and private registry identities still require decisions.

SSI interaction and leader material lack target-model catalogue bindings; their declared vocabulary still needs review.

Type, required-field, range and parent-link validation stays in the target form model and validation pipeline.

The exporter configuration does not duplicate minimum values, required flags or other target validation constraints.

### A calculation: lights

```yaml
number_of_lights:
  status: pending
  rule: light_total
  inputs:
    lights_per_basket: {sheet: ll_observation.fishingSet, field: lightsticksPerBasketCount}
    baskets: {sheet: ll_observation.fishingSet, field: totalBasketsCount}
  note: "Confirm the count applies to every basket; retain missing inputs."
```

This declares the calculation in the export configuration. The engine dispatches the named rule.

The rule remains pending because the meaning of the recorded count needs confirmation.

### A related-record rule: set targets

```yaml
target_species_species_1:
  status: pending
  rule: trip_targets
  inputs:
    targets: {sheet: ll_common.trip_species, field: species, within: ll_common.trip}
  parameters: {target: refs_biology.all_species, slot: 1}
```

Start from the current set, reach its trip, collect that trip's targets, then resolve their ROS species codes.

IRD must confirm that trip targets apply to each set. Ordering and overflow beyond four slots remain open.

### Hook lookups combine type and size

`hook_type_size` reads both `hooksComposition.hookType` and `hookSize` for the current composition.

It needs an agreed combined correspondence. Unknown sizes cannot become Philippe's fixed sizes.

### An individual rule: SSI leader material

`specimen_leader` first reads `tracelineType` from the catch's explicitly linked individual branchline.

Its set-composition input is declared separately. `allow_set_fallback: false` keeps that assumption inactive.

IRD must approve any fallback. Distinct materials are ambiguous; repeated equal materials alone are not.

### A catalogue-only calculation: ports

`harbour_port` converts the source harbour's `locode` using the ROS country prefix and looks up the
resulting code in the Ports list. An explicit harbour correspondence can resolve a port when that
conversion falls short. The final pass reads the country from the resolved port.

<details>
<summary>Shared identity and callback notes</summary>

```yaml
identities:
  trip:
    status: pending
    rule: trip_identity
    inputs:
      trip: {sheet: ll_common.trip, fields: [topiaId, startDate, observer, vessel]}
    note: "Agree ROS identifier components and accepted registry identities; never emit the raw trip ID as a ROS trip ID."
  set:
    status: specified
    rule: copy
    inputs:
      value: {sheet: ll_observation.fishingSet, field: topiaId}
  catch:
    status: specified
    rule: copy
    inputs:
      value: {sheet: ll_observation.catch, field: topiaId}
  configuration:
    status: specified
    rule: copy
    inputs:
      value: {sheet: ll_observation.branchlinesComposition, field: topiaId}
  specimen:
    status: pending
    rule: specimen_identity
    inputs:
      animal: {sheet: ll_observation.catch, fields: [topiaId, count]}
    note: "The source catch may represent several animals; individual identity and unmeasured-parent handling must be agreed."
rules:
  copy: "Copy the recorded scalar without substituting missing values or changing precision."
  input: "Read an explicit caller input; no implicit date, country, gear or reporting-year default."
  model_value: "Read the single allowed value of this field from the selected target model."
  unresolved: "Return an unresolved diagnostic with the candidate inputs; do not manufacture a value."
  omit: "Leave the field empty under an explicit scope decision; this does not mean zero or absence."
  identity: "Reuse the shared identity indexed by its source key; never allocate identifiers per target sheet."
  trip_identity: "Construct the ROS trip ID from accepted observer/vessel identities and trip date; format components remain open."
  specimen_identity: "Allocate a stable four-digit sequence per trip/set/catch, shared by measurements, SSI and tags."
  catalogue_mapping: "Resolve the input with mapping.yaml for the declared target table; preserve unresolved and ambiguous results."
  person_full_name: "Resolve common.person by topiaid and join the available name parts."
  vessel_identity: "Resolve common.vessel by topiaid and copy the requested ObServe vessel field."
  identification_flag_or_chartering_state: "Map common.vessel.flagcountry through the ROS country mapping."
  personnel_fishing_master_nationality: "Map the ObServe captain's country to a ROS country code."
  harbour_port: "Resolve the harbour LOCODE using the ROS country prefix and the port correspondence."
  harbour_coordinate: "Copy the requested coordinate from the ObServe harbour."
  date_at_time: "Combine the recorded vessel date with the declared reporting time and explicit timezone; retain convention provenance."
  timestamp: "Interpret the source timestamp using an agreed timezone convention, preserving the recorded instant."
  observed_trip_summary_number_fishing_sets_conducted: "Count distinct FishingSet topiaIds whose parent activity resolves to vesselActivity code FO within this trip."
  observed_trip_summary_number_fishing_sets_observed: "Reuse the conducted-set count from the same export row."
  licensed_target_species: "Map the trip's recorded species to one ROS Target Species code."
  activity_days: "Derive durations by agreed vessel-activity categories and day boundaries; missing or uncovered intervals remain unresolved."
  trip_equipment: "Determine trip equipment availability from recorded use and gear information; false defaults and non-use do not establish absence."
  shooter_speed: "Convert a confirmed knots value to m/s using 1852/3600; missing speed or an unused shooter does not imply zero."
  floatline_length: "Select up to three distinct lengths by composition proportion; ranking, aggregation and ties need confirmation."
  leader_material: "Map distinct composition materials; require one unambiguous material, never the first row."
  leader_percentage: "Return the proportion for the same resolved leader material; aggregation of repeated material rows needs agreement."
  branchline_extreme: "Take the requested bound of complete branchline lengths; empty or incomplete input stays unresolved, never Inf or zero."
  trip_targets: "Map the parent trip's recorded target species into ordered set slots after approval; no inference from catches or fixed species."
  light_total: "Multiply recorded lights per basket by basket count only when the count applies to every basket."
  mitigation_slots: "Map recorded measures into ordered slots; membership supplies no device count and missing slots have no default code."
  configuration_link: "Reuse the corresponding G-CONFIG-BRANCHLINES identity; several configurations need an explicit selection/allocation rule."
  hook_type_size: "Resolve the actual hook type and size together; unsupported or unknown combinations remain unresolved."
  bait_condition: "Resolve the recorded bait state without inferring whole/chopped or live/dead information."
  bait_species: "Resolve the source bait type to an established natural-bait species; artificial bait is not a species code."
  bait_type: "Resolve an individual branchline's recorded bait type to the target bait-type catalogue."
  fate_reason: "Resolve the recorded fate reason only when supported; species or retention alone does not establish a discard reason or sale."
  length_component: "Select a shared ordered measurement slot and return its type, value or tool; preserve precision and report excess measurements."
  weight_component: "Select one individual weight and its processing/method together; never distribute a grouped catch weight over animals."
  maturity: "Convert stage using an established scale and species/sex context; equal stage numbers do not prove biological equivalence."
  predator_class: "Classify all recorded predators through their taxonomic groups; combination and priority policy must be explicit."
  predator_species: "Map all recorded predator species; several candidates need a reporting policy, never first-match selection."
  health_condition: "Map the recorded capture or release condition independently; do not infer one observation from the other."
  gear_interaction: "Translate the recorded hook position through an agreed interaction correspondence, preserving missing input."
  specimen_leader: "Prefer the linked branchline material; a set-composition fallback requires approval and one distinct mapped material."
  photo_reference: "Preserve recorded photo references using an agreed encoding and multiplicity policy."
  tag_identifier: "Use a verified recorded tag identifier; it does not establish release, recovery, tag type or finder details."
  one_row: "Require exactly one source record and use it to produce one output row."
  each_set: "Produce one row per selected trip's source FishingSet, preserving its source key."
  configurations: "Produce one row per distinct trip and branchlinesComposition topiaId; retain the source configuration key."
  light_rows: "Determine light-row presence from recorded light use; zero, missing and mixed categories require an explicit policy."
  composition_rows: "Start from composition records; agree grouping and proportion aggregation when multiple sources share a target key."
  catch_rows: "Produce one row per source catch with its source identity, preserving grouped counts and weights."
  specimen_rows: "Identify actual individuals and collect their measurements; never expand grouped counts into invented measured animals."
  ssi_rows: "Select eligible exported specimens using accepted ROS species status, including a policy for unmeasured animals and seabirds."
  tag_rows: "Select verified tag-bearing exported specimens; retain the same parent specimen identity."
  no_rows: "Do not produce data rows for the sheet under the explicit scope decision."
  pending_rows: "Do not choose row presence until the named reporting decision is resolved."
```

</details>

## Proposed execution

1. Load the selected source trip and its extracted tables, plus the declared models and catalogue configurations.
2. Prepare the encountered catalogue lookups and accepted registry identities.
3. Allocate shared identities once; retain source-to-target identity associations for all dependent sheets.
4. Visit target sheets in parent dependency order and construct rows using their declared row rules.
5. Resolve each field's inputs and invoke its named callback with parameters and the current row context.
6. Collect diagnostics and provenance, apply the caller's unresolved-result policy, then validate the target dataset.

Evaluate contextual rules per record. A value-only cache cannot represent different parent trips or specimens.

Shared measurement slots must stay aligned: type, value and tool all describe the same selected measurement.

Reusing the same specimen identity prevents lengths, SSI and tags from creating different animals.

## Decisions preserved in the draft

- Captain reuse for both roles is agreed; identity matching and nationality interpretation still need resolution.
- Vessel movement times use the agreed 00:00 and 23:59 conventions; timezone remains pending.
- Observer movements have no independent source; vessel dates and ports are not substituted.
- Optional V-ATTRIBUTES values remain empty; no-row versus trip-ID-only-row handling remains open.
- G-CONFIG-BRANCHLINES reports trip and configuration identities only.
- G-CONFIG-MITIGATION-DEVICES produces no data rows.
- False defaults, missing measurements and absent associations do not prove zero, absence or exhaustive observation.
- Specimen selection, identity, measurement ordering and unmeasured SSI parents remain unresolved.

Purse-seine export rules are outside this LL draft. The source PS model alone does not establish a target mapping.

Use the [sheet reviews](https://ultreia-io.github.io/ros.form.observe/ll-sheet-reviews.html) when implementing the rules.
