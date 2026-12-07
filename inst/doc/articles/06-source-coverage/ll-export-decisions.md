# ROS LL 4.2.0 export decisions

## Abstract

This document records decisions for the ObServe 10.0 longline export to ROS LL 4.2.0.

Each sheet has its own numbered notes. A `note` value in `export.yaml` uses the sheet name and note number, for example `O-INFO.1`.
Sheet-level notes come first, followed by field notes in form order. A note on a pending rule records what still needs agreement.

## META

## O-INFO

### O-INFO.1 — ROS trip ID

In the first pass, O-INFO stores the ObServe `trip.topiaId` under `observed_trip_id` using `identity_to_cache`.
The following sheets use `identity_from_cache` to reuse that value as their trip key.
Each trip starts with an empty cache.

The last finalization rule builds `YYYY-MM-DD/observer-IOTC-ID/vessel-IOTC-ID/LL`. It uses the UTC
departure date from V-TRIP, the IOTC observer ID from O-INFO, the IOTC vessel number from V-INFO and
the gear group from the ROS form model.

The rule follows the form model's parent keys and replaces the provisional ID wherever it identifies
this trip. The source `topiaId` stays in the source records for traceability. If a required value
is missing, the rule keeps the provisional ID and records which value is missing.

### O-INFO.2 — IOTC observer ID

In the final pass, `finalize_ros_trip()` looks up the exported name from O-INFO.3 in the ROS observer
registry. It fills the IOTC observer ID when exactly one record matches and its ID is present.
This lookup must succeed before the final ROS trip ID can be constructed in O-INFO.1.

### O-INFO.3 — Observer full name

In the first pass, look up the trip's observer `topiaId` in the ObServe person registry. Trim and join the
available name parts with a space. Leave the name blank if both parts are missing.

### O-INFO.4 — Observer movements

ObServe records the vessel’s trip dates and ports. A separate source for the observer’s embarkation and disembarkation has yet to be identified. The export leaves the observer’s country, port, latitude, longitude and date-time blank for both events.

### O-INFO.5 — Fishing sets conducted

Count each set ID once when its linked ObServe activity type is flagged for
observation and allows sets (`observation` and `allowSet`). Report zero when no sets qualify.

### O-INFO.6 — Fishing sets observed

In the first pass, reuse the O-INFO.5 conducted-set count as the observed-set count. This reporting
convention applies to both `OB` and `SR` trips.

### O-INFO.7 — Activity days

Philippe used the trip's inclusive calendar days within the reporting year for days
searching, and the number of sets conducted for days actively fishing. He left days
in the fishing area and days transiting blank and set days lost to zero.

Leave all five optional fields blank. ObServe records fishing operations, but the
available activity records do not give reliable durations for these categories or
confirm how many days were lost. A calculation would need agreed activity durations,
rules for overlaps and day boundaries.

### O-INFO.8 — Reasons for days lost

Leave the four lost-day reason fields blank until recorded reasons can be mapped to the ROS code list.

## V-INFO

### V-INFO.1 — Vessel identity

Look up the trip vessel in the ObServe vessel registry. Copy the vessel name, IOTC number, IMO number
and radio call sign as recorded. ROS validation checks these values against the ROS vessel registry.

If the IOTC number is blank, `finalize_ros_trip()` uses the available IMO and IRCS values to look it up.
Fill the IOTC number when the matches identify one vessel. Otherwise, leave it blank and report it.
The vessel and observer IOTC IDs are needed before constructing the final trip ID in O-INFO.1.

### V-INFO.2 — Flag or chartering state

Use the country correspondence for the recorded ObServe vessel flag, including for vessels
based in an overseas territory. A chartering state requires an explicit source.

Ask the IOTC why the ROS Countries list includes both `FRA` and `REU`, and how it expects those codes
to be used in V-INFO and META for French-flagged vessels based in Réunion.

