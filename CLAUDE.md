# CLAUDE.md

Permanent project reference for the BAX-421 final project (Nathan and Nick).
It describes where the data came from, how it was processed, and how the
team documents the MySQL database work for Phase 3. Read it before
answering project-specific questions.

## Project Data and Documentation Reference

This repository must maintain accurate documentation of the datasets,
processing steps, and technical implementation so Nathan and Nick can
reference their own work when preparing the final project deliverables.

### Source of Truth

Before answering project-specific questions, consult the relevant files:

- `docs/data_sources.md`: original data sources, API collection
  methodology, geographic matching, cleaning rules, exclusions, missing
  values, and limitations.
- `data/processed/`: cleaned CSV datasets used for database development.
- `data/raw/`: original collected data, retained for reproducibility.
- `scripts/`: collection, conversion, geocoding, and evaluation scripts.
- `requirements.txt`: Python dependencies.
- `README.md`: project overview and setup instructions.
- `CLAUDE.md`: project instructions and documentation conventions.

Do not assume that documentation is current. Verify facts against the
relevant files whenever possible.

## Course Requirements and AI Policy

Confirmed BAX-421 requirements as provided by Nathan on 2026-11-11. Team:
Nathan and Nick. **Both partners must participate in every phase.**

### Course requirements

| Phase | Due | Points | Requirements |
|---|---|---|---|
| Phase 2: ER diagram | November 22, 2026 (extended from November 19) | 25 | Must include all entities, attributes, primary keys, foreign keys, relationships, cardinalities, and proper normalization. |
| Phase 3: Database creation and business questions | November 30, 2026, 11:59 PM | 25 | Build and populate the MySQL database with at least 6 tables. Submit a 3–4 page report explaining how the dataset was converted into tables, actual import challenges and solutions, a complete data dictionary, and at least 6 business questions of varying complexity. |
| Phase 4: SQL queries and visualizations | December 9, 2026 | 35 | Submit a `.sql` file and a visualization PDF. Queries should demonstrate joins, grouping, subqueries, and window functions. |
| Phase 5: Video presentation | December 9, 2026 | 15 | Maximum 15 minutes, one business question per slide, business-focused insights, and no SQL on slides. |

Dataset approval (stated by Nathan earlier in the project): datasets that
already have a published ERD, normalized tables or written SQL queries are
rejected. The TA approved the Ticketmaster + Census dataset, which the team
collected and combined itself.


- **Database design is the team's work.** Do not design or propose the
  ERD, database tables, relationships, primary or foreign keys, normalized
  structures, SQL queries, or business questions. 
- **Allowed:** help with data collection, cleaning scripts, verification,
  general SQL syntax, understanding errors, and retrieving factual metadata
  from a database they have built.
- **Ask before:**
  - committing or pushing anything;
  - creating or modifying documentation files;
  - changing the dataset.

## Repository Map (verified 2026-11-18)

```
README.md                Project overview, setup, how to run the pipeline
CLAUDE.md                This file
requirements.txt         requests, pandas, python-dotenv (pinned versions)
.env.example             Template for TICKETMASTER_API_KEY, CENSUS_API_KEY, LASTFM_API_KEY
scripts/
  config.py              25 cities, search points, 25-mile radius, event window
  api_client.py          Shared rate-limited client; keeps API keys out of logs
  collect_ticketmaster.py   Discovery API -> data/raw/ticketmaster/<run>/
  convert_to_csv.py      Raw JSON -> ticketmaster_events / ticketmaster_excluded CSVs
  geocode_venues.py      Census Geocoder -> venues_geocoded CSV
  collect_census.py      ACS 1-year 2025, ACS 5-year 2020-2024, CBP 2023, search-area tracts
  evaluate_collection.py Read-only data-quality report
  build_working_dataset.py  Processed CSVs -> 24-metro working files (data/processed/working_<run>/)
  apply_dedup_decisions.py  Applies a decisions CSV -> working_dedup_v2 (pass 1) / working_dedup_v3 (pass 2)
  drop_erd_unused_columns.py  Drops the 8 ERD-unused ACS/CBP columns: working_dedup_v4 -> working_dedup_v5
  extract_data_dictionary.py  Live MySQL information_schema -> Markdown column metadata (read-only)
  check_import_counts.py Compares MySQL table row counts with CSV row counts (read-only)
  probes/                Exploratory scripts (resale, Last.fm, Census pilot); not part of the pipeline
sql/                     Phase 3 build scripts 01-08, README.md, v5_checksums.sha256: reproduce the database
docs/
  phase3_handoff.md      START HERE (Nick): how to reproduce the Phase 3 database, decisions, status, prompt
  data_sources.md        Main data documentation: sources, missing values, limitations, file inventory
  project_decisions.md   Team decisions: scope, both dedup passes, limitations, business questions
  dedup_decisions.csv    Dedup pass 1 decisions (decision columns only)
  dedup_decisions_pass2.csv  Dedup pass 2 (cross-listing) decisions (decision columns only)
  database_build_log.md  Chronological record of the MySQL build: commands, results, rehearsal findings
  data_dictionary_reference.md  Dictionary reference (descriptions to be written)
  data_dictionary_reference_generated.md  Metadata extracted from the live database and verified
  phase1_guide.md        LA/NYC pilot notes; full column reference for the events CSV
  ticketmaster_pricing_investigation.md, resale_source_options.md,
  lastfm_pivot_feasibility.md, census_option_assessment.md
                         Earlier research notes (historical)
data/                    Local only, git-ignored
logs/                    Local only, git-ignored
```

