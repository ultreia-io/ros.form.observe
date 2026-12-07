# LL workbook to ROS database summary

## Where the data goes

ROS database 4.0.0 and form 4.2.0 have independent versions.

- META creates the dataset; O-INFO identifies its trip and observer.
- O-INFO and the three vessel sheets contribute to the same vessel-summary record.
- Gear sheets describe equipment and configurations linked to the trip.
- E-SET identifies each fishing operation, with related setting, hauling and mitigation records.
- Catches link to specimens; specimens link to sensitive-species details and tags.

## Can a sheet stay empty?

A mandatory field does not, by itself, require a data row.

V-ATTRIBUTES and detailed gear sheets can stay empty under the reviewed database structure.

Reported child rows still need their parents: for example, a specimen needs a catch, and a catch needs a set.

The full review gives the answer for all 19 sheets. Importer behaviour remains to be checked.

## To confirm

Ask Emmanuel which sheets the IOTC requires, beyond these database links.

Resolve remaining field destinations and identifiers, then align the ROS database with Reference Data.

[Full database review](https://ultreia-io.github.io/ros.form.observe/ll-database-import.html) · [Short review index](https://ultreia-io.github.io/ros.form.observe/ll-sheet-summaries.html).