### V-INFO.3 — Vessel registration

Leave registration country, port and number blank for the IOTC Record of Authorised Vessels (RAV)
consolidation pass.

### V-INFO.4 — Licensed target species

Leave licensed target species blank for the RAV consolidation pass.

### V-INFO.5 — Main fishing gear

Supply the ROS code for the gear used on the selected trips as `main_fishing_gear` in
`export-runner.yaml`.

Check whether ObServe can provide a reliable source for this field or whether RAV synchronization can
supply it. If the RAV lists several authorised gear types for a vessel, check how to identify the main
gear used on the trip.

### V-INFO.6 — Fishing master and skipper names

Use the trip captain for both roles. In the first pass, join the available name parts from the
ObServe person record to fill the fishing master's full name. The final pass copies it to the
skipper's full name.

### V-INFO.7 — Fishing master and skipper nationalities

Map the ObServe captain's country through the existing ROS country mapping to fill the fishing
master's nationality. The final pass copies the code to the skipper's nationality.

## V-TRIP

### V-TRIP.1 — Country

In the final pass, take each country code from the resolved ROS port. Leave the country blank when
the corresponding port is unresolved.

### V-TRIP.2 — Port

For departure and return, read the linked ObServe harbour LOCODE. Replace its two-letter
country prefix with the matching ROS country code and look up the resulting port code. Use
the port correspondence if the lookup is unresolved. Record unresolved ports in the export
findings.

### V-TRIP.3 — Coordinates

Copy the latitude and longitude from each linked ObServe harbour. These coordinates describe the
recorded harbour. An at-sea position needs its own observation.

### V-TRIP.4 — Date and time

Use the ObServe trip start date at `00:00 UTC` for departure and the trip end date at `23:59 UTC`
for return. Both times are reporting conventions for the date-only source.

## V-ATTRIBUTES

### V-ATTRIBUTES.1 — One row per trip

Write one row for each exported trip. Reuse the trip ID from O-INFO, even when every vessel
attribute is blank.

### V-ATTRIBUTES.2 — Gross tonnage

Read `common.vessel.grossTonnage` for the vessel linked to the trip. Round it to the nearest
whole number for the ROS integer field.

### V-ATTRIBUTES.3 — Length overall

Copy `common.vessel.length` in metres, preserving decimals.

### V-ATTRIBUTES.4 — Hull material

Map the vessel's `hullMaterial` through the ObServe hull-material catalogue and the existing
ROS correspondence.

### V-ATTRIBUTES.5 — Main engine make

Use the label of the `common.enginemake` record linked by the vessel's `engineMake` field.
The ObServe catalogue snapshot includes this table.

### V-ATTRIBUTES.6 — Main engine power

Use the recorded `powerKW` when available. Otherwise, convert `powerCv` at 0.73549875 kW per CV
and round to the nearest whole kilowatt. Write `kW` when the power value is present.

### V-ATTRIBUTES.7 — Other vessel attributes

Leave the remaining fields blank. Vessel enrichment from the Record of Authorised Vessels
belongs to the ROS database consolidation.

## G-GENERAL

The trip ID comes from O-INFO. All three equipment responses are mandatory. ROS uses `NAV` for
information that was never collected and `UNK` when information could not be determined during
collection.

### G-GENERAL.1 — Line setter or shooter

Report `TRUE` when at least one set has `shooterUsed = TRUE` or records ObServe mitigation code
`13` (Line shooter). Report `NAV` otherwise. The ObServe flag records use and defaults to
`FALSE`. These entries leave it unknown whether a shooter was aboard.

Philippe exports `FALSE` for every trip.

### G-GENERAL.2 — Line hauler

Report `NAV` for line-hauler availability. ObServe records hauling times and positions and leaves
the equipment used unspecified. The ObServe gear and gear-characteristic catalogues have no
line-hauler entry. Philippe exports a fixed `TRUE` for every trip.

