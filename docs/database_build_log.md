# Database Build Log

Chronological record of building and loading the MySQL database (Phase 3).
Add one entry per step or problem, newest last. Record what actually
happened, including the exact error text, so the Phase 3 report's "import
challenges and solutions" section can be written from real events.

Entry format (from CLAUDE.md, "Entry conventions"):

- **Date and who:** e.g. 2026-11-23, Nathan
- **Source file(s):** full name with the run stamp and folder, e.g.
  `working_dedup_v3/working_events.csv` (run `2026-11-10_222442`)
- **Action:** what was done
- **Command or SQL:** the exact statement, in a code block
- **Result:** row counts before and after, and the exact error message if one
  occurred
- **Fix and who decided it:** if there was a problem

Row-count checks can be produced with `scripts/check_import_counts.py` and
compared with the counts in CLAUDE.md, "Working Dataset".

## Entries

### 2026-11-27: MySQL setup check (Nathan; read-only checks run by Claude)

- **Source files:** none loaded yet.
- **Action:** read-only check of the MySQL installation on Nathan's Mac. No
  database or table was created or changed, and no password was entered.
- **Commands:** `mysql --version`, `mysqld --version`,
  `mysqladmin --no-defaults ping`, `brew services list`,
  `mysql_config_editor print --all`, `mysql --help`.
- **Result:**
  - MySQL 9.5.0 (Homebrew, Apple silicon) is installed and the server is
    running as a Homebrew service. Data directory
    `/opt/homebrew/var/mysql` (216 MB); about 37 GB of disk free.
  - The `root` account requires a password. Pinging without one returned:
    `Access denied for user 'root'@'localhost' (using password: NO)`.
  - No saved login paths (`mysql_config_editor`) and no `~/.my.cnf`.
  - The `mysql` client reports `local-infile FALSE` (client-side default).
  - **Not yet checked** (needs a login): the server's `local_infile`
    setting, default character set and collation, and `sql_mode`.
- **Fix / decision:** none needed yet. Next step is for Nathan to run the
  server-side check and record the output here.

### 2026-11-27: MySQL server settings check (Nathan)

- **Source files:** none loaded yet.
- **Action:** Nathan ran a read-only check of the server settings in the
  `mysql` client as `root` and pasted the output. No database or table was
  created or changed.
- **Command:**

  ```sql
  SHOW GLOBAL VARIABLES
  WHERE Variable_name IN ('local_infile', 'character_set_server',
                          'collation_server', 'sql_mode', 'secure_file_priv');
  SHOW DATABASES;
  ```

- **Result:**

  | Variable | Value |
  |---|---|
  | `character_set_server` | `utf8mb4` |
  | `collation_server` | `utf8mb4_0900_ai_ci` |
  | `local_infile` | `OFF` |
  | `secure_file_priv` | `NULL` |
  | `sql_mode` | `ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION` |

  `SHOW DATABASES` listed 6 databases from other work plus the system
  schemas. None is for this project.
- **What this means for the build:**
  - `local_infile = OFF`: `LOAD DATA LOCAL INFILE` is disabled until it is
    turned on at the server and the client connects with `--local-infile=1`.
  - `secure_file_priv = NULL`: server-side `LOAD DATA INFILE` (without
    `LOCAL`) is disabled entirely, so loads must use `LOCAL`.
  - `utf8mb4_0900_ai_ci` is **case- and accent-insensitive**. Ticketmaster
    IDs that differ only in letter case (6 genre IDs, 18 venue IDs and 565
    event IDs in `working_dedup_v5`) would compare as equal, so ID columns
    need a case-sensitive collation.
  - `STRICT_TRANS_TABLES` is on, so values that don't fit a column raise an
    error instead of being silently truncated.
- **Fix / decision:** none yet. Open decisions: database name, ID collation,
  column types, how to load SEGMENT/GENRE/INDUSTRY.

### 2026-11-27: Collation test on a throwaway server (run by Claude for Nathan; not the project database)

- **Purpose:** find out how the server default collation handles Ticketmaster
  IDs that differ only in letter case, before choosing the collation
  (Decision 2 in `docs/project_decisions.md`).
- **What was used:** a temporary MySQL 9.5.0 server started in a scratch
  folder on port 3399 with `--local-infile=1` (for the test only), then
  stopped and deleted. Nathan's server, databases and settings were not
  touched. Source file: `working_dedup_v5/working_events.csv` (10,895 rows).
- **Note:** this was a test, **not** an import challenge on the project
  database. If a collation error or skipped rows happen on the real load,
  log them as separate entries.
- **Results:**

  | Test | Result |
  |---|---|
  | Primary key with the default collation, inserting genre IDs `KnvZfZ7vAde` and `KnvZfZ7vAdE` | `ERROR 1062 (23000): Duplicate entry 'KnvZfZ7vAdE' for key 'g_default.PRIMARY'` |
  | Same table with `COLLATE utf8mb4_bin` on the ID | Both rows stored; `WHERE genre_id = 'knvzfz7vade'` returned 0 rows |
  | Foreign key between columns with different collations | `ERROR 3780 (HY000): Referencing column 'genre_id' and referenced column 'genre_id' in foreign key constraint 'ev_mismatch_ibfk_1' are incompatible.` |
  | Foreign key with matching `utf8mb4_bin` on both sides | Created without error |
  | `LOAD DATA LOCAL INFILE` of all 10,895 events into a primary key with the default collation | **10,610 rows loaded, 285 warnings.** No error was raised: with `LOCAL`, duplicate-key errors become warnings and the rows are skipped |
  | Same load with `utf8mb4_bin` on `event_id` | 10,895 rows loaded, 0 warnings |
  | `COUNT(DISTINCT event_name)` | 7,030 under `utf8mb4_bin`; 6,984 under the default collation |

- **Why it matters:** under the default collation a `LOCAL` load drops the
  colliding rows silently (285 here, from 565 event IDs in 280 groups). After
  every load, check `SHOW WARNINGS` and compare row counts with the source.
- **Decision:** `utf8mb4_bin` on the four Ticketmaster ID columns, approved
  by Nathan (Decision 2).

### 2026-11-27: Data dictionary extractor now reports collation (Nathan approved; change made by Claude)

- **Action:** `scripts/extract_data_dictionary.py` now selects
  `COLLATION_NAME` from `information_schema.COLUMNS` and shows it as a
  `Collation` column in the generated tables (blank for non-text columns).
  No other behavior changed; `scripts/check_import_counts.py` is unaffected.
- **Test:** run against a throwaway MySQL 9.5.0 server (see the next entry),
  with a small `genre`/`event` schema. The `utf8mb4_bin` ID columns and the
  foreign-key pair showed `utf8mb4_bin`, text columns showed
  `utf8mb4_0900_ai_ci`, and `DATE`/`INT` columns showed blank. It has not
  been run against the project database, which does not exist yet.

### 2026-11-27: Latitude/longitude and ZIP load tests on a throwaway server (run by Claude; not the project database)

- **Purpose:** check how `LOAD DATA LOCAL` handles coordinates and ZIP codes
  before choosing types (Decisions 3 and 4 in `docs/project_decisions.md`).
