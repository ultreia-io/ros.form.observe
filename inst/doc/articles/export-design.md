# Export design

## Numbered architecture topics

Each topic has its own folder, with its design notes and supporting documents.

**Do not write further implementation code until the outstanding decisions are resolved.**

| No. | Done | Topic                                                          | Question                                                                                    |
|-----|------|----------------------------------------------------------------|---------------------------------------------------------------------------------------------|
| 01  | ☑   | [Trip selection](https://ultreia-io.github.io/ros.form.observe/01-trip-selection.html)                 | How do we choose the trips and supply their IDs?                                            |
| 02  | ☐   | [Data extraction](https://ultreia-io.github.io/ros.form.observe/02-data-extraction.html)               | How does R extract a selected trip from the database or API into ObServe CSV files?         |
| 03  | ☑   | [Catalogues](https://ultreia-io.github.io/ros.form.observe/03-references.html)                         | How do we obtain and prepare the code-list and registry catalogues?                         |
| 04  | ☐   | [Code lists](https://ultreia-io.github.io/ros.form.observe/04-references-code-lists.html) | How do we map ObServe code lists to ROS code lists and maintain these mappings?             |
| 05  | ☐   | [Registries](https://ultreia-io.github.io/ros.form.observe/05-references-registries.html) | How do we match people and vessels, and construct ROS trip IDs?                             |
| 06  | ☐   | [Source coverage](https://ultreia-io.github.io/ros.form.observe/06-source-coverage.html)               | What ObServe source data is needed for the ROS rows that must be reported?                  |
| 07  | ☐   | [Reporting](https://ultreia-io.github.io/ros.form.observe/07-reporting.html)                           | How do we handle missing values, unknown times, set counts and activity durations?          |
| 08  | ☐   | [Files and failures](https://ultreia-io.github.io/ros.form.observe/08-files-and-failures.html)         | What CSV conventions and output names do we use, and what happens when a trip export fails? |
| 09  | ☐   | [Database import](https://ultreia-io.github.io/ros.form.observe/09-database-import.html)               | Where does each sheet go in ROS, and which records or associations are required?            |

## Purpose

Populate ROS forms from ObServe data, with **one ROS workbook per selected trip**.

This document records the agreed design and the decisions to settle before implementation.

Field-level mappings belong in separate documents, one per ROS sheet.

## Scope

The first target is ObServe **10.0**, longline observations, and ROS LL **4.2.0**.

ObServe source versions use major.minor. ROS target versions retain their own version numbering.

The design must also support purse-seine exports, with separate LL and PS mappings.

## Discussion documents

- [Discussion with IRD](https://ultreia-io.github.io/ros.form.observe/ird-discussion.html)
- [Discussion with Emmanuel / IOTC](https://ultreia-io.github.io/ros.form.observe/emmanuel-discussion.html)

## Reading paths

- [LL exporter configuration draft](https://ultreia-io.github.io/ros.form.observe/export-configuration.html)
- [Short sheet reviews](https://ultreia-io.github.io/ros.form.observe/ll-sheet-summaries.html)
- [Detailed sheet reviews](https://ultreia-io.github.io/ros.form.observe/ll-sheet-reviews.html)