### G-GENERAL.3 — Bait-casting machine

Report `TRUE` when at least one set records ObServe mitigation code `14` (Bait-casting machine).
Report `NAV` otherwise because equipment availability is unrecorded. Philippe exports
a fixed `FALSE` for every trip.

## G-CONFIG-BRANCHLINES

### G-CONFIG-BRANCHLINES.1 — One row per composition

Write one row per ObServe `ll_observation.branchlinesComposition` record. Copy its `topiaId`
as the configuration ID and use the same trip ID as O-INFO.

Leave section ID, material, length and diameter blank. ROS asks for sections of a branchline.
ObServe sections divide the fishing set, and the composition details cannot be assigned to a ROS
section. Leave storage blank because no storage method is recorded for the composition.

## G-CONFIG-MITIGATION-DEVICES

### G-CONFIG-MITIGATION-DEVICES.1 — Row presence

Leave the sheet without data rows. A row with only the trip ID would leave five mandatory
tori-line details blank.

### G-CONFIG-MITIGATION-DEVICES.2 — Configuration details

ObServe mitigation code `08` records tori-line use on a set. The required line length, streamer
type, maximum streamer length, streamer count and attachment height need separate observations.

## E-SET

On `E-SET`, pad the ObServe fishing set's `number` to four digits.
Cache the ROS set ID under the source set's `topiaId` for the current trip. Child sheets
follow their ObServe parent links to that set and read the cached ROS ID.

### E-SET.1 — Setting timestamps

ObServe stores `settingStartTimeStamp` and `settingEndTimeStamp` without a time zone.

For the ROS export, assume both setting times are UTC. Keep the recorded date and time as entered.

### E-SET.2 — Line-setter speed

Convert recorded ObServe `shooterSpeed` from knots to metres per second by multiplying by
`1852 / 3600`. Leave missing speeds blank.

ROS currently requires this field. Ask IOTC how to report sets where the shooter was unused
or its speed was unrecorded.

### E-SET.3 — Mainline material

Use the line-material correspondence for ObServe `lineType`. Leave unmapped materials blank
and record them in the export findings.

Confirm the ROS equivalent for the ObServe Polyvinyl entry.

### E-SET.4 — Mainline length

ObServe records `totalLineLength` in the logbook. Leave the value and unit blank until
an estimation method for observed sets is agreed.

### E-SET.5 — Branchline clip-on time

Copy the recorded ObServe `timeBetweenHooks` value in seconds into the ROS branchline clip-on
time field. Leave the field blank when the source value is missing.

Philippe selected the same field in SQL, then reset it to `NA` in R. His script gives no reason
for clearing it.

### E-SET.6 — Buoy clip-on time

ObServe records `timeBetweenHooks` for branchlines. It has no field for the time
between buoy clips, so leave the buoy clip-on time blank.

### E-SET.7 — Total floats

Use Philippe's `totalBasketsCount - 1` formula as a provisional estimate of ordinary
floats. ROS excludes radio and dhan buoys from this count. Leave the field blank
when the recorded basket count is missing or nonpositive.

Confirm with Philippe whether there is exactly one ordinary float between each pair
of consecutive baskets, whether ordinary floats are deployed at the ends, and whether
a radio or dhan buoy can replace an ordinary float between baskets.

### E-SET.8 — Radio and dhan buoys

ObServe records `totalSectionsCount` as the number of sections. Deriving the number of radio
or dhan buoys would require confirming how many of those buoys mark the boundaries between
sections and each end of the line. Leave this optional field blank until that relationship
is confirmed.

### E-SET.9 — Floatline lengths

For each set, sum the ObServe `floatlinesComposition` proportions for equal lengths.
Write up to three distinct lengths in metres, starting with the highest total proportion.
When proportions are equal, put the shorter length first. Leave unused slots blank.