- **What was used:** a temporary MySQL 9.5.0 server in a scratch folder on
  port 3399, with the default strict `sql_mode`, then stopped and deleted.
  Nathan's server and databases were not touched. Source file:
  `working_dedup_v5/working_venues.csv` (965 rows).
- **Note:** these are tests, **not** import challenges on the project
  database. Log any real occurrence separately.
- **Results:**

  | Test | Result |
  |---|---|
  | Latitude/longitude into `DECIMAL(10,7)` | 965 rows loaded; 194 rounding warnings (102 latitudes and 92 longitudes have more than 7 decimals); largest change 0.00000005 degrees (about 0.56 cm) |
  | Same columns into `DECIMAL(18,15)` | 965 rows, 0 warnings, values identical to the file |
  | Same columns into `DOUBLE` | 965 rows, 0 warnings |
  | Distinct latitude/longitude pairs | 808 in both `DECIMAL(10,7)` and `DECIMAL(18,15)` |
  | ZIP `' 32210'` (stray leading space) loaded untrimmed into `CHAR(5)` | stored as `' 3221'` with 1 warning; no error was raised |

- **Why it matters:** with `LOCAL`, a value that does not fit is truncated
  with a warning instead of failing, so a wrong value can be stored without
  an error. ZIP codes must be trimmed in the `LOAD DATA` statement, and the
  warnings checked after every load.

### 2026-11-27: Staging-table test for the derived tables on a throwaway server (run by Claude; not the project database)

- **Purpose:** compare ways to fill `segment`, `genre` and `industry`, which
  have no source file of their own (Decision 5 in
  `docs/project_decisions.md`).
- **What was used:** a temporary MySQL 9.5.0 server in a scratch folder on
  port 3399, then stopped and deleted. Nathan's server and databases were not
  touched. Source files: `working_dedup_v5/working_events.csv` (10,895 rows)
  and `working_cbp2023_metros.csv` (72 rows).
- **Note:** these are tests, **not** import challenges on the project
  database. Log any real occurrence separately.
- **Results:**

  | Test | Result |
  |---|---|
  | Load both files into staging tables (ID columns `utf8mb4_bin`) | 10,895 and 72 rows, 0 warnings |
  | Dependency checks in SQL: `genre_id` determines `segment_id` and `genre`; `segment_id` determines `segment`; `naics_code` determines `naics_label` | 0 violations each |
  | `INSERT ... SELECT DISTINCT` into `segment`, `genre` and `industry` | 2, 41 and 3 rows, 0 warnings |
  | Same staging with the **default** collation on `genre_id` | `COUNT(DISTINCT genre_id)` = 38 instead of 41 (3 pairs of IDs merge) |
  | Loading `working_events.csv` straight into `genre` with `LOAD DATA LOCAL` (duplicates skipped) | 41 rows, but **10,854 warnings** |

- **Why it matters:** staging tables must use the same collation on the ID
  columns, or `DISTINCT`/`GROUP BY` on those IDs merges different genres.
  The direct load reaches the right count but drowns any real warning in
  10,854 routine ones.

### 2026-11-27: Cleaning-rule tests on staging tables on a throwaway server (run by Claude; not the project database)

- **Purpose:** test how stray spaces, blank cells, numbers written as
  `2620945.0` and special characters behave when copied from staging tables,
  before fixing the cleaning rules (Decision 6 in
  `docs/project_decisions.md`).
- **What was used:** a temporary MySQL 9.5.0 server in a scratch folder on
  port 3399, then stopped and deleted. Nathan's server and databases were not
  touched. Source files: the five CSVs in `working_dedup_v5` loaded into
  `VARCHAR` staging tables (`stg_event`, `stg_venue`, `stg_market_label`,
  `stg_acs`, `stg_cbp`).
- **Note:** these are tests, **not** import challenges on the project
  database. Log any real occurrence separately.
- **Results:**

  | Test | Result |
  |---|---|
  | Load the five files into staging | 10,895 / 965 / 24 / 24 / 72 rows, 0 warnings each |
  | Special characters in `event_name` after staging | 62 with double quotes, 558 with commas, 268 with non-ASCII characters, 68 with ` \| `; longest name 347 characters; all intact |
  | Leading or trailing spaces in staging (MySQL `TRIM`) | `venue_name` 11, `venue_address` 17, `venue_city` 2, `venue_postal_code` 3; none in any other column |
  | The same count in Python | `venue_name` 12: venue `rZ7HnEZ17rfqV` ends in a non-breaking space (bytes `C2A0`), which `TRIM` does not remove |
  | `TRIM` + replacing the non-breaking space, or `REGEXP_REPLACE(col, '^[[:space:]]+\|[[:space:]]+$', '')` | 12 / 17 / 2 / 3 values changed (names / addresses / cities / ZIPs) |
  | `'2620945.0'` text into `INT` (directly, or via `CAST(... AS DECIMAL(12,0))`) | 24 rows, 0 warnings both ways; population 880,884 to 20,112,448, sum 120,585,924 |
  | Blank cell into `INT` without `NULLIF` | `ERROR 1366 (HY000): Incorrect integer value: '' for column 'est' at row 24` |
  | Blank cell into `DECIMAL(18,15)` without `NULLIF` | `ERROR 1366 (HY000): Incorrect decimal value: '' for column 'v' at row 1` |
  | Blank `local_time` into `TIME` without `NULLIF` | **no error and 0 warnings**; 245 rows stored as `00:00:00`, 0 NULLs |
  | Same with `NULLIF(local_time, '')` | 245 NULLs, 0 warnings |
  | Blank `subgenre` into `VARCHAR` without `NULLIF` | 8,693 empty strings and 0 NULLs, so `COUNT(subgenre)` returned 10,895 |
  | Same with `NULLIF(subgenre, '')` | 8,693 NULLs; `COUNT(subgenre)` returned 2,202 |
  | `local_date` text into `DATE` | 10,895 rows, 0 warnings, 2026-11-12 to 2027-01-31 |

- **Why it matters:** a blank time becomes a made-up `00:00:00` with no
  warning, and blank text becomes an empty string instead of NULL. Every
  nullable column needs `NULLIF(col, '')` when it is copied out of staging.
- **Also observed (Python, not a MySQL test):** 16 event names contain a
  non-breaking space or similar inside the name (not at the ends). They are
  not touched by edge trimming.

### 2026-11-27: Checksums of the six `working_dedup_v5` files before building (Nathan; run by Claude)

- **Source files:** `data/processed/working_2026-11-10_222442/working_dedup_v5/`
- **Action:** record a SHA-256 checksum of each CSV before any database work,
  so it can be shown afterwards that the files were not changed. The files
  are only read by `LOAD DATA`.
- **Command:** `cd data/processed/working_2026-11-10_222442/working_dedup_v5 && shasum -a 256 *.csv`
- **Result:**

  | File | SHA-256 |
  |---|---|
  | `market_labels.csv` | `001a3da0962f983d2eaa503e72f449379b0d93f034c84e3e02131b297a5859d1` |
  | `working_acs1_2025_metros.csv` | `9a48d11937086c71fd5f55fcec73cfd5c20ffdabd8277f935cfa9f98d6c3f766` |
  | `working_cbp2023_metros.csv` | `406d7314c24ea60077037306be7895a2906697938c0e3dd2aa92e95cedd9d21a` |
  | `working_events.csv` | `6a8346d6137be3401dfa1718b04e7a280baf24f8975df5975bca6b58cdd94d02` |
  | `working_excluded_events.csv` | `33b8b1e1a7a89250987930e65d4d5c1188d82f8f0e33008c67b43d4bd94fedf7` |
  | `working_venues.csv` | `f07211ad1b2cdf9b5caf926986192987eebcda0d7d35fc5f81283f9fe2801940` |