`data/`, `logs/` and `.env` are git-ignored and are **not on GitHub**. They
exist only on the machine that ran the pipeline (Nathan's). Never commit
them, and never print or commit API keys.

## Working Dataset

The working dataset for the database is the **reduced scope** Nathan and Nick
decided on 2026-11-11 (see `docs/project_decisions.md`). It is built from
collection run **`2026-11-10_222442`** by `scripts/build_working_dataset.py`.
The script writes to `data/processed/working_2026-11-10_222442/` and logs to
`logs/build_working_2026-11-10_222442.log`. The CSVs are shared separately
and are not in Git.

Verified counts (2026-11-11, header row excluded):

| File in `data/processed/working_2026-11-10_222442/` | Rows | Columns | One row per |
|---|---|---|---|
| `working_events.csv` | 11,286 | 13 | Ticketmaster event ID |
| `working_venues.csv` | 1,012 | 9 | Ticketmaster venue ID |
| `working_acs1_2025_metros.csv` | 24 | 8 | Metro area (`metro_area_geoid`) |
| `working_cbp2023_metros.csv` | 72 | 8 | Metro area + `naics_code` (711310, 711320, 7112) |
| `market_labels.csv` | 24 | 3 | Metro area: official Census name and short market label |
| `working_excluded_events.csv` | 157 | 5 | Event removed by the scope (`exclusion_reason`) |

Updated 2026-11-11 by Nick: after the dedup step (scripts/apply_dedup_decisions.py), the current working files are in working_dedup_v2: 11,119 events, 1,006 venues, 324 excluded; ACS, CBP, and market labels unchanged. See docs/project_decisions.md.

Updated 2026-11-18 by Nathan: the cross-listing pass (`docs/dedup_decisions_pass2.csv`) produced the **current working files** in `working_dedup_v3`: 10,904 events, 969 venues, 539 excluded; ACS (24), CBP (72) and market labels (24) unchanged. `working_dedup_v2` is kept unchanged. See "2026-11-18: Cross-listed event cleanup" in docs/project_decisions.md.

Updated 2026-11-19 by Nick: the genre exclusion (docs/genre_exclusion_decisions.csv) produced the current working files in working_dedup_v4: 10,895 events (Music 8,689, Sports 2,206), 965 venues, 548 excluded; ACS (24), CBP (72) and market labels (24) unchanged. The 9 Miscellaneous/Undefined events mentioned elsewhere in this file are now excluded. See '2026-11-19: Genre exclusion' in docs/project_decisions.md.

Updated 2026-11-21 by Nick: the current working files are now in working_dedup_v5: same rows as v4, with the 8 ERD-unused ACS/CBP columns removed (geo_name, population_moe, population_note, median_household_income_moe, median_household_income_note; note, employees_noise_flag, published). See '2026-11-20: ERD revisions' in docs/project_decisions.md.

Scope in brief:
- **Markets:** 24 Census metro areas, with each event assigned by its venue's
  metro. Dallas-Fort Worth is one market.
- **Events:** Music and Sports, plus 9 events in Ticketmaster's
  Miscellaneous or Undefined segments.
- **Exclusions:**
  - 85 ticket packages that duplicate a regular listing;
  - 69 events outside the 24 metros;
  - 3 non-event listings.
- **Census context:** ACS 2025 1-year and CBP 2023, at metro level only.

The working files are filtered from these **source files** in
`data/processed/` (full collection, kept unchanged):

| Source file | Rows | Columns | One row per |
|---|---|---|---|
| `ticketmaster_events_2026-11-10_222442.csv` | 11,443 | 91 | Ticketmaster event ID |
| `ticketmaster_excluded_2026-11-10_222442.csv` | 645 | 92 | Excluded non-event listing (`exclusion_reason`) |
| `venues_geocoded_2026-11-10_222442.csv` | 1,019 | 35 | Ticketmaster venue ID |
| `census_acs1_2025_2026-11-10_222442.csv` | 2,071 | 12 | Geography (`geo_level` + `geoid`) |
| `census_acs5_2024_2026-11-10_222442.csv` | 129,646 | 12 | Geography (`geo_level` + `geoid`) |
| `census_cbp2023_2026-11-10_222442.csv` | 7,302 | 12 | Geography + `naics_code` |
| `search_area_tracts_2026-11-10_222442.csv` | 22,088 | 9 | Search area + tract |

`census_acs5_2024` and `search_area_tracts` are kept for documentation only
(e.g. how much of each metro the 25-mile searches covered).

Other files in `data/processed/` and `data/raw/` are **not** part of the
working dataset:
- the LA/NYC pilot (`2026-11-02_203943`);
- the Census probe (`census_probe_2026-11-05_220517.csv`, `geocoder_2026-11-05_*.json`);
- the Ticketmaster Resale probe (`data/raw/ticketmaster_tmr/`);
- an empty `data/raw/seatgeek/`.

Raw sources for the working run:
- `data/raw/ticketmaster/2026-11-10_222442/`: 25 city files and
  `manifest.json`.
- `data/raw/census/2026-11-10_222442/`: `geocoder_venues.jsonl`,
  `acs1_2025.json`, `acs5_2024.json`, `cbp_2023.json`.
- Census reference files in `data/raw/census/`: Gazetteer, CBP bulk files,
  and the pilot's ACS table files.

Logs for the run are in `logs/`, named `*_2026-11-10_222442.log`.

Facts to keep in mind when working with these files (details in
`docs/data_sources.md` and `docs/project_decisions.md`):
- **IDs as text:** Census IDs and ZIP codes have leading zeros and must be
  read as text.
- **Missing values** stay blank, never zero:
  - `local_time` is blank for 245 events in `working_dedup_v3` (279 before
    the two dedup passes; time TBA or no specific time);
  - `genre` is blank for the 9 Miscellaneous/Undefined-segment events;
  - `subgenre` is kept for Sports only;
  - El Paso's CBP 711320 cell is unpublished (`published = False`, meaning
    0–2 establishments).
- **Placeholder labels:** genres "Other", "Undefined" and "Miscellaneous"
  are kept as Ticketmaster labels.
- **Belmont Park:** its 15 general-admission racing days are kept as live
  sporting events.
- **Search areas vs metros:** the source files' `search_cities` field is a
  25-mile circle, not city limits. The working files use the geocoded venue
  metro instead.
- **Prices** (source files only) are Ticketmaster *listed* price ranges, not
  verified face value. Pricing is not in the working scope.