When more than three lengths were recorded, report the omitted lengths and their proportions
in one warning for the set. If no lengths were recorded, the mandatory first slot remains
blank and produces a missing-value diagnostic.

### E-SET.10 — Hooks between floats

Copy ObServe `branchlinesPerBasketCount` directly, as Philippe did. IOTC defines hooks
between floats as the number of hooks per basket, equivalent to the number of branchlines
in that interval.

### E-SET.11 — Distance between branchlines

ObServe records `lengthBetweenBranchlines` on logbook sets. The observation sets have
no recorded spacing. Leave the distance blank until an estimate based on the measured
clip-on time and line-setter speed is agreed.

### E-SET.12 — Shark lines set

ROS requires an indication of whether shark lines were set. ObServe 10.0 has no dedicated
field for this. Philippe set `FALSE` for every set in SQL.

Use the ROS Logical Responses code `NAV` (Not available) for `shark_lines_set` because
shark-line use is unrecorded in ObServe. Leave the optional `shark_lines_number` blank.

### E-SET.13 — Leader material and proportion

For each set, map ObServe `branchlinesComposition.tracelineType` to the ROS line-material
code and sum the recorded proportions for each ROS material. When one material is found,
write its code and summed percentage.

When a set has mixed materials, report the percentage for each material in one diagnostic
and leave both fields blank. Report unmapped materials for review before filling either field.

### E-SET.14 — Branchline length range

For each set, take the minimum and maximum of the positive, finite values recorded in
ObServe `branchlinesComposition.length`, which measures the full branchline in metres.
When no usable length is available, leave both fields blank and report the required values
as missing.

### E-SET.15 — Target species

ObServe records target species for the trip in `ll_common.trip_species` and has no target
species field on a fishing set. Use the trip's species list for every set in that trip.

Map the recorded species to ROS FAO codes, remove duplicates and write up to four codes in
alphabetical order. Leave unused slots blank. Report unmapped species and codes beyond the
four slots in one diagnostic per set.

## E-SET-LIGHTS

### E-SET-LIGHTS.1 — Row presence

Write one row per set when the recorded lights per basket and number of baskets are both
positive. Skip sets with a zero or missing count. A positive count requires both a light
type and a colour. Report missing or unmapped categories for review.

### E-SET-LIGHTS.2 — Light type

Use the light-type correspondence. Keep the total recorded for mixed light types on
one row.

### E-SET-LIGHTS.3 — Light colour

Use the light-colour correspondence. The recorded count applies to the combined colours
when several colours are recorded together.

### E-SET-LIGHTS.4 — Light count

Multiply ObServe `lightsticksPerBasketCount` by `totalBasketsCount`, as Philippe did.

## E-SET-MITIGATION-MEASURES

### E-SET-MITIGATION-MEASURES.1 — Row presence

Leave the worksheet empty. The field decisions below document how to populate it if
mitigation rows are enabled later.

### E-SET-MITIGATION-MEASURES.2 — Tori-line count

ObServe records tori-line use through mitigation code `08`. The number of lines deployed
is unavailable. Export `0` as the default for this field, including when code `08` is recorded.

### E-SET-MITIGATION-MEASURES.3 — Minimum deck lighting

ObServe 10.0 has no field for minimum deck lighting during setting. Export the ROS Logical
Responses code `NAV` (Not available).

### E-SET-MITIGATION-MEASURES.4 — Branchline weighting

Export `TRUE` when ObServe's `weightedSnap` or `weightedSwivel` flag is true.
Export `FALSE` otherwise. Treat missing flags as false, as Philippe did.

### E-SET-MITIGATION-MEASURES.5 — Average sinker weight

Estimate the sinker weight by summing ObServe's `snapWeight` and `swivelWeight` for the
components flagged as weighted. Convert the sum from kilograms to grams. Use `0` when
neither component is flagged. If a flagged component has no recorded weight, leave the
field blank and report the missing weight.