- **Next:** run the same command after the load and before the staging tables
  are dropped; the values must match.

### 2026-11-27: Step 1, create the database (Nathan)

- **Source files:** none (no data read in this step).
- **Script:** `sql/01_create_database.sql`
- **Action:** Nathan ran the script in a Mac terminal from the repository
  root, as `root`. It creates the project database with the character set
  from Decision 1. The script writes `COLLATE utf8mb4_0900_ai_ci` explicitly
  (the same as this server's default) so the database is identical on any
  MySQL 8.0+ server.
- **Command:**

  ```bash
  mysql -u root -p --table < sql/01_create_database.sql
  ```

- **Result** (output pasted by Nathan):

  | database_name | character_set | collation |
  |---|---|---|
  | `ticket_market_analytics` | `utf8mb4` | `utf8mb4_0900_ai_ci` |

- **Not shown in the pasted output:** the two checks that are expected to
  return no rows (the database absent before the step, no tables after it).
  With `--table`, an empty result prints nothing. No error was reported.
- **Fix / decision:** none needed.

### 2026-11-27: Step 2, create the 8 tables (Nathan)

- **Source files:** none (no data read in this step).
- **Script:** `sql/02_create_tables.sql`
- **Action:** Nathan ran the script in a Mac terminal from the repository
  root, as `root`. It creates the 8 tables of the approved ERD, parents
  first, with the types, `NOT NULL` rules, keys and collations from Decisions
  2, 3 and 4, then runs five checks. No error was reported.
- **Command:**

  ```bash
  mysql -u root -p --table < sql/02_create_tables.sql
  ```

- **Results** (output pasted by Nathan; all five checks match the expected
  values):

  | Check | Expected | Result |
  |---|---|---|
  | A: tables and columns | 8 and 36 | 8 and 36 |
  | B: foreign-key columns whose collation matches the parent column | 7 of 7 | 7 of 7 `match` |
  | C: columns using `utf8mb4_bin` | 7 | 7 |
  | D: columns that allow NULL | 12 | 12 |
  | E: `UNIQUE` keys on `metro_area` | `census_metro_name` and `market_label` | both, `NON_UNIQUE = 0` |

  - **B (foreign keys):** `event.genre_id` to `genre.genre_id`, `event.venue_id`
    to `venue.venue_id` and `genre.segment_id` to `segment.segment_id` use
    `utf8mb4_bin` on both sides. `metro_demographic.metro_area_geoid`,
    `metro_industry.metro_area_geoid`, `metro_industry.naics_code` and
    `venue.metro_area_geoid` use `utf8mb4_0900_ai_ci` on both sides.
  - **C (`utf8mb4_bin` columns):** `event.event_id`, `event.genre_id`,
    `event.venue_id`, `genre.genre_id`, `genre.segment_id`,
    `segment.segment_id`, `venue.venue_id`.
  - **D (nullable columns):** `event.event_url`, `event.local_time`,
    `event.subgenre`, `event.ticketing_platform`,
    `metro_industry.establishments`, `metro_industry.employees`,
    `venue.venue_address`, `venue.venue_city`, `venue.venue_state`,
    `venue.venue_postal_code`, `venue.venue_latitude`,
    `venue.venue_longitude`.
  - **E (`metro_area` keys):** `PRIMARY` on `metro_area_geoid`,
    `uq_metro_area_census_metro_name` and `uq_metro_area_market_label`.
- **Fix / decision:** none needed. The tables are empty; the data is loaded
  in Steps 4 to 6.

### 2026-11-27: Step 3, create the staging tables (Nathan)

- **Source files:** none (no data read in this step).
- **Script:** `sql/03_create_staging_tables.sql`
- **Action:** Nathan ran the script in a Mac terminal from the repository
  root, as `root`. It creates the five staging tables (`stg_event`,
  `stg_venue`, `stg_market_label`, `stg_acs`, `stg_cbp`). Each has the
  columns of its CSV in header order, all as text (`VARCHAR(500)`; the four
  Ticketmaster ID columns `VARCHAR(100)` with `utf8mb4_bin`), no keys and no
  constraints. The script then runs four checks.
- **Command:**

  ```bash
  mysql -u root -p --table < sql/03_create_staging_tables.sql
  ```

- **Result:** Nathan reported that all four checks matched the expected
  values. The output itself was not pasted into the session, so the numbers
  below are the expected values, not a transcript:

  | Check | Expected |
  |---|---|
  | A: columns per staging table | `stg_acs` 3, `stg_cbp` 5, `stg_event` 13, `stg_market_label` 3, `stg_venue` 9 |
  | B: columns using `utf8mb4_bin` | 5 (`stg_event.event_id`, `genre_id`, `segment_id`, `venue_id`; `stg_venue.venue_id`) |
  | C: keys or constraints on staging tables | none (no rows) |
  | D: tables in the database; rows in each staging table | 13; 0 |

- **Before running:** the column order of each staging table was checked
  against the header row of its `working_dedup_v5` CSV (all five match).
- **Fix / decision:** none needed.

### 2026-11-27: Verification of the local `working_dedup_v5` files before loading (Nathan; run by Claude)

- **Source files:** `data/processed/working_2026-11-10_222442/working_dedup_v5/`
- **Action:** read-only check that the files about to be loaded are the
  finalized `v5` files and not an older version.
- **Result:**
  - **Path:** the folders `working_dedup_v2` to `working_dedup_v5` exist under
    `working_2026-11-10_222442`; a search of Desktop, Downloads and Documents
    found only one folder named `working_dedup_v5`. The five paths used by
    `sql/04b_load_staging.sql` (`working_dedup_v5/<file>.csv`) all exist when
    run from `working_2026-11-10_222442`.
  - **Checksums:** the SHA-256 of all six files equals the values recorded in
    the earlier "Checksums ... before building" entry (6 of 6).
  - **Rows and columns** (header excluded; every row has the expected number
    of fields): `working_events.csv` 10,895 × 13; `working_venues.csv`
    965 × 9; `market_labels.csv` 24 × 3; `working_acs1_2025_metros.csv`
    24 × 3 (`metro_area_geoid`, `population`, `median_household_income`);
    `working_cbp2023_metros.csv` 72 × 5 (`metro_area_geoid`, `naics_code`,
    `naics_label`, `establishments`, `employees`);
    `working_excluded_events.csv` 548 × 5. These match the counts recorded in
    `docs/project_decisions.md` for `v5`.
  - **Lineage:** events, venues, excluded events and market labels are
    byte-identical to `working_dedup_v4` and differ from the older
    `working_dedup_v3`. The `v5` folder's `drop_erd_unused_columns.log` ends
    with "Problems: none". File modification time: Nov 21 13:00:42 2026.
- **Limit of this check:** the checksums were recorded from these same local
  files earlier today, so they show the files have not changed since then.
  Nick's copies were not compared, because no checksums from his machine are
  recorded.
- **Fix / decision:** none needed.

### 2026-11-27: Step 4, load the CSVs into the staging tables (Nathan)

- **Source files:** the five CSVs in `working_dedup_v5` read by the load
  (`working_events.csv`, `working_venues.csv`, `market_labels.csv`,
  `working_acs1_2025_metros.csv`, `working_cbp2023_metros.csv`).
  `working_excluded_events.csv` is not loaded. The files were only read.
- **Scripts:** `sql/04a_enable_local_infile.sql`, `sql/04b_load_staging.sql`,
  `sql/04c_disable_local_infile.sql`
- **Setting change (approved by Nathan):** `local_infile` is a global server
  setting. Nathan approved turning it on temporarily and asked for it to be
  turned off immediately after the load, not at the end of the build.
- **Commands** (all as `root`, in a Mac terminal):

  ```bash
  # 4a, from the repository root
  mysql -u root -p --table < sql/04a_enable_local_infile.sql

  # 4b, from the folder that contains working_dedup_v5
  cd data/processed/working_2026-11-10_222442
  mysql -u root -p --local-infile=1 --default-character-set=utf8mb4 --table < ../../../sql/04b_load_staging.sql

  # 4c, back in the repository root
  cd ../../..
  mysql -u root -p --table < sql/04c_disable_local_infile.sql
  ```

- **Result** (reported by Nathan; the output itself was not pasted into the
  session, so the numbers below are the expected values he confirmed):

  | Part | Result |
  |---|---|
  | 4a: `local_infile` | 0 before, 1 after |
  | 4b: warnings after each of the 5 loads | 0, 0, 0, 0, 0 |
  | 4b check A: staging rows | `stg_event` 10,895; `stg_venue` 965; `stg_market_label` 24; `stg_acs` 24; `stg_cbp` 72 |
  | 4b check B: distinct IDs, case-sensitive | 10,895 event IDs; 965 venue IDs; 41 genre IDs; 2 segment IDs |
  | 4b check C: special characters in event names | 62 with double quotes; 558 with commas; 268 with non-ASCII characters; 68 with ` \| `; longest name 347 characters |
  | 4c: `local_infile` | 1 before, **0 after (confirmed by Nathan)** |

- **Checks made before loading:** the local `working_dedup_v5` files were
  verified (checksums, rows and columns) in the earlier "Verification ..."
  entry. A rehearsal on a throwaway server (not the project database) showed
  that without 4a the load stops with error 3948, and without the
  `--local-infile=1` flag it stops with error 2068.
- **Fix / decision:** none needed. No import errors occurred.

### 2026-11-27: Step 5, validate the staging data (Nathan)

- **Source files:** none read; the script only reads the staging tables loaded
  in Step 4.
- **Script:** `sql/05_validate_staging.sql` (57 read-only checks, each with an
  expected value, the actual value and PASS or FAIL; the final row counts the
  failures).
- **Action:** Nathan ran the script in a Mac terminal from the repository
  root, as `root`, before anything was copied into the final tables
  (Decision 5). Nothing was changed by this step.
- **Command:**

  ```bash
  mysql -u root -p --table < sql/05_validate_staging.sql
  ```

- **Result** (full output pasted by Nathan): **all 57 checks PASS; FAILED
  CHECKS = 0.** In every row the actual value equals the expected value:

  | Group | Checks | Actual values |
  |---|---|---|
  | Row counts | 1 to 5 | `stg_event` 10,895; `stg_venue` 965; `stg_market_label` 24; `stg_acs` 24; `stg_cbp` 72 |
  | Dependencies and distinct values | 6 to 12 | 0 violations each for `genre_id` to `segment_id` and `genre`, `segment_id` to `segment`, `naics_code` to `naics_label`; 2 segment IDs; 41 genre IDs (case-sensitive); 3 NAICS codes; 4 status values |
  | Key uniqueness | 13 to 19 | 0 duplicates for `event_id`, `venue_id`, `metro_area_geoid` (labels and ACS), `census_metro_name`, `market_label`, and (`metro_area_geoid`, `naics_code`) |
  | Blanks in future `NOT NULL` columns | 20 to 24 | 0 in each of the five tables |
  | Foreign-key coverage | 25 to 31 | 0 events without a venue; 0 venue, ACS or CBP rows without a metro; 0 metros without an ACS row; 0 metros without exactly 3 CBP rows; 0 venues without an event |
  | Decision 6 whitespace counts | 32 to 36 | `venue_name` 12; `venue_address` 17; `venue_city` 2; `venue_postal_code` 3; 0 rows with edge whitespace in any column that is not trimmed |
  | Decision 6 blank counts | 37 to 42 | `local_time` 245; `subgenre` 8,693; `venue_address` 16; `establishments` 1; `employees` 1; 0 in the seven other nullable columns |
  | ACS whole numbers and CBP counts | 43 to 48 | 24 of 24 `population` and 24 of 24 `median_household_income` values are digits followed by `.0`; 0 values above the `INT` limit; 71 non-blank `establishments` and 71 non-blank `employees`, all digits only |
  | Formats and lengths | 49 to 57 | 0 invalid dates, times, ZIP codes or coordinates; 0 values too long for their final column in any table |

- **Decision applied:** the ACS whole-number check required by Nathan in
  Decision 6 passed, so the `.0` values can be cast safely in Step 6.
- **Fix / decision:** none needed. The data may be transferred (Step 6).

### 2026-11-27: Step 6 rehearsal on a throwaway server found a wrong expression (run by Claude; not the project database)

- **Purpose:** rehearse `sql/06_populate_tables.sql` on a throwaway MySQL 9.5.0
  server (scratch folder, port 3399, deleted afterwards) with the real
  `working_dedup_v5` data loaded into staging. Nathan's server and databases
  were not touched.
- **Note:** this was a rehearsal, **not** an import challenge on the project
  database. Nothing from it has been run on Nathan's server.
- **Result:** the first version of the script failed at the `event` insert:

  ```text
  ERROR 1292 (22007) at line 93: Truncated incorrect INTEGER value: '12:00:00'
  ```

  The cause was the expression `CAST(NULLIF(local_time, '') AS TIME)` from
  Decision 6. Compared with the staging text:

  | Expression for `local_time` | Non-blank rows that differ from `CAST(local_time AS TIME)` |
  |---|---|
  | `CAST(NULLIF(local_time, '') AS TIME)` | **10,650 of 10,650** (`12:00:00` became `00:00:12`) |
  | `TIME(NULLIF(local_time, ''))` | 10,650 of 10,650 |
  | `CASE WHEN local_time = '' THEN NULL ELSE CAST(local_time AS TIME) END` | 0 |
  | `NULLIF(local_time, '')` inserted straight into a `TIME` column | 0 |

  The earlier cleaning-rule test (entry "Cleaning-rule tests on staging
  tables") checked only the NULL count for this case, not the stored times;
  the straight insert happens to be correct, the explicit `CAST` form is not.
- **Fix:** the script now uses the `CASE` form. Decision 6 was corrected (see
  "Correction to Decision 6" in `docs/project_decisions.md`).
- **Other conversions checked** against the staging text, 0 differences each:
  latitude and longitude (`CAST(NULLIF(x, '') AS DECIMAL(18,15))`),
  `establishments` and `employees`, and the ACS casts.
- **Corrected script, results on the throwaway server:**
  - 0 warnings after each of the 8 inserts; row counts 24, 2, 3, 965, 41, 24,
    72, 10,895 (all PASS);
  - `local_time`: 245 NULLs, 0 invented `00:00:00` values, 0 wrong times;
  - `local_date`, event names, statuses and URLs: 0 differences from staging;
  - `venue`: 0 wrong coordinates, 0 values with edge whitespace left,
    `venue_address` NULL for 16, venue `rZ7HnEZ17rfqV` trimmed to 10
    characters;
  - `metro_demographic`: population sum 120,585,924, Austin 2,620,945;
  - `metro_industry`: 0 wrong counts, 1 row with NULL counts (El Paso).
- **Transaction behavior tested:** running the script again on filled tables
  stopped at the first insert with `ERROR 1062 (23000): Duplicate entry
  '12420' for key 'metro_area.PRIMARY'` and changed nothing. With a staging
  value broken on purpose (a venue pointing at a metro that does not exist),
  the script stopped with `ERROR 1452 (23000) ... foreign key constraint
  fails` at the `venue` insert, and all 8 tables were left empty (the
  transaction rolled back).

### 2026-11-27: Step 6, populate the final tables (Nathan)

- **Source files:** none read; the script copies from the validated staging
  tables.
- **Script:** `sql/06_populate_tables.sql` (corrected version, after the
  rehearsal finding recorded above)
- **Action:** Nathan ran the script in a Mac terminal from the repository
  root, as `root`. It copies the staging data into the 8 final tables in one
  transaction, parents first (`metro_area`, `segment`, `industry`, `venue`,
  `genre`, `metro_demographic`, `metro_industry`, `event`), with foreign keys
  switched on and the Decision 6 cleaning rules (trim the four venue text
  columns, blank to NULL, ACS casts, `local_time` via `CASE`). The staging
  tables were not changed.
- **Command:**

  ```bash
  mysql -u root -p --table < sql/06_populate_tables.sql
  ```

- **Result** (full output pasted by Nathan): no error; the warning count
  after each of the 8 inserts was **0**; the row-count table shows PASS for
  every table:

  | Table | Expected | Actual | Result |
  |---|---|---|---|
  | `metro_area` | 24 | 24 | PASS |
  | `segment` | 2 | 2 | PASS |
  | `industry` | 3 | 3 | PASS |
  | `venue` | 965 | 965 | PASS |
  | `genre` | 41 | 41 | PASS |
  | `metro_demographic` | 24 | 24 | PASS |
  | `metro_industry` | 72 | 72 | PASS |
  | `event` | 10,895 | 10,895 | PASS |

- **Fix / decision:** none needed on the project database. The staging tables
  are still in place; they are dropped only after the Step 7 final checks
  pass (Decision 5).

### 2026-11-27: Step 7, final checks on the populated tables (Nathan)

- **Source files:** none read; the script only reads the 8 final tables and
  the 5 staging tables.
- **Script:** `sql/07_final_checks.sql` (77 read-only checks, each with an
  expected value, the actual value and PASS or FAIL).
- **Action:** Nathan ran the script in a Mac terminal from the repository
  root, as `root`, before the staging tables were dropped (Decision 5).
- **Command:**

  ```bash
  mysql -u root -p --table < sql/07_final_checks.sql
  ```

- **Result** (full output pasted by Nathan): **all 77 checks PASS; FAILED
  CHECKS = 0.** In every row the actual value equals the expected value:

  | Group | Checks | Actual values |
  |---|---|---|
  | A. Structure | 1 to 7 | 13 tables (8 final + 5 staging); 36 columns in the final tables; 7 foreign-key columns, 0 with a collation different from the parent; 7 `utf8mb4_bin` columns; 12 columns that allow NULL; 2 `UNIQUE` keys on `metro_area` besides the primary key |
  | B. Row counts | 8 to 15 | `metro_area` 24; `segment` 2; `industry` 3; `venue` 965; `genre` 41; `metro_demographic` 24; `metro_industry` 72; `event` 10,895 |
  | C. Orphans and empty parents | 16 to 29 | 0 orphan rows for each of the 7 foreign keys; 0 metros without venues or a demographic row or exactly 3 industry rows; 0 venues or genres without events; 0 segments without genres; 0 industries without `metro_industry` rows |
  | D. Values against staging | 30 to 38 | 0 missing, extra or different rows in each of the 8 tables; 0 events whose `local_time` differs from the source text |
  | E. Nothing lost by splitting | 39 to 41 | 0 events whose segment, genre or IDs rebuilt through `genre` and `segment` differ from the original row; 0 `naics_label` differences; 0 `market_label` differences |
  | F. NULLs and cleaning | 42 to 50 | NULL `local_time` 245; `subgenre` 8,693; `venue_address` 16; `establishments` 1; `employees` 1; 0 NULLs in the 7 other nullable columns; 0 empty strings; 0 invented `00:00:00` times; 0 venue text values with edge whitespace |
  | G. Spot values from the CSV files | 51 to 77 | Austin population 2,620,945 and income 102,427; population sum 120,585,924; income sum 2,390,556; Austin NAICS 7112 establishments 28 and 711310 employees 660; El Paso 711320 NULL row 1; CBP sums 5,671 establishments and 158,097 employees; events New York 2,319, Los Angeles 973, Las Vegas 930, El Paso 70; New York venues 117; Mezzrow 253 events; Music 8,689 and Sports 2,206; onsale 10,291 and cancelled 160; Rock 1,676, Jazz 1,387, Other 1,123; dates 2026-11-12 to 2027-01-31; 7,030 distinct event names; latitude sum 35,867.716865 and longitude sum -92,871.581492 |

- **Note on the output:** in check 48 the printed description reads "not ')"
  because of a quoting slip in the label text only (the check itself is
  correct). The script was regenerated afterwards with the label "not empty
  text"; nothing else changed.
- **Fix / decision:** none needed. All final checks passed, so the staging
  tables may be dropped (Step 8).

### 2026-11-27: Step 8a, `working_dedup_v5` checksums re-verified before dropping the staging tables (Nathan; run by Claude)

- **Source files:** `data/processed/working_2026-11-10_222442/working_dedup_v5/`
- **Action:** after the Step 7 final checks passed and before the staging
  tables were dropped (Decision 5), the SHA-256 checksums of the six CSV files
  were recomputed and compared with the values recorded in the "Checksums ...
  before building" entry. Read-only.
- **Command:**

  ```bash
  cd data/processed/working_2026-11-10_222442/working_dedup_v5 && shasum -a 256 *.csv
  ```

- **Result:** **6 of 6 checksums match** the recorded values, so the files
  were not changed by Steps 4 to 7 (they were only read by `LOAD DATA`). The
  modification time of all six files is still Nov 21 13:00.
- **Fix / decision:** none needed. The staging tables may be dropped.

### 2026-11-27: Step 8b, drop the staging tables (Nathan)

- **Source files:** none.
- **Script:** `sql/08_drop_staging_tables.sql`
- **Action:** after Step 7 passed and the `working_dedup_v5` checksums were
  re-verified (Step 8a), Nathan ran the script in a Mac terminal from the
  repository root, as `root`. It drops only `stg_event`, `stg_venue`,
  `stg_market_label`, `stg_acs` and `stg_cbp`, each named explicitly, then runs
  14 checks.
- **Command:**

  ```bash
  mysql -u root -p --table < sql/08_drop_staging_tables.sql
  ```

- **Result** (reported by Nathan; the output itself was not pasted into the
  session, so the values below are the expected values he confirmed): **all 14
  checks PASS; FAILED CHECKS = 0.**

  | Check | Expected |
  |---|---|
  | Tables in the database | 8 |
  | Tables whose name starts with `stg_` | 0 |
  | Tables that are the 8 ERD tables | 8 |
  | Rows: `metro_area` 24; `segment` 2; `industry` 3; `venue` 965; `genre` 41; `metro_demographic` 24; `metro_industry` 72; `event` 10,895 | all match |
  | Foreign-key columns; columns in the database | 7; 36 |
  | Global `local_infile` | 0 (off) |

- **Fix / decision:** none needed. The database now has exactly the 8
  permanent tables of the approved ERD.

### 2026-11-27: Step 9, data dictionary extraction and verification (Nathan; verified by Claude)

- **Script:** `scripts/extract_data_dictionary.py` (reads
  `information_schema`; changes nothing).
- **Action:** Nathan ran the extractor after the staging tables were dropped,
  so only the 8 permanent tables are listed. It wrote
  `docs/data_dictionary_reference_generated.md` (generated 2026-11-27 21:09,
  with the query used). Every description is "to be written".
- **Command:**

  ```bash
  python3 scripts/extract_data_dictionary.py --database ticket_market_analytics --output docs/data_dictionary_reference_generated.md
  ```

- **Verification** (by Claude, comparing the generated file column by column
  with the approved column specification in Decisions 2, 3 and 4 of
  `docs/project_decisions.md`): **every column matches.**

  | Item | Expected | Found |
  |---|---|---|
  | Tables | 8 | 8 |
  | Columns | 36 | 36 |
  | Primary-key columns | 9 (7 single-column keys and the 2-column key of `metro_industry`) | 9 |
  | Foreign-key columns | 7 | 7 |
  | Columns that allow NULL | 12 | 12 |
  | Columns with collation `utf8mb4_bin` | 7 | 7 |
  | Type, NULL rule, key and foreign-key target of each column | as in Decision 3 | no differences |

  The generated file contains no staging table, password or personal path.
- **Note on the plan:** Decision 5 listed the data dictionary extract among
  the final checks before the staging tables were dropped. The structure was
  checked before the drop by Step 7 (group A, from `information_schema`), and
  the extract itself was made and compared after the drop, as Step 9.
- **Not yet done:** the column descriptions (CLAUDE.md: descriptions are
  written or confirmed by Nathan or Nick; until then they stay "to be
  written").
- **Fix / decision:** none needed.

### 2026-11-28: Step 0, setup check and `working_dedup_v5` checksums (Nick)

- **Machine:** Nick's Mac (arm64), **MySQL 8.0.46** (`mysql  Ver 8.0.46 for macos15 on arm64 (MySQL Community Server - GPL)`); Nathan built with MySQL 9.5.0. MySQL user `root`.
- **Source files:** `../processed copy/working_dedup_v5/` (Nick's copy; only read).
- **Commands** (from the repository root):

  ```bash
  mysql --version
  mysql -u root -p -e "SHOW DATABASES LIKE 'ticket_market_analytics';"
  REPO="$(pwd)"
  cd "../processed copy"
  shasum -a 256 -c "$REPO/sql/v5_checksums.sha256"
  cd "$REPO"
  ```

- **Result** (output pasted by Nick):
  - `SHOW DATABASES LIKE 'ticket_market_analytics'`: no rows printed (the database does not exist yet), as expected.
  - Checksums, all six `OK`:

    ```
    working_dedup_v5/market_labels.csv: OK
    working_dedup_v5/working_acs1_2025_metros.csv: OK
    working_dedup_v5/working_cbp2023_metros.csv: OK
    working_dedup_v5/working_events.csv: OK
    working_dedup_v5/working_excluded_events.csv: OK
    working_dedup_v5/working_venues.csv: OK
    ```

  Nick's six files are byte-identical to the files Nathan built from.
- **Errors:** `ERROR 1045 (28000): Access denied for user 'root'@'localhost' (using password: YES)` on some attempts of the `SHOW DATABASES` command: the MySQL password was mistyped. Retyping it worked (no output, as expected). Not a database or data issue.
- **Outcome:** PASS.

### 2026-11-28: Step 1, create the database (Nick)

- **Source files:** none.
- **Script:** `sql/01_create_database.sql` (unchanged), MySQL 8.0.46, user `root`, from the repository root.
- **Command:**

  ```bash
  mysql -u root -p --table < sql/01_create_database.sql
  ```

- **Result** (output pasted by Nick):

  ```
  +-------------------------+---------------+--------------------+
  | database_name           | character_set | collation          |
  +-------------------------+---------------+--------------------+
  | ticket_market_analytics | utf8mb4       | utf8mb4_0900_ai_ci |
  +-------------------------+---------------+--------------------+
  ```

  The two checks expected to return no rows printed nothing. No error.
- **Outcome:** PASS; identical to Nathan's Step 1 result.

### 2026-11-28: Step 2, create the 8 tables (Nick)

- **Source files:** none.
- **Script:** `sql/02_create_tables.sql` (unchanged), MySQL 8.0.46, user `root`, from the repository root.
- **Command:**

  ```bash
  mysql -u root -p --table < sql/02_create_tables.sql
  ```

- **Result** (output pasted by Nick; all five checks match the expected values and Nathan's result):

  | Check | Expected | Nick's result |
  |---|---|---|
  | A: tables and columns | 8 and 36 | 8 and 36 |
  | B: foreign keys with matching collation | 7 of 7 | 7 of 7 `match` (`utf8mb4_bin` for `event.genre_id`, `event.venue_id`, `genre.segment_id`; `utf8mb4_0900_ai_ci` for the four `metro_area_geoid` / `naics_code` keys) |
  | C: `utf8mb4_bin` columns | 7 | 7: `event.event_id` varchar(25), `event.genre_id` char(11), `event.venue_id` varchar(15), `genre.genre_id` char(11), `genre.segment_id` char(18), `segment.segment_id` char(18), `venue.venue_id` varchar(15) |
  | D: nullable columns | 12 | 12: `event` event_url, local_time, subgenre, ticketing_platform; `metro_industry` establishments, employees; `venue` venue_address, venue_city, venue_state, venue_postal_code, venue_latitude decimal(18,15), venue_longitude decimal(18,15) |
  | E: keys on `metro_area` | `PRIMARY` + 2 unique | `PRIMARY`, `uq_metro_area_census_metro_name`, `uq_metro_area_market_label`, all `NON_UNIQUE` = 0 |

- **Errors:** none.
- **Outcome:** PASS. No version difference: the column types print the same on 8.0.46 (`int` without a display width, as on 9.5).

### 2026-11-28: Step 3, create the staging tables (Nick)

- **Source files:** none.
- **Script:** `sql/03_create_staging_tables.sql` (unchanged), MySQL 8.0.46, user `root`, from the repository root.
- **Command:**

  ```bash
  mysql -u root -p --table < sql/03_create_staging_tables.sql
  ```

- **Result** (output pasted by Nick):

  ```
  +------------------+---------------+
  | staging_table    | columns_found |
  +------------------+---------------+
  | stg_acs          |             3 |
  | stg_cbp          |             5 |
  | stg_event        |            13 |
  | stg_market_label |             3 |
  | stg_venue        |             9 |
  +------------------+---------------+
  +------------+-------------+--------------+----------------+
  | TABLE_NAME | COLUMN_NAME | COLUMN_TYPE  | COLLATION_NAME |
  +------------+-------------+--------------+----------------+
  | stg_event  | event_id    | varchar(100) | utf8mb4_bin    |
  | stg_event  | genre_id    | varchar(100) | utf8mb4_bin    |
  | stg_event  | segment_id  | varchar(100) | utf8mb4_bin    |
  | stg_event  | venue_id    | varchar(100) | utf8mb4_bin    |
  | stg_venue  | venue_id    | varchar(100) | utf8mb4_bin    |
  +------------+-------------+--------------+----------------+
  ```

  Check C (keys or constraints on staging tables) printed nothing, as expected. Check D: `tables_expected_13` = 13; `stg_event`, `stg_venue`, `stg_market_label`, `stg_acs` and `stg_cbp` rows all 0.
- **Errors:** none.
- **Outcome:** PASS; matches the expected values in Nathan's Step 3 entry (Nathan's own output was reported, not pasted).

### 2026-11-28: Step 4, load the CSVs into the staging tables (Nick)

- **Source files:** in `../processed copy/working_dedup_v5/`: `working_events.csv`, `working_venues.csv`, `market_labels.csv`, `working_acs1_2025_metros.csv`, `working_cbp2023_metros.csv` (only read; checksums verified in Step 0). `working_excluded_events.csv` is not loaded.
- **Scripts:** `sql/04a_enable_local_infile.sql`, `sql/04b_load_staging.sql`, `sql/04c_disable_local_infile.sql` (unchanged), MySQL 8.0.46, user `root`.
- **Commands:**

  ```bash
  # 4a, from the repository root
  mysql -u root -p --table < sql/04a_enable_local_infile.sql

  # 4b, from the folder that contains working_dedup_v5
  cd "../processed copy"
  mysql -u root -p --local-infile=1 --default-character-set=utf8mb4 --table < "$REPO/sql/04b_load_staging.sql"
  cd "$REPO"

  # 4c, from the repository root
  mysql -u root -p --table < sql/04c_disable_local_infile.sql
  ```

- **Result** (output pasted by Nick for 4b and 4c):
  - **4a:** output not pasted. 4c's `local_infile_before_expected_1` = 1 and the successful `LOAD DATA LOCAL` in 4b show that 4a switched `local_infile` on.
  - **4b warnings:** `@@session.warning_count` = 0 after each of the 5 loads.
  - **4b check A (rows):** `stg_event` 10895, `stg_venue` 965, `stg_market_label` 24, `stg_acs` 24, `stg_cbp` 72.
  - **4b check B (distinct IDs, case-sensitive):** event IDs 10895, event venue IDs 965, genre IDs 41, segment IDs 2; `stg_venue` venue IDs 965.
  - **4b check C (event names):** 62 with double quotes, 558 with commas, 268 with non-ASCII characters, 68 with pipes, longest 347 characters.
  - **4b check D (samples):**

    ```
    | 1118v0PYZFFVv2 | Summer Breeeze: an Afternoon of Yacht Rock   | 2026-12-06 | 12:00:00 | Rock   | KovZpZAdEltA |
    | 1118vPoYoUebvC | Lady Radiator, Helen 55, Upon Your Dead Body | 2026-12-03 | 19:00:00 | Rock   | KovZpZAdEl6A |
    | 11GZvP19aOk4vC | World Team Tennis                            | 2026-12-02 | 19:00:00 | Tennis | KovZ917AtP3  |
    | 12420 | Austin-Round Rock-San Marcos, TX Metro Area  | Austin    |
    | 14460 | Boston-Cambridge-Newton, MA-NH Metro Area    | Boston    |
    | 16740 | Charlotte-Concord-Gastonia, NC-SC Metro Area | Charlotte |
    ```

  - **4c:** `local_infile_before_expected_1` = 1, `local_infile_now_expected_0` = 0: local loading is off again.
- **Errors:** none.
- **Outcome:** PASS; every value equals the expected values in the handoff and Nathan's Step 4 entry (Nathan's own output was reported, not pasted).

### 2026-11-28: Step 5, validate the staging data (Nick)

- **Source files:** none read; the script only reads the staging tables loaded in Step 4.
- **Script:** `sql/05_validate_staging.sql` (unchanged, 57 read-only checks), MySQL 8.0.46, user `root`, from the repository root.
- **Command:**

  ```bash
  mysql -u root -p --table < sql/05_validate_staging.sql
  ```

- **Result** (full output pasted by Nick): **all 57 checks PASS; row 999 `FAILED CHECKS (must be 0) | 0 | 0 | PASS`.** In every row the actual value equals the expected value, and every value equals Nathan's Step 5 result:

  | Checks | Nick's actual values |
  |---|---|
  | 1 to 5, row counts | 10895; 965; 24; 24; 72 |
  | 6 to 12, dependencies and distinct values | 0; 0; 0; 2 segment IDs; 41 genre IDs (case-sensitive); 3 NAICS codes; 4 status values |
  | 13 to 19, key uniqueness | 0 duplicates each |
  | 20 to 24, blanks in `NOT NULL` columns | 0 each |
  | 25 to 31, links | 0 each |
  | 32 to 36, edge whitespace | `venue_name` 12; `venue_address` 17; `venue_city` 2; `venue_postal_code` 3; 0 in columns not trimmed |
  | 37 to 42, blanks | `local_time` 245; `subgenre` 8693; `venue_address` 16; `establishments` 1; `employees` 1; 0 in the 7 other nullable columns |
  | 43 to 48, ACS and CBP numbers | 24 and 24 whole numbers written as `.0`; 0 above the `INT` limit; 71 and 71 non-blank CBP counts; 0 non-digit |
  | 49 to 57, formats and lengths | 0 each |

- **Errors:** none.
- **Version note:** the regular-expression checks (whitespace, dates, times, ZIP codes, coordinates) gave the same counts on MySQL 8.0.46 as on 9.5.0.
- **Outcome:** PASS. The data may be transferred (Step 6).

### 2026-11-28: Step 6, populate the final tables (Nick)

- **Source files:** none read; the script copies from the validated staging tables.
- **Script:** `sql/06_populate_tables.sql` (unchanged; the corrected version with `local_time` loaded via `CASE`), MySQL 8.0.46, user `root`, from the repository root.
- **Command:**

  ```bash
  mysql -u root -p --table < sql/06_populate_tables.sql
  ```

- **Result** (full output pasted by Nick): no error; `@@session.warning_count` = 0 after each of the 8 inserts; row counts:

  ```
  +-------------------+----------+--------+--------+
  | table_name        | expected | actual | result |
  +-------------------+----------+--------+--------+
  | metro_area        |       24 |     24 | PASS   |
  | segment           |        2 |      2 | PASS   |
  | industry          |        3 |      3 | PASS   |
  | venue             |      965 |    965 | PASS   |
  | genre             |       41 |     41 | PASS   |
  | metro_demographic |       24 |     24 | PASS   |
  | metro_industry    |       72 |     72 | PASS   |
  | event             |    10895 |  10895 | PASS   |
  +-------------------+----------+--------+--------+
  ```

- **Errors:** none.
- **Outcome:** PASS; identical to Nathan's Step 6 result. The staging tables are still in place until Step 7 passes.

### 2026-11-28: Step 7, final checks on the populated tables (Nick)

- **Source files:** none read; the script only reads the 8 final tables and the 5 staging tables.
- **Script:** `sql/07_final_checks.sql` (unchanged, 77 read-only checks), MySQL 8.0.46, user `root`, from the repository root.
- **Command:**

  ```bash
  mysql -u root -p --table < sql/07_final_checks.sql
  ```

- **Result** (full output pasted by Nick): **all 77 checks PASS; row 999 `FAILED CHECKS (must be 0) | 0 | 0 | PASS`.** Every actual value equals the expected value and Nathan's Step 7 result:

  | Checks | Nick's actual values |
  |---|---|
  | 1 to 7, structure | 13 tables; 36 columns; 7 FK columns, 0 with a different collation; 7 `utf8mb4_bin`; 12 nullable; 2 `UNIQUE` keys on `metro_area` |
  | 8 to 15, row counts | 24; 2; 3; 965; 41; 24; 72; 10895 |
  | 16 to 29, orphans and empty parents | 0 each |
  | 30 to 38, values against staging | 0 each, including check 38 (0 events whose `local_time` differs from the source text) |
  | 39 to 41, nothing lost by splitting | 0 each |
  | 42 to 50, NULLs and cleaning | NULL `local_time` 245; `subgenre` 8693; `venue_address` 16; `establishments` 1; `employees` 1; 0 in the 7 other nullable columns; 0 empty strings; 0 invented `00:00:00`; 0 venue text with edge whitespace |
  | 51 to 77, spot values | Austin population 2620945, income 102427; sums 120585924 and 2390556; Austin 7112 establishments 28, 711310 employees 660; El Paso 711320 NULL row 1; CBP sums 5671 and 158097; events New York 2319, Los Angeles 973, Las Vegas 930, El Paso 70; New York venues 117; Mezzrow (`rZ7HnEZ17OePV`) 253; Music 8689, Sports 2206; onsale 10291, cancelled 160; Rock 1676, Jazz 1387, Other 1123; dates 2026-11-12 to 2027-01-31; 7030 distinct event names; latitude sum 35867.716865, longitude sum -92871.581492 |

- **Errors:** none. Check 48's label prints correctly ("... not empty text").
- **Version note:** check 38 confirms that the `CASE` expression for `local_time` stores every non-blank time correctly on MySQL 8.0.46, as on 9.5.0.
- **Outcome:** PASS. The staging tables may be dropped (Step 8).

### 2026-11-28: Step 8a, `working_dedup_v5` checksums re-verified before dropping the staging tables (Nick)

- **Source files:** `../processed copy/working_dedup_v5/` (only read).
- **Command** (same as Step 0):

  ```bash
  cd "../processed copy"
  shasum -a 256 -c "$REPO/sql/v5_checksums.sha256"
  cd "$REPO"
  ```

- **Result** (output pasted by Nick): six lines, all `OK` (`market_labels.csv`, `working_acs1_2025_metros.csv`, `working_cbp2023_metros.csv`, `working_events.csv`, `working_excluded_events.csv`, `working_venues.csv`). The files were not changed by Steps 4 to 7.
- **Outcome:** PASS.

### 2026-11-28: Step 8b, drop the staging tables (Nick)

- **Source files:** none.
- **Script:** `sql/08_drop_staging_tables.sql` (unchanged), MySQL 8.0.46, user `root`, from the repository root.
- **Command:**

  ```bash
  mysql -u root -p --table < sql/08_drop_staging_tables.sql
  ```

- **Result** (full output pasted by Nick):
  - Tables before: 13 (`event`, `genre`, `industry`, `metro_area`, `metro_demographic`, `metro_industry`, `segment`, `stg_acs`, `stg_cbp`, `stg_event`, `stg_market_label`, `stg_venue`, `venue`).
  - Tables after: 8 (`event`, `genre`, `industry`, `metro_area`, `metro_demographic`, `metro_industry`, `segment`, `venue`).
  - **All 14 checks PASS; row 999 `FAILED CHECKS (must be 0) | 0 | 0 | PASS`:** 8 tables; 0 `stg_` tables; 8 ERD tables; rows `metro_area` 24, `segment` 2, `industry` 3, `venue` 965, `genre` 41, `metro_demographic` 24, `metro_industry` 72, `event` 10895; 7 foreign-key columns; 36 columns; global `local_infile` 0.
- **Errors:** none.
- **Outcome:** PASS; matches the expected values in Nathan's Step 8b entry (Nathan's own output was reported, not pasted). Nick's database now has exactly the 8 ERD tables.

### 2026-11-28: Step 9, data dictionary extraction and comparison with Nathan's (Nick)

- **Source files:** none; reads `information_schema` for `ticket_market_analytics`.
- **Script:** `scripts/extract_data_dictionary.py` (unchanged), MySQL 8.0.46, user `root`, from the repository root. The extract was written outside the repository so Nathan's committed file was not overwritten.
- **Commands:**

  ```bash
  python3 scripts/extract_data_dictionary.py --database ticket_market_analytics --user root --output /tmp/dictionary_nick.md
  diff <(grep -v '^Generated ' docs/data_dictionary_reference_generated.md) <(grep -v '^Generated ' /tmp/dictionary_nick.md) && echo "no differences"
  ```

- **Result** (output pasted by Nick): `Wrote /tmp/dictionary_nick.md`, then `no differences`. Apart from the `Generated ...` timestamp line, Nick's extract is identical to `docs/data_dictionary_reference_generated.md`: same tables, columns, types, collations, NULL rules and keys.
- **Errors:** none.
- **Outcome:** PASS.

### 2026-11-28: Reproduction summary (Nick)

- Nick reproduced the whole build (Steps 0 to 9) on his own Mac with **MySQL 8.0.46**, using the committed scripts in `sql/` and `scripts/` without any change, from his own copy of the six `working_dedup_v5` files (byte-identical to Nathan's by checksum, before and after the load).
- Every step passed on the first run: 0 load and insert warnings; 57 of 57 staging checks, 77 of 77 final checks and 14 of 14 cleanup checks PASS; the generated data dictionary is identical to Nathan's.
- **No version differences** were found between MySQL 8.0.46 (Nick) and 9.5.0 (Nathan). In particular, final check 38 (stored `local_time` against the source text) and check 49 (no invented `00:00:00`) were 0 on 8.0.46.
- The only errors were mistyped passwords (`ERROR 1045`) in Step 0.
- `local_infile` is off on Nick's server (Step 4c and Step 8b check 14).