- **Multi-value cells** (performers, promoters, presales, add-ons, DMAs)
  exist only in the source files. The working files have none, but 68
  event names contain " | " as part of the name itself (e.g. "Another
  Daughter | BESO | Shelby Ko").
- **Package listing kept:** one ticket package is kept, "Gretchen Wilson |
  Official Rio Ticket + Hotel Packages", because it is the only listing of
  that concert.

## How the Data Was Produced

Pipeline commands, in order, from the repository root (each script's
docstring documents its own usage):

```bash
.venv/bin/python scripts/collect_ticketmaster.py
.venv/bin/python scripts/convert_to_csv.py
.venv/bin/python scripts/geocode_venues.py
.venv/bin/python scripts/collect_census.py
.venv/bin/python scripts/evaluate_collection.py
```

Processing history of the working run:
- **2026-11-10:** collection.
  - 606 Ticketmaster requests (0 failed).
  - 1,020 venues geocoded.
  - 45 Census API requests (0 failed).
- **2026-11-11:** the non-event filter in `scripts/convert_to_csv.py` was
  tightened.
  - 500 more listings excluded: skating sessions, museum tours, stadium and
    arena tours.
  - `convert_to_csv.py` and `geocode_venues.py` were re-run from the saved
    raw data, with no new API requests. Raw data unchanged (checksums
    verified).
  - The venue file went from 1,020 to 1,019 rows.

To regenerate the CSVs from the saved raw data, rerun `convert_to_csv.py`
and `geocode_venues.py`. Do not rerun `collect_ticketmaster.py` to "refresh"
the working dataset: Ticketmaster only returns upcoming events, so a new run
would be a different snapshot.

## Phase 3 Documentation Requirements

The Phase 3 report must address four areas.

### 1. Dataset-to-table conversion

Maintain a factual record of:

- Which original CSV files were used.
- Which columns were retained, transformed, or excluded.
- How many records were imported.
- Which scripts or manual steps performed transformations.
- Any differences between the original and imported datasets.

Nathan and Nick are responsible for deciding the relational database
structure. Do not design tables or relationships on their behalf.

### 2. Import challenges and solutions

Maintain a technical record of:

- Import errors and their actual error messages.
- Data type conversion issues.
- Missing values and placeholder values.
- Duplicate or inconsistent identifiers.
- Character encoding problems.
- Foreign key or constraint errors.
- How Nathan and Nick resolved each issue.

Only document issues that actually occurred. Do not invent challenges or
solutions.

### 3. Data dictionary

Once Nathan and Nick have independently created their MySQL database, help
them retrieve and document factual metadata from the existing database,
including:

- Table names.
- Column names.
- Actual MySQL data types.
- Nullability.
- Primary and foreign key constraints.
- Column descriptions supplied or verified by Nathan and Nick.

Do not invent descriptions, infer unverified business definitions, or
design missing columns.

### 4. Business questions

Maintain a reference to the business questions written and approved by
Nathan and Nick.

Do not generate, rewrite, or select their questions. Record their final
wording exactly as supplied.

## Documentation Rules

- Keep factual technical notes separate from graded report writing.
- Cite file paths, scripts, logs, and database metadata when explaining
  technical decisions.
- Record actual observations rather than assumptions.
- Preserve original data and processing history.
- Do not fabricate missing values, transformations, errors, or results.
- Ask for clarification when a decision or implementation step is
  undocumented.

## Recommended Documentation Organization

All four files exist (as of 2026-11-18). The build log and data dictionary
are empty templates until the database is built.

- `docs/data_sources.md`: data collection and cleaning.
- `docs/database_build_log.md`: chronological record of database
  implementation and import issues.
- `docs/data_dictionary_reference.md`: factual metadata extracted from the
  completed database.
- `docs/project_decisions.md`: decisions recorded by Nathan and Nick,
  including the business questions they authored.

These documentation files are reference materials, not automatically
generated submission content.

Do not create or modify documentation files without explicit permission.

### Entry conventions (once those files exist)

These describe how to *record* information, not what the database should be.

- **Build log entries** (`docs/database_build_log.md`), one per event, newest
  last:
  - date and who did the step;
  - the source file(s), using the full name with the run stamp;
  - the action taken;
  - the exact command or SQL, if any;
  - the result: row counts before and after, and the exact error message
    if one occurred;
  - the fix, and who decided it.
- **Data dictionary entries** (`docs/data_dictionary_reference.md`):
  - generate from the live database, e.g. `information_schema`, with the
    query used and the date run;
  - descriptions only as written or confirmed by Nathan or Nick; otherwise
    leave them blank and marked "to be written".
- **Decision entries** (`docs/project_decisions.md`):
  - date, decision, who made it, and the reason as they stated it;
  - business questions verbatim, with the date approved.
- **Record row counts against the source.** For any imported data, compare
  with the counts in the "Working Dataset" table and explain differences.

## Collaboration rules

- Both teammates (Nathan and Nick) edit CLAUDE.md through their own Claude
  Code sessions.
- Always `git pull` before editing and push soon after.
- The progress log below is **append-only**: add new dated entries at the
  bottom, and never edit someone else's entry.
- Tag each entry with the author's name.
- Never commit data files. CSVs stay out of Git. Processed CSVs live outside
  the repo, in the `../processed copy` folder.
  - **Exception:** `docs/dedup_decisions.csv` and
    `docs/dedup_decisions_pass2.csv` are committed. They hold the team's
    cleaning decisions, not data, and `scripts/apply_dedup_decisions.py`
    reads them. They keep only the 5 decision columns (`event_id`, `action`,
    `reason`, `duplicate_of_event_id`, `note`). Ticketmaster fields such as
    event and venue names stay out of Git.

## Current phase

**Phase 3: database creation and business questions.** Started 2026-11-27;
due **Monday, November 30, 2026 at 11:59 PM**.

Phase 2 (the ER diagram) was submitted on 2026-11-21. The finalized design is
8 tables, 36 attributes and 7 relationships, recorded in
`docs/project_decisions.md` ("2026-11-19: Approved ERD design", "2026-11-20:
ERD revisions", "2026-11-21: Final ERD check"). Those decisions are final for
Phase 3 and are not being revisited.

**Inputs:** the finalized ERD, and the data in
`data/processed/working_2026-11-10_222442/working_dedup_v5/`.

**Phase 3 deliverables** (see the course requirements table above):
- a MySQL database with at least 6 tables (the ERD has 8), populated from
  `working_dedup_v5`;
- a 3–4 page report covering how the dataset was converted into tables,
  actual import challenges and solutions, a complete data dictionary, and at
  least 6 business questions of varying complexity.

**Database:** `ticket_market_analytics` (character set `utf8mb4`). Table names
are the ERD entity names in lowercase snake_case (e.g. `metro_area`). The
build decisions are in `docs/project_decisions.md` ("2026-11-27: Phase 3 build
decisions"); Nathan approved them and Nick is to confirm.

**Expected row counts after loading** (from the `working_dedup_v5` files,
verified 2026-11-27):

| Table | Rows | Comes from |
|---|---|---|
| `metro_area` | 24 | `market_labels.csv` |
| `metro_demographic` | 24 | `working_acs1_2025_metros.csv` |
| `industry` | 3 | distinct `naics_code`, `naics_label` in `working_cbp2023_metros.csv` |
| `metro_industry` | 72 | `working_cbp2023_metros.csv` |
| `venue` | 965 | `working_venues.csv` |
| `segment` | 2 | distinct `segment_id`, `segment` in `working_events.csv` |
| `genre` | 41 | distinct `genre_id`, `genre`, `segment_id` in `working_events.csv` |
| `event` | 10,895 | `working_events.csv` |

`working_excluded_events.csv` is not part of the ERD and is not loaded.

**Where the work is recorded:**
- `docs/phase3_handoff.md`: the handoff for Nick: what was built, why, how to
  reproduce it step by step with expected output, what remains, and a prompt
  to start a Claude session;
- `docs/database_build_log.md`: each build and import step, with exact
  commands and any actual errors (only issues that really occurred);
- `docs/data_dictionary_reference.md`: metadata generated from the live
  database with `scripts/extract_data_dictionary.py`; descriptions are written
  or confirmed by Nathan and Nick;
- `docs/project_decisions.md`: build decisions, and the business questions
  verbatim with the date approved.

Row counts can be checked against the source files with
`scripts/check_import_counts.py`.

## Phase 4 notes (for writing queries)

Recorded 2026-11-28 as supplied by Nick. The business questions are in
`docs/project_decisions.md` ("2026-11-28: Business questions (approved by
Nick and Nathan)").

- Consider using local_date, local_time, and status in queries (date functions like MONTH/DAYOFWEEK, time-based window functions, cancellation counts). No current question uses them; revisit when writing Phase 4 queries.
- LEFT JOIN: the data is fully connected, so LEFT JOIN only changes results where zeros matter. Natural use: Q2, CROSS JOIN metros × genres, then LEFT JOIN events to show genres with zero listings in a metro.
- Definitions to settle before writing queries:
  - Q4 distinct names: exact comparison gives 7,030; event_name's default collation (case/accent-insensitive) gives 6,984 with COUNT(DISTINCT). Pick one and state it.
  - Cancelled events (160): include or exclude in event counts; apply the same rule to all questions.
  - Q1 "active venues": every venue has at least one event, so active = venues with listings.
  - Q5/Q6 "compare": choose the measure (e.g., events per 100,000 residents, events per establishment, rankings).
- Technique map: inner joins and aggregates in all six; subqueries/CTEs in Q5 and Q6; window functions in Q3 (RANK, SUM() OVER PARTITION BY metro), Q2 (share within metro), and Q5 (ranking); CASE WHEN in Q2.

**Proposed methodology, added 2026-11-29 by Nathan Ho (Nick has not confirmed).**
Details and evidence are in `docs/project_decisions.md` ("2026-11-29: Phase 3 report
review decisions"). Methodology only; no queries are written yet.

- **Status rule for all six questions:** exclude `cancelled` listings, keep `rescheduled` listings. Effect on `working_dedup_v5`: 10,895 to 10,735 event listings; 961 of 965 venues have a counted listing; exact distinct names 7,030 to 6,959. Use the term "event listings" throughout.
- **Q1:** event listing count and venue count per metro, kept as separate measures; venues = the 961 with a counted listing.
- **Q2:** primary measure is the Music/Sports share of each metro's event listings; secondary is a genre breakdown. 423 of the 984 metro-genre combinations have no listings once cancelled listings are excluded, so the LEFT JOIN idea in the notes above applies to the genre layer.
- **Q3:** two measures per metro: the top venue's share and the top 3 venues' combined share of the metro's event listings. Venue IDs are not physical buildings (122 venue IDs share an exact name with another venue ID; 259 venues share coordinates with another venue).
- **Q4:** both the distinct event name count and the unique-title ratio (distinct names / event listings). Use exact names: the default collation of `event_name` is case- and accent-insensitive, so the exact comparison must be made explicitly.
- **Q5:** event listings per 100,000 residents, and a comparison of each metro's rank on that measure with its rank on median household income.
- **Q6:** event listings compared with both establishments and employees, summing the three NAICS codes (they are not nested). El Paso's NAICS 711320 cells are NULL (suppressed, true value 0 to 2): flag El Paso's industry totals as incomplete and never treat NULL as zero.
- **Where the shared definitions go in the report:** one "Definitions" note below the six questions (status rule, "event listings", exact names, El Paso), so the questions stay short. Question wording is to be finalized by Nathan and Nick.

## Oral Defense Study Points

MAIN POINT — Candidate keys in METRO_AREA:
- Q: "market_label determines census_metro_name. Isn't that a transitive dependency?"
- A: No. Both are unique for every metro, so each is a candidate key. A transitive dependency requires a non-key attribute determining another non-key attribute. Lecture (Data Modeling Part 2): "JOB_CLASS → CHG_HOUR is not a transitive dependency because JOB_CLASS is a candidate key." We chose metro_area_geoid as the PK because it is the stable Census identifier shared across all source files.

OTHER POINTS:
- Identifying vs. non-identifying: solid lines (METRO_AREA→METRO_DEMOGRAPHIC, METRO_AREA→METRO_INDUSTRY, INDUSTRY→METRO_INDUSTRY) because the parent PK is part of the child PK; dashed lines for the other four. METRO_DEMOGRAPHIC and METRO_INDUSTRY meet the lecture's definition of weak entities.
- 2NF: only METRO_INDUSTRY has a composite PK; naics_label depends only on naics_code, so it lives in INDUSTRY.
- 3NF: genre/segment names are not stored in EVENT; geo_name not stored in METRO_DEMOGRAPHIC.
- Attribute optionality vs. relationship participation: bold/plain = whether a column can be blank; circles on lines = whether zero related rows are allowed. FKs are required because every child must belong to exactly one parent.
- Dropped columns (8): geo_name (duplicate of census_metro_name in METRO_AREA (data redundancy)), ACS margin-of-error and note columns, and CBP note, employees_noise_flag, and published. None support our business questions; the note columns were determined by other non-key columns (transitive-dependency pattern), and median_household_income_note was empty for all 24 metros. They were also removed from the working CSVs (working_dedup_v5).
- El Paso: the one METRO_INDUSTRY row (NAICS 711320) has blank establishments and employees because Census suppressed them (fewer than 3 businesses). Blank means suppressed: the true count is between 0 and 2 (fewer than 3 establishments), so it is not necessarily zero. SQL aggregates skip NULLs, so results are unaffected; mention it in the report.
- VENUE address fields: 10 ZIP codes map to multiple city names as written, 9 after trimming whitespace from venue_city ('Las Vegas' vs 'Las Vegas '). Most remaining cases are neighborhood or borough naming variants (e.g., Foxboro/Foxborough, Flushing/Queens), so ZIP does not determine city in our data; we kept address fields together as standard practice.
- Event names containing " | " are titles, not lists, so they are atomic.
- market_label is required (bold): it is unique and never blank, making it a candidate key alongside census_metro_name.

## Progress log

### 2026-11-11 — Nick Silva
- Received the processed CSVs from Nathan and profiled all files. Row counts match the documented numbers (11,443 events, 1,019 venues, 645 excluded, 2,071 ACS1, 129,646 ACS5, 7,302 CBP, 22,088 search-area tracts).
- Three extra files in the folder look like pilot runs (ticketmaster_events/excluded 2026-11-02, census_probe 2026-11-05); need to confirm with Nathan that they're superseded.
- Findings to discuss for the ERD:
  - A GEOID is unique only together with geo_level (and with naics_code in CBP).
  - Many columns are pipe-delimited multi-value fields: attractions, promoters, genres, presales, add-ons, markets, quality_flags.
  - 394 tracts belong to more than one search area, and 25 events matched both Dallas and Fort Worth.
  - CBP NAICS codes are nested (7113 is the parent of 711310/711320; 7112 is the parent of 711211), so summing across codes double-counts.
  - 2,380 CBP rows are suppressed.
  - Event statuses include 162 cancelled, 89 rescheduled, and 363 offsale (docs/data_sources.md lists 362 because it counts only Music (211) and Sports (151); 1 more offsale event has segment "Miscellaneous").
- Next step: Nathan and I decide what data to trim, then begin normalization and the ERD.

### 2026-11-11 — Nathan Ho
- Nathan and Nick agreed the reduced working scope. Every decision and reason is in `docs/project_decisions.md`.
  - **Direction:** live-event activity (volume first, then variety via distinct event names and genre mix) across 24 Census metro markets, with ACS and CBP as context.
  - **Pricing** dropped (coverage too uneven).
- New `scripts/build_working_dataset.py` builds `data/processed/working_2026-11-10_222442/` (log: `logs/build_working_2026-11-10_222442.log`) from the processed CSVs. The 52 original raw/processed data files are unchanged (checksums verified).
- **Markets:** events are assigned by venue metro. Dallas and Fort Worth are combined; San Francisco-Oakland and San Jose stay separate. 69 events outside the 24 metros are excluded.
- **Events kept:** ID, name, URL, status, local date/time, segment and genre (names and IDs), Sports-only subgenre, venue ID, ticketing platform.
  - Dropped: performers, promoters, pricing, sales and presales, and other ticketing and venue extras.
- **Non-events excluded:**
  - 85 ticket packages that duplicate a regular listing (hotel, Wizards VIP, PBR and Hondo multi-day, F1);
  - an art-museum reception and an F1 afterparty package;
  - a Zumba fitness class.

  Kept: the 15 Belmont Park racing days and the Gretchen Wilson hotel-package listing (the only listing of that concert).
- **Census:** ACS 2025 1-year and CBP 2023 (711310, 711320, 7112) at metro level. El Paso 711320 is unpublished and kept as missing. ACS 5-year and the search-area tracts are kept for documentation only.
- **Final working counts:** 11,286 events (Music 8,981, Sports 2,296, Misc 6, Undefined 3), 1,012 venues, 24 markets, 24 ACS rows, 72 CBP rows, 157 excluded.
  - All checks pass: no duplicate IDs, every event's venue and every venue's market exist, and working + excluded = 11,443 source events.
- **Answer to Nick's question:** the 2026-11-02 (LA/NYC pilot) and 2026-11-05 (Census probe) files are superseded and not part of the working dataset.
- Next step: Nathan sends Nick the working CSVs; then normalization and the ERD.

### 2026-11-11 — Nick Silva
- Received Nathan's 6 working CSVs and checked them against his entry: file names, row and column counts, exclusions and reference checks all match. 3 venue ZIP codes have stray spaces (`' 32210'`, `'90731 '`, `'07506 '`); not yet handled.
- **Duplicate-listing cleanup**, agreed by Nathan and Nick. Details, reason codes and checks are in `docs/project_decisions.md`.
  - Decisions are per event in `docs/dedup_decisions.csv` (185 rows: 167 EXCLUDE, 18 KEEP; committed as a documented exception to the no-CSV rule, decision columns only).
  - New `scripts/apply_dedup_decisions.py` runs **after** `build_working_dataset.py`. It reads the 6 working CSVs and writes a new copy to `<input folder>/working_dedup_v2/`; the inputs are not changed. My run: `python3 scripts/apply_dedup_decisions.py --input-dir "../processed copy"`.
  - Excluded: 76 ticket tiers, 36 multi-night passes, 40 F1 zone listings (one GA listing kept per race day), 11 duplicate copies of the same show, 4 non-events.
  - 6 Las Vegas Grand Prix venues had no events left and were dropped, so every venue still has at least one event. Excluded events can reference venues that are not in the venues file.
- **New counts:** 11,119 events, 324 excluded, 1,006 venues; ACS (24), CBP (72) and market labels (24) unchanged. All checks pass.
- Nathan: to get the same files, run the script with `--input-dir data/processed/working_2026-11-10_222442`.
- Next step: business questions, description of operations and business rules, then entities, ERD, primary keys and normalization (ERD due Nov 19).

### 2026-11-11 — Nick Silva
- Local file note (Nick's machine only): the 6 pre-dedup working files were moved from '../processed copy' to '../processed copy/Archive'. Current files are in '../processed copy/working_dedup_v2'. If the dedup step ever needs to be re-run on Nick's machine, use: python3 scripts/apply_dedup_decisions.py --input-dir '../processed copy/Archive' --output-dir '../processed copy/working_dedup_v2'. Nathan's setup is unaffected.

### 2026-11-11 — Nick Silva (end of session / stopping point)
- Status: data cleanup is complete. Current working files are in working_dedup_v2 (11,119 events, 1,006 venues, 324 excluded, 24 markets). Dedup committed in 9a24429; archive note in 11f5028.
- Waiting on: Nathan to run apply_dedup_decisions.py and confirm his counts match (11,119 / 1,006 / 324, "Problems: none"), then log it here.
- Next session starts with:
  1. git pull, then check whether Nathan logged his reproduction run.
  2. Brainstorm business questions together (Nick and Nathan write them.
  3. Then the ERD process: business rules → entities and relationships → ERD → primary keys → normalization.
- Deadline: Phase 2 ERD due Nov 19.

### 2026-11-11 — Nathan Ho
- Pulled Nick's commits 9a24429, 11f5028 and 470f7e1 (clean fast-forward, no conflicts) and reproduced the dedup output on my machine.
  - Command: `python3 scripts/apply_dedup_decisions.py --input-dir data/processed/working_2026-11-10_222442`.
  - Output: `data/processed/working_2026-11-10_222442/working_dedup_v2/`.
- Result matches Nick's run:
  - the log ends with "Problems: none";
  - 11,119 events, 1,006 venues, 324 excluded, with ACS (24), CBP (72) and market labels (24) unchanged.
- Extra checks:
  - Las Vegas has 944 events and 62 venues;
  - 110 excluded rows reference venues not in the venues file;
  - the events file is the input minus exactly the 167 EXCLUDE rows, with other rows identical;
  - the three copied files are identical to the input.
- The input working files, `scripts/build_working_dataset.py` and `docs/dedup_decisions.csv` are unchanged (checksums before and after match).

### 2026-11-18 — Nathan Ho
- **Finished: cross-listed event cleanup (second dedup pass), approved by Nick.** Details, rule, reason codes, checks and limitations are in `docs/project_decisions.md` ("2026-11-18: Cross-listed event cleanup").
  - **Problem:** 230 event pairs shared date, time and name under different venue IDs, mostly the same show sold on two platforms.
  - **Result:** 215 copies removed (213 duplicates, 2 probable); 12 separate pairs left alone; 3 pairs unresolved with both copies kept (The War And Treaty and Dee Dee Bridgewater have status conflicts; Boy Golden is flagged for manual review).
  - **Retention rule (platform-neutral):** status conflict → flag; then real genre; then venue has an address; then venue ID with more events (a consistency rule, not an accuracy claim); then lowest event ID.
- **What changed:**
  - New `docs/dedup_decisions_pass2.csv` (221 rows: 215 EXCLUDE, 6 KEEP; decision columns only, under the same exception as `docs/dedup_decisions.csv`).
  - `scripts/apply_dedup_decisions.py` has a new `--expected-exclude` option (default 167), so it can run a second decisions file. No other logic changed.
  - **New output:** `data/processed/working_2026-11-10_222442/working_dedup_v3/`.
    - Counts: 10,904 events, 969 venues (37 emptied venue IDs dropped), 539 excluded; ACS, CBP and labels unchanged.
    - Checks: "Problems: none"; no duplicate event IDs; every event's venue exists; events + excluded = 11,443.
    - `working_dedup_v2` is unchanged.
- **Limitations recorded:**
  - 70 genre disagreements between copies;
  - 2 probable duplicates and 3 unresolved pairs;
  - 33 remaining tier/VIP/presale listings;
  - duplicate venue IDs and the room-versus-venue question;
  - ZIP and whitespace issues.
- **Data cleaning is finished.** No further cleaning investigation before the ERD.
- **Next steps (not done yet).** The ERD is due **Sunday, November 22**; we are building it together in **Lucidchart**.
  1. Nick: pull, then get the `working_dedup_v3` files (sent by Nathan, or reproduce with `python3 scripts/apply_dedup_decisions.py --input-dir '../processed copy/working_dedup_v2' --decisions docs/dedup_decisions_pass2.csv --expected-exclude 215 --output-dir '../processed copy/working_dedup_v3'`). Check the counts: 10,904 / 969 / 539, "Problems: none".
  2. Nathan and Nick finalize our **six business questions** and record them verbatim in `docs/project_decisions.md`.
  3. Nathan and Nick decide the database **entities and relationships**.
  4. Nathan and Nick build the **ERD together in Lucidchart**.

### 2026-11-19 — Nick Silva
- Reproduced Nathan's `working_dedup_v3` output from my `working_dedup_v2` files using his command: `python3 scripts/apply_dedup_decisions.py --input-dir '../processed copy/working_dedup_v2' --decisions docs/dedup_decisions_pass2.csv --expected-exclude 215 --output-dir '../processed copy/working_dedup_v3'`.
- Counts match Nathan's 2026-11-18 entry: 10,904 events, 969 venues, 539 excluded; ACS 24, CBP 72, market labels 24. The log ends with "Problems: none".
- Inputs unchanged (`working_dedup_v2` and `docs/dedup_decisions_pass2.csv` checksums verified before and after).
- My current working files are in '../processed copy/working_dedup_v3'.

### 2026-11-19 — Nick Silva
- **Genre exclusion**, agreed by Nathan and Nick. Details in `docs/project_decisions.md` ("2026-11-19: Genre exclusion").
  - Excluded the 9 events in `working_dedup_v3` with a blank `genre_id` (6 Miscellaneous, 3 Undefined), reason `missing_genre_id`.
  - Only the Music and Sports segments remain, so the SEGMENT table will have 2 rows.
  - New `docs/genre_exclusion_decisions.csv` (9 rows, all EXCLUDE; decision columns only, same exception as the other decision files), generated from the data.
  - 4 venues had no events left and were dropped: CityChurch, Hollywood Improv (The Lab), THE ROOF + THE ROOM, The MET Church.
- **New counts:** 10,895 events (Music 8,689, Sports 2,206), 965 venues, 548 excluded; ACS 24, CBP 72, market labels 24 unchanged. Events + excluded = 11,443. The log ends with "Problems: none"; v3 and the decisions file were unchanged (checksums verified).
- My current working files are in '../processed copy/working_dedup_v4'.
- Nathan, to reproduce v4 (no script change): `python3 scripts/apply_dedup_decisions.py --input-dir data/processed/working_2026-11-10_222442/working_dedup_v3 --decisions docs/genre_exclusion_decisions.csv --expected-exclude 9 --output-dir data/processed/working_2026-11-10_222442/working_dedup_v4`. Expected: 10,895 / 965 / 548, "Problems: none".

### 2026-11-19 — Nick Silva
- Nathan and Nick finalized the Phase 2 ERD design (8 tables, 7 relationships, crow's-foot notation, built in Lucidchart, data source `working_dedup_v4`). Recorded verbatim in `docs/project_decisions.md` ("2026-11-19: Approved ERD design").

### 2026-11-21 — Nick Silva
- **ERD-unused columns dropped from the working CSVs**, agreed by Nathan and Nick, so the data matches the revised ERD. Details in `docs/project_decisions.md` ("2026-11-20: ERD revisions").
  - New `scripts/drop_erd_unused_columns.py` drops 8 columns: geo_name, population_moe, population_note, median_household_income_moe, median_household_income_note from `working_acs1_2025_metros.csv`; note, employees_noise_flag, published from `working_cbp2023_metros.csv`. The other 4 files are copied byte for byte.
  - My run: `python3 scripts/drop_erd_unused_columns.py --input-dir '../processed copy/working_dedup_v4' --output-dir '../processed copy/working_dedup_v5'`. The log ends with "Problems: none".
- **Counts in v5:** ACS 24 rows (3 columns), CBP 72 rows (5 columns); events 10,895, venues 965, excluded 548 and market labels 24, all byte-identical to v4. Remaining values identical to v4; the El Paso 711320 row is still present with blank establishments and employees. Archive, v2, v3 and v4 unchanged (checksums verified).
- My current working files are in '../processed copy/working_dedup_v5'.
- Nathan, to reproduce v5 from your v4: `python3 scripts/drop_erd_unused_columns.py --input-dir data/processed/working_2026-11-10_222442/working_dedup_v4 --output-dir data/processed/working_2026-11-10_222442/working_dedup_v5`. Expected: ACS 24 rows / 3 columns, CBP 72 rows / 5 columns, "Problems: none".
- New sections: "Oral Defense Study Points" in this file (above the Progress log) and "2026-11-20: ERD revisions" in `docs/project_decisions.md`.

### 2026-11-21 — Nathan Ho
- Pulled Nick's commit 5546a6a (clean fast-forward, no conflicts) and reproduced `working_dedup_v5` from my `working_dedup_v4` files with his command, with no script change: `python3 scripts/drop_erd_unused_columns.py --input-dir data/processed/working_2026-11-10_222442/working_dedup_v4 --output-dir data/processed/working_2026-11-10_222442/working_dedup_v5`.
- Result matches Nick's run:
  - the log ends with "Problems: none";
  - ACS 24 rows, 3 columns (`metro_area_geoid`, `population`, `median_household_income`);
  - CBP 72 rows, 5 columns (`metro_area_geoid`, `naics_code`, `naics_label`, `establishments`, `employees`);
  - events, venues, excluded events and market labels copied byte for byte (10,895 / 965 / 548 / 24).
- Extra checks:
  - every remaining ACS and CBP value is identical to v4;
  - GEOIDs are still 5 characters;
  - the El Paso 711320 CBP row (metro 21340) is the only row with blanks.
- My `working_dedup_v4` files and `scripts/drop_erd_unused_columns.py` are unchanged (checksums before and after match).
- My current working files are in `data/processed/working_2026-11-10_222442/working_dedup_v5`.

### 2026-11-21 — Nick Silva
- **Final ERD check**, verified against '../processed copy/working_dedup_v5'. Details in `docs/project_decisions.md` ("2026-11-21: Final ERD check"). The approved eight-table design is unchanged; no scripts or data changed.
  - **market_label** is now required: 24 unique, nonblank values, so it is a candidate key alongside census_metro_name.
  - **ZIP/city:** 10 ZIPs map to multiple city names as written, 9 after trimming whitespace from venue_city. Two venue_city values have a trailing space ("Las Vegas ", "Brooklyn "), to handle in the Phase 3 import.
  - **event_url:** 10,869 distinct across 10,895 events (4 URLs shared by 30 events on different dates); not a key, no change.
  - **Diagram:** legend and data sources box removed to match the professor's ERD examples.
- Updated the "Oral Defense Study Points": replaced the VENUE address-fields point and added the market_label point.

### 2026-11-21 — Nick Silva (end of session / stopping point)
- Phase 2 ERD submitted (TicketMarketAnalytics_ERD_1page.pdf, one landscape page, exported from draw.io). Final design: 8 tables, 36 attributes, 7 relationships, current data in working_dedup_v5. Next session starts with git pull, then Phase 3 (database build and report, due Nov 30). Phase 3 import notes are already recorded: event names with double quotes, ZIP codes with stray spaces, two venue_city values with trailing spaces ('Las Vegas ', 'Brooklyn '), and the El Paso NULL counts.

### 2026-11-27 — Nathan Ho
- Started Phase 3 (due Monday Nov 30, 11:59 PM). Pulled Nick's commits `c480c0c` and `17dc34c`; "Current phase" in this file now says Phase 3.
- MySQL 9.5.0 is running on my Mac. Server settings (`local_infile` OFF, default collation `utf8mb4_0900_ai_ci`, strict `sql_mode`) are recorded in `docs/database_build_log.md`. Nothing has been created on the server yet, and the `working_dedup_v5` CSVs are unchanged (checksums recorded in the build log).
- **Six build decisions** recorded in `docs/project_decisions.md` ("2026-11-27: Phase 3 build decisions"), approved by me; **Nick to confirm**:
  1. database `ticket_market_analytics`, character set `utf8mb4`;
  2. `utf8mb4_bin` on the four Ticketmaster ID columns (IDs that differ only in letter case would otherwise be merged or silently skipped on load);
  3. column types, lengths and NULL rules matching the ERD, lowercase table names, `UNIQUE` on `census_metro_name` and `market_label`;
  4. latitude/longitude as `DECIMAL(18,15)`, nullable;
  5. staging tables (`stg_`) filled from the CSVs, validated, copied into the final tables, and dropped only after all final checks pass;
  6. cleaning rules: trim the four venue text columns, `NULLIF` on the 12 nullable columns, ACS values validated as whole numbers before casting.
- `scripts/extract_data_dictionary.py` now includes a `Collation` column.
- Tests behind these decisions ran on throwaway MySQL servers, not on the project database; they are labeled as tests in the build log.
- **Next:** turn on local file loading for the load, create the 8 tables, load and validate the staging tables, copy into the final tables, run the final checks, drop the staging tables, then generate the data dictionary. Business questions and the report are still to be confirmed by Nathan and Nick.

### 2026-11-27 — Nathan Ho (database built)
- **The database is built.** `ticket_market_analytics` has the 8 ERD tables, loaded from `working_dedup_v5`: `metro_area` 24, `segment` 2, `industry` 3, `venue` 965, `genre` 41, `metro_demographic` 24, `metro_industry` 72, `event` 10,895. Every step, with its result, is in `docs/database_build_log.md`; the decisions behind it are in `docs/project_decisions.md` ("2026-11-27: Phase 3 build decisions").
- **Reproducible:** the numbered scripts in `sql/` (01 to 08) build the same database on another machine. `sql/README.md` says how to run them, with relative paths and no passwords. Nick: run them on your machine and compare with the build log.
- **Checks:** 57 staging checks (Step 5) and 77 final checks (Step 7) all passed; the six `working_dedup_v5` CSVs were never changed (checksums re-verified); the 5 staging tables were dropped only afterwards; `local_infile` is off again.
- **One correction made along the way:** `CAST(NULLIF(local_time, '') AS TIME)` returns wrong times in MySQL 9.5, so `local_time` is loaded with `CASE WHEN ... THEN NULL ELSE CAST(...) END` (Decision 6 and the build log).
- **Data dictionary:** metadata extracted and verified in `docs/data_dictionary_reference_generated.md`
- **Still to do before Nov 30, 11:59 PM:** Nick confirms the six build decisions and reproduces the build; write the column descriptions; write at least 6 business questions (record them verbatim in `docs/project_decisions.md`); confirm or write the 3 to 4 page report.

### 2026-11-27 — Nathan Ho (handoff written)
- Wrote `docs/phase3_handoff.md` for Nick: the final database and row counts, the six decisions, the exact commands to reproduce the build on his machine (prerequisites, working directories, expected output for every step), the validation checks, which issues were real vs found in rehearsals, where everything is, and a ready-to-paste prompt for his Claude session. Added `sql/v5_checksums.sha256` so he can verify his six CSV files first.
- **Nick: start with `docs/phase3_handoff.md`.** Reproduce the build with the existing scripts (no redesign), record your results in `docs/database_build_log.md` tagged with your name, and confirm the six decisions in `docs/project_decisions.md`.
- Stopping point: database built and verified on Nathan's machine; everything committed. Not done yet: Nick's reproduction, column descriptions, at least 6 business questions, the 3 to 4 page report (due Monday Nov 30, 11:59 PM).

### 2026-11-28 — Nick Silva
- **Reproduced Nathan's Phase 3 build** on my Mac with **MySQL 8.0.46** (Nathan used 9.5.0), using the existing `sql/` scripts and `scripts/extract_data_dictionary.py` with no changes, from my own `working_dedup_v5` files (checksums match `sql/v5_checksums.sha256` before and after the load).
- **Steps 0–9 all PASS:** 0 load and insert warnings; 57/57 staging checks, 77/77 final checks and 14/14 cleanup checks; the same 8 tables and row counts (24 / 2 / 3 / 965 / 41 / 24 / 72 / 10,895); `local_infile` off again. My generated data dictionary is identical to Nathan's (`docs/data_dictionary_reference_generated.md`). **No version differences** between 8.0.46 and 9.5.0 (final checks 38 and 49 confirm `local_time` is stored correctly). Every step is in `docs/database_build_log.md`, tagged "(Nick)".
- **Confirmed all six Phase 3 build decisions** (dated line added under "2026-11-27: Phase 3 build decisions" in `docs/project_decisions.md`).
- **Remaining for Phase 3** (due Mon Nov 30, 11:59 PM): column descriptions, at least 6 business questions, and the 3–4 page report.

### 2026-11-28 — Nick Silva
- **Business questions recorded:** the six questions approved by Nick and Nathan are in `docs/project_decisions.md` ("2026-11-28: Business questions (approved by Nick and Nathan)"), verbatim.
- **Phase 4 notes added:** new section "Phase 4 notes (for writing queries)" above the Oral Defense Study Points: columns to consider (local_date, local_time, status), where LEFT JOIN matters, definitions to settle (Q4 distinct names, cancelled events, Q1 active venues, Q5/Q6 measures), and a technique map.
- **Remaining for Phase 3** (due Mon Nov 30, 11:59 PM): column descriptions and the 3–4 page report.

### 2026-11-29 — Nick Silva (Phase 3 report draft and session summary)

**Status:** The Phase 3 report draft is complete and ready for Nathan's review: "Ticket Market Analytics Phase 3 Report" (Word, 4 pages, Times New Roman 12). Nick is sending it to Nathan directly; it is not in the repo. Due Mon Nov 30, 11:59 PM.

**What was done this session (Nov 28–29):**
- Local setup: added /usr/local/mysql/bin to Nick's PATH and reset Nick's local MySQL root password through Workbench (not stored anywhere in the repo).
- Reproduced Nathan's Phase 3 build on MySQL 8.0.46 (Steps 0–9 all PASS, data dictionary identical, no version differences) and confirmed the six build decisions (see earlier entries and docs/database_build_log.md).
- Recorded the six business questions and the "Phase 4 notes" section (earlier entries).
- Filled in all 36 column and 8 table descriptions in docs/data_dictionary_worksheet.md, each checked against the data. Corrected the El Paso wording to "suppressed: true count 0 to 2, not necessarily zero."
- Verified extra facts used in the report: ticketing_platform equals the event_url domain without "www." for all 10,895 events; 22 Music and 19 Sports genres; subgenre is NULL for all Music events and 4 Sports events; 259 venues share exact coordinates with another venue; 9 ZIP codes map to two city names (after trimming); 1,123 events have genre "Other"; one New York event (Jan 27, 2027) is named only "@" and looks like a placeholder listing.
- Built the report. After the professor shared a sample data dictionary ("Brightline Goods"), the dictionary section was restructured to match it: tables at a glance (rows and what one row represents), column tables (type, null, key, description), what empty values mean, a Relationships section (including metro_industry resolving the many-to-many between metros and industries), and a Data quality notes section.
- Report sections: (1) conversion: sources, cleaning funnel 645 non-events filtered → 11,443 → 157 / 167 / 215 / 9 removed → 10,895 events at 965 venues, 3NF normalization, staging build, and a statement that the tables match our Phase 2 ERD; (2) import challenges, described as found (data analysis or rehearsal, none on the real build): case-sensitive IDs, blank values, the time-conversion bug, messy text and numbers, special characters, plus 57/77 checks and Nick's 8.0.46 rebuild; (3) data dictionary; (4) the six approved business questions.
- Precision fixes made during review: only Ticketmaster ID columns use utf8mb4_bin (all FKs use matching collations); 11,443 is after the 645 non-event filter; Nick's 167-listing pass included a few non-events; the time check is part of the final checks (not added because of the bug); scope is "listings," not "activity."

**Note: report descriptions differ from the worksheet.** To fit 4 pages and follow the professor's format, some descriptions in the report are shorter than in docs/data_dictionary_worksheet.md (e.g., "Primary key;" / "Foreign key to X;" openers removed since the Key column shows them; establishments, employees, local_date, genre, subgenre, venue_name, market_label, event_url, ticketing_platform reworded). The facts are the same. Optional follow-up after submission: sync the worksheet to the report wording.

**Nathan, please check in the report:**
- the who-did-what lines in section 1;
- the challenges in section 2;
- the data quality notes in section 3.
Every number was verified against this repo.

**Two soft spots (minor, accepted for now):**
1. The business questions are a bit broad; some ("How does... compare") don't name a specific measure. Fine for Phase 3; define the measures when writing Phase 4 queries (see "Phase 4 notes").
2. The report is dense: fitting the full data dictionary format into 4 pages meant 9-pt table text and tight spacing.

**One thing to watch:** the data dictionary intro says "the five venue location columns" instead of naming them (venue_city, venue_state, venue_postal_code, venue_latitude, venue_longitude). They're marked Null = yes in the venue table, but list them by name if that reads clearer.

**Next steps:** after Nathan signs off, submit on Canvas, download the submission to confirm it opens, and log the submission here. Phase 4 (SQL queries and charts) is due Dec 9.

### 2026-11-30 — Nick Silva
- Phase 3 submitted on Canvas as a PDF ('Ticket Market Analytics Phase 3 Report', 4 pages), including Nathan's review corrections, the final business questions (Q6 updated wording), and the El Paso clarification. Submission downloaded and verified as the correct file. Next: Phase 4 (SQL queries and charts), due Dec 9; start from the 'Phase 4 notes' section in CLAUDE.md and the 2026-11-29 final business questions in docs/project_decisions.md.

### 2026-12-05 — Nick Silva
- Phase 4 queries finalized and signed off by Nick and Nathan: sql/phase4_queries.sql.
- 8 queries covering all six business questions: Q1 market size, Q2a Music/Sports share
  and vague-genre share, Q2b genres listed and top genre, Q3 top-1 and top-3 venue share,
  Q4 title variety, Q5a listings per 100k vs income rank, Q5b average rate by income
  quartile, Q6 listings per establishment and per 1,000 employees (El Paso flagged as
  Census-suppressed).
- Queries use joins, GROUP BY, CASE inside SUM, CTEs, and ROW_NUMBER / RANK / NTILE.
  Dropped from earlier drafts: the summary scorecard query, the Q3 High/Moderate label,
  the hand-computed correlation (r = -0.07 will be computed in the visualization tool),
  and COLLATE.
- Definition change from Phase 3: titles are now compared case-insensitively (MySQL default),
  giving 6,913 distinct titles vs 6,959 with exact matching. Only Chicago, Nashville and
  New York change slightly; no findings change. Documented in the file header.
- All 8 queries ran clean on Nick's MySQL 8.0.46 (24 rows each, 4 for Q5b).
- Next: build the visualizations PDF from these results, then submit the .sql and PDF on
  Canvas by Dec 9 and download both to verify. Phase 5 (video) is also due Dec 9.

### 2026-12-06 — Nick Silva
- Built the Phase 4 visualizations in Tableau Cloud (free trial, ends around Dec 18).
  Workbook: "Ticket Market Analytics Phase 4 Visualizations" on Nick's Tableau Cloud site.
  A .twbx backup is saved locally (not committed; workbook files are not submitted).
- Charted 3 of the 6 questions: Q1 market size, Q2 Music vs Sports balance, Q5 supply per
  resident vs income. Q3, Q4 and Q6 are answered by their queries and findings in
  sql/phase4_queries.sql (Q3 venue concentration is the first to add if there's time).
- Data: CSV exports of Q1, Q2a and Q5a from MySQL Workbench (24 rows each; listings total
  10,735, venues 961). CSVs are kept outside the repo and are not committed.
- Charts:
  - Q1 Market Size: horizontal bars, listings by metro, sorted descending, venues in tooltip.
    Title: "New York lists more events than LA and Las Vegas combined".
  - Q2 Event Mix: 100% stacked bars, Sports vs Music share by metro, sorted by Sports share,
    whole-number % labels, 50% reference line (4 metros are majority Sports).
    Axis "Share of listings (%)", legend title "Segment".
    Title: "Sports share ranges from 69% (Oklahoma City) to 9% (New York)".
  - Q5 Supply vs Income: scatter of median household income vs listings per 100k, orange
    linear trend line, dashed line at the 8.9 overall rate.
    Title: "Listings per resident don't rise with income (r = -0.07)".
- Q5 statistics from Tableau's trend line: R-squared = 0.0055 (r = -0.07), p-value = 0.73.
  Use in the report and video: "Income explains less than 1% of the variation in listings
  per resident, and the trend isn't statistically significant."
- Final PDF: docs/phase4/Ticket Market Analytics Phase 4 Visualizations.pdf (4 pages: cover
  page plus one page per chart with the business question and a source line). All chart
  values were checked against the query results.
- Nathan: please review the PDF and sql/phase4_queries.sql before we submit.
- Next: submit sql/phase4_queries.sql and the visualizations PDF on Canvas by Dec 9 and
  download both to verify. Phase 5 (video, max 15 min, one business question per slide,
  no SQL on slides) is also due Dec 9.

**Naming conventions (use these in the final report and video):**
- "Segment" = the top-level event category, Music or Sports (matches the segment table,
  the Phase 3 data dictionary, and Q2a). Do not use "event type" or "category".
- "Listings" (not events, sales or attendance); "metro" for the 24 market areas.
- Music + Sports = 100% of listings: the data has only these two segments.
- Chart labels are rounded to whole numbers, so a metro's two shares can add to 101%
  (e.g. Oklahoma City 68.5% + 31.5% shows as 69% + 32%).

### 2026-12-06 — Nathan Ho
- Independently reproduced the Phase 4 results: ran Nick's submission SQL file (`sql/phase4_queries.sql`) against my local `ticket_market_analytics` database on MySQL 9.5.0. All 8 queries executed successfully and the results match Nick's findings.
- Both environments have now executed the queries successfully: Nick's MySQL 8.0.46 and my MySQL 9.5.0.
- No changes made to the SQL file or the visualizations PDF. Still to check: the actual Phase 4 rubric, before deciding whether any additional work is needed (e.g. subquery requirement, which questions are charted).

### 2026-12-07 — Nick Silva
- Per Nathan's review: rewrote Q5a's CTE as a derived table (subquery in FROM) so the file
  shows both subquery styles from the rubric. Window functions and results are unchanged
  (all 24 rows identical), so the Q5 chart and PDF are unaffected.
- Phase 4 files are final: sql/phase4_queries.sql and
  docs/phase4/Ticket Market Analytics Phase 4 Visualizations.pdf. Next: submit on Canvas.

### 2026-12-07 — Nick Silva
- Phase 4 submitted on Canvas: Ticket Market Analytics Phase 4 Queries.sql (matches
  sql/phase4_queries.sql) and Ticket Market Analytics Phase 4 Visualizations.pdf
  (matches docs/phase4/). Downloaded both back from Canvas to verify.
- Next: Phase 5 video (max 15 min, one business question per slide, no SQL on slides),
  due Dec 9.