### E-SET-MITIGATION-MEASURES.6 — Weighted branchline proportion

Reuse the exported `branchline_weighted` value. Following Philippe's rule, assume every
branchline was weighted when it is `TRUE` and export `100`. When it is `FALSE`, assume
none were weighted and export `0`. ObServe has no measured percentage for the set.

### E-SET-MITIGATION-MEASURES.7 — Hook-to-sinker distance

Philippe divided the mean branchline length for each set by two and converted it to
centimetres. This assumes the sinker sits halfway along the branchline.

Leave the field blank. Ask Philippe where the weighted swivel sits relative to the hook
and confirm that it is at the far end of the leader before using ObServe's
`tracelineLength` as the hook-to-sinker distance.

### E-SET-MITIGATION-MEASURES.8 — Hook pods

ObServe 10.0 has no dedicated hook-pod code. Mitigation code `12` identifies an
underwater setting device and does not confirm hook-pod use. Export the ROS Logical
Responses code `NAV` (Not available).

### E-SET-MITIGATION-MEASURES.9 — Branchline configuration

When one ObServe branchline composition is linked to the set, copy its `topiaId`.
This is the same configuration ID written to `G-CONFIG-BRANCHLINES`. Leave the field
blank when no composition is linked. If several are linked, leave it blank and report
the matching IDs in a warning.

### E-SET-MITIGATION-MEASURES.10 — Branchline count

When note .9 resolves a single configuration ID, copy ObServe's `totalHooksCount`.
As in Philippe's export, this assumes one hook per branchline. Leave the count blank if
the hook count is missing or the set has zero or several compositions. For several
compositions, the warning in note .9 already lists the matching IDs.

### E-SET-MITIGATION-MEASURES.11 — Other mitigation measures

Use the correspondence for additional mitigation measures. Leave measures covered by
dedicated ROS fields out of these slots. Write each mapped code once, with active acoustic
deterrents before other measures. Record unmapped measures in the export findings.

Leave unused slots blank. If this sheet is enabled, unused mandatory slots produce
missing-value findings.

## E-SET-HOOKS

### E-SET-HOOKS.1 — Hook grouping

Write one row per fishing set and resolved ROS hook code. Reuse the trip and set IDs
from `E-SET`.

### E-SET-HOOKS.2 — Hook type

Use the correspondence for the recorded hook type and size against the ROS Hook and
Terminal Devices catalogue. Record omitted hook compositions in the export findings.
Confirm the ROS equivalent for trap-line hooks.

Improve this conversion once the IOTC Hook and Terminal Devices catalogue provides
separate fields for hook type and size. Discuss adding those fields with IOTC so
the exporter can match the recorded ObServe values directly to ROS entries.

### E-SET-HOOKS.3 — Hook proportion

Sum the recorded proportions within each set and ROS code. Keep the original shares
of the exported hooks when part of the composition could not be mapped.

### E-SET-HOOKS.4 — Hook variations

Leave the field blank. ObServe can record the hook offset in degrees.

## E-SET-BAITS

### E-SET-BAITS.1 — Bait grouping

First map each ObServe bait composition to a ROS species and condition. Skip records
with an unresolved species or condition and record them in the export findings. Group the remaining
records by set, ROS species and ROS condition. Write one row per group using the trip
and set IDs from `E-SET` and the percentage from note .4. Every exported row has all
mandatory fields filled.

### E-SET-BAITS.2 — Bait condition

Use the bait-condition correspondence. Ask Emmanuel how to report thawed bait when
its preparation is unknown.

### E-SET-BAITS.3 — Bait species

Use the bait-species correspondence. Record omitted bait compositions in the export
findings.

Ask Emmanuel how to report shortfin scad and other cephalopods, and whether IOTC can add
an **Artificial bait** entry to the ROS `bait_species` catalogue.

### E-SET-BAITS.4 — Bait proportion

Sum the original ObServe shares within each group. Keep them relative to all bait used
in the set. When records are skipped, the difference from 100% shows the share left out.

### E-SET-BAITS.5 — Bait dye colour

Leave the optional field blank. ObServe's bait composition has no dye-colour field.

## E-SET-HAULING

### E-SET-HAULING.1 — Hauling rows, timestamps and positions

Write one row per fishing set and reuse the trip and set IDs from `E-SET`. Copy
the recorded start and end latitudes and longitudes from ObServe.

ObServe stores `haulingStartTimeStamp` and `haulingEndTimeStamp` without a time zone.
Assume UTC as for setting, keeping the recorded dates and clock times.

### E-SET-HAULING.2 — Bird-scaring equipment

ObServe 10.0 LL has no field for bird-scaring devices used during hauling. Its
tori-line code records a mitigation for the set without identifying the phase when
it was used. Export the ROS Logical Responses code `NAV` (Not available).

### E-SET-HAULING.3 — Observed branchlines and hooks

Copy ObServe's `totalHooksCount` into both counts, as Philippe did. This uses the
number of deployed hooks and assumes one hook per branchline, that all deployed hooks
were retrieved, and that the observer saw every branchline hauled.

Ask Emmanuel how to report these counts when actual hauling coverage is unavailable.

### E-SET-HAULING.4 — Offal disposal

ObServe does not provide the offal disposal method or the positions on the vessel.
Leave all five offal fields blank.

### E-SET-HAULING.5 — Sampling protocol

Set the hauling sampling protocol to `ES` (exhaustive sampling), as in Philippe's
export. This is an assumption when the hauling sampling protocol is unrecorded.

Ask IOTC to add an **Unknown** entry to the Sampling Protocols code list if the
field stays mandatory, or to make the field optional and keep the current code list.

## E-SET-HAULING-BITEOFFS

### E-SET-HAULING-BITEOFFS.1 — Observed bite-off events

Leave this sheet empty. ObServe's `hookLost` and `traceCutOff` flags
record lost hooks and cut traces. They give no cause and no confirmation that the
event was observed during hauling, as ROS requires for a bite-off.

### E-SET-HAULING-BITEOFFS.2 — Branchline configuration

No accepted individual-to-configuration association. Keep the shared configuration identity.

### E-SET-HAULING-BITEOFFS.3 — Bite-off count

Confirm event semantics and actual observation. False defaults do not establish a zero count.

## E-SET-CATCHES

### E-SET-CATCHES.1 — Fate type

Use the configured correspondence to map the ObServe catch fate to the ROS fate type.

### E-SET-CATCHES.2 — Fate code

Use the detailed fate correspondence. Check that the fate type and detailed code form a
valid pair in the ROS Fates catalogue.

### E-SET-CATCHES.3 — Sampling method

Set `sampling_method` to `ES` (exhaustive sampling), as in Philippe's export.
This is an assumption for catches whose estimation method is unrecorded.

Ask Emmanuel whether IOTC can add an **Unknown** entry to the Sampling Methods for
Catch Estimation code list for catches whose estimation method was unrecorded.

### E-SET-CATCHES.4 — Weight processing

Leave the processing type blank until IRD confirms the correspondence for the recorded
whole, gutted and headed-and-gutted categories.

### E-SET-CATCHES.5 — Grouped catch weight

Leave the weight blank until IRD confirms how the grouped catch totals were recorded.

### E-SET-CATCHES.6 — Weight estimation method

Leave the estimation method blank until IRD confirms how the weights were determined
and how to map the recorded methods.

### E-SET-CATCHES.7 — Catch species

Match the recorded FAO species code against the ROS species catalogue and apply the
configured correspondences where needed. Write one row per catch with a resolved species.
Record omitted catches and their source species codes in the export findings.

Ask Emmanuel whether IOTC can add missing species identified in ObServe to the ROS catalogue.

### E-SET-CATCHES.8 — Catch identifier

Within each set, order the selected catches by their ObServe `topiaId` and assign
four-digit IDs starting at `0001`. Number the exported catches after filtering, so
skipped catches leave no gaps. Cache each ROS ID under its ObServe catch ID.

## E-SET-CATCH-SPECIMENS

### E-SET-CATCH-SPECIMENS.1 — Specimen identity

Export one specimen row per individually recorded ObServe catch with at least one recorded
length and a parent row in `E-SET-CATCHES`. Reuse the exported trip, set and catch IDs and
assign specimen ID `0001`. Cache it under the ObServe catch's `topiaId` when
writing the specimen row. Multiple measurements still yield one specimen row.

### E-SET-CATCH-SPECIMENS.2 — Sampling period

Set `sampling_period` to `LH` (line hauling observation), as in Philippe's export.
This is an assumption. Ask IRD whether specimens were sampled during line hauling (`LH`)
or during biometric sampling (`BS`).

### E-SET-CATCH-SPECIMENS.3 — Sampling method

Set `sampling_method` to `RM` (systematic random sampling across mixed species), as in
Philippe's export. This is an assumption. Ask IRD how specimens were selected for measurement.

### E-SET-CATCH-SPECIMENS.4 — Length measurement slots

Fill up to two length slots in ObServe measurement ID order. Use the type, value and tool
from the same measurement for each slot. Round values down to whole centimetres and use
`UN` for tools recorded as unknown.

Record omitted ObServe measurements in the export findings.

### E-SET-CATCH-SPECIMENS.5 — Specimen weight

Copy the recorded weight in kilograms when there is exactly one weight measurement.
Use the processing type and measurement method from that same record and apply the
correspondences. Leave unresolved codes blank and record them in the export findings.

If several weights are recorded for one specimen, leave all weight fields blank and
record the measurements in one finding. Leave the fields blank when no weight was recorded.

### E-SET-CATCH-SPECIMENS.6 — Sex

Apply the sex correspondence to the recorded ObServe value. Leave the field blank when
the value is missing or unmapped. Record unmapped values in the export findings.

### E-SET-CATCH-SPECIMENS.7 — Maturity

Leave `maturity_scale` and `maturity_stage` blank pending agreement on the correspondences.

- Ask IRD which scale the numeric stages and ranges use, what they mean, and whether the
  definitions vary by species or sex.
- Ask IOTC whether the ICES `WKASMSF 2018` scale can be reported and how its named stages
  should map to the ROS maturity stages.

### E-SET-CATCH-SPECIMENS.8 — Biological samples

Leave the sample type, preservation method and destination blank. ObServe records the
sample reference on the catch.

Ask IRD whether those references link to a sample inventory that records the material
collected, how it was preserved and where it was sent or stored.

### E-SET-CATCH-SPECIMENS.9 — Depredation source

Leave the source blank when ObServe records no depredation. Use `UN` (Unknown) when
depredation is recorded without a linked predator. Apply the predator correspondence
and fill the source when every recorded predator resolves to the same ROS category.
Leave the source blank and list the predator entries in the export findings when
the categories differ or a correspondence is missing.

Ask IOTC whether `SW` applies when ObServe records both sharks and toothed whales.

### E-SET-CATCH-SPECIMENS.10 — Observed predator

Leave `observed_predator` blank until the observation and reporting rules are confirmed.

- Ask IRD whether the predators linked to a catch in ObServe were directly observed.
- Ask IOTC how to report several directly observed predators for a single specimen.

## E-SET-CATCH-SPECIMENS-SSI

### E-SET-CATCH-SPECIMENS-SSI.1 — Specimen eligibility

Write an SSI row when the specimen ID is cached for the ObServe catch and the
species on the exported catch is marked SSI in the ROS species catalogue. Reuse
the parent specimen's trip, set, catch and specimen IDs.

### E-SET-CATCH-SPECIMENS-SSI.2 — Condition at capture and release

Apply the condition correspondence separately to ObServe's capture and release
observations. Use `UN` (Unknown) when a discarded catch has no recorded release
condition. Record contradictions in the export findings and preserve both values.

Leave missing capture conditions blank. Ask IOTC how to fill the mandatory release
condition for retained or escaped catches when no release condition was recorded.

### E-SET-CATCH-SPECIMENS-SSI.3 — Gear interaction

Use the gear-interaction correspondence for the recorded ObServe hook position.
Use `UK` (Unknown) when the position is blank or recorded as unknown. Leave
unresolved positions blank and record them in the export findings.

- Ask IOTC whether the ObServe position “Swallowed” can be reported as hooked in the gut.
- Ask IRD whether “Entangled” means entangled in the longline.

### E-SET-CATCH-SPECIMENS-SSI.4 — Hook type

Use the recorded hook type and size from the branchline linked to the catch. Apply the
same hook conversion as in `E-SET-HOOKS`.

Leave the field blank when the catch has no branchline link or the linked branchline
has no hook details. Record missing linked branchlines, partial hook records and
unresolved combinations in the export findings.

### E-SET-CATCH-SPECIMENS-SSI.5 — Bait condition

The setting condition describes the bait placed on the hook. The hauling condition
describes the bait when the line is retrieved.

Ask IRD whether they can provide the setting condition for the branchline linked to
the catch, including whether the bait was whole or chopped.

### E-SET-CATCH-SPECIMENS-SSI.6 — Bait type

The linked branchline can record the bait type. ROS reports this as a bait category.

Ask IRD to confirm that this field identifies the bait used on the specimen's hook
and whether an individual bait record is available when the branchline link is missing.

### E-SET-CATCH-SPECIMENS-SSI.7 — Leader material

Use the leader material recorded on the branchline linked to the catch. When it is absent,
use the fishing set's composition if all rows give the same recorded material. Apply the
line-material correspondence to the selected value.

Leave the required material field blank and record a finding when the material is missing,
mixed or unmapped. Leave the optional leader diameter blank because ObServe does not record it.

### E-SET-CATCH-SPECIMENS-SSI.8 — Dehooker and handling method

Leave the dehooker device and handling method blank. ObServe records whether the hook
remained at discard and whether the line was cut. It does not record the dehooker
used or how the specimen was handled.

### E-SET-CATCH-SPECIMENS-SSI.9 — Attached light and revival

Use `NAV` for both fields. ObServe records light use for the set, so it does not
identify whether a light was attached to the branchline that caught the specimen.
It records catch condition at discard without recording whether revival was attempted.

### E-SET-CATCH-SPECIMENS-SSI.10 — Brought on board

Use `TRUE` for catches recorded as retained on board. Use `NAV` for other fates because
ObServe has no separate boarding observation for those catches.

### E-SET-CATCH-SPECIMENS-SSI.11 — Photo references

Leave the optional photo ID blank. ROS expects an identifier for a single photo.
The review of ObServe's photo references found no value that could be verified
as identifying a single photo of the specimen.

### E-SET-CATCH-SPECIMENS-SSI.12 — Depredation details

Leave both SSI depredation fields blank. The agreed ROS revisions specify these
fields under the general LL depredation details, which apply to all specimens,
including SSI. The LL 4.2.0 Excel template repeats the fields on the SSI sheet.

Ask IOTC whether the duplicate depredation source and observed predator columns
can be removed from the SSI sheet in the LL 4.2.0 template.

## E-SET-TAG-DETAILS

### E-SET-TAG-DETAILS.1 — Tag details unavailable

Leave the sheet empty. ObServe does not record tag release, recovery, type,
a second tag identifier or finder details. The `ll_observation.catch.tagNumber`
field could supply `tag_id_1` once IRD confirms which values are actual tag identifiers.
