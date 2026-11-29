# Data dictionary worksheet: `ticket_market_analytics`

Facts and descriptions for the data dictionary; descriptions written or confirmed by Nick and Nathan.
Descriptions are filled in as Nick and Nathan confirm them. Prepared 2026-11-28.

**Where each fact comes from:**
- type, NULL allowed and key role: `docs/data_dictionary_reference_generated.md` (generated from the live database);
- source column and load rule: `sql/06_populate_tables.sql` (the Decision 6 cleaning rules in `docs/project_decisions.md`);
- row counts, NULL counts, distinct counts, lengths and examples: Nick's local database (MySQL 8.0.46, built 2026-11-28 and verified identical to Nathan's), read with a read-only `SELECT` query on 2026-11-28.

**Notes on the facts:**
- Distinct counts compare values exactly (letter case and accents count).
- Examples are 3 different non-NULL values, picked by a fixed pseudo-random order, not the most common ones.
- ID columns show only their format, not values.
- The four Ticketmaster ID columns use the case-sensitive collation `utf8mb4_bin`: some IDs differ from another only in letter case (Decision 2 in `docs/project_decisions.md`).

## `metro_area`

- Rows: **24**
- Source file: `working_dedup_v5/market_labels.csv` (copied one row per CSV row)
- Table description: One row for each of the 24 U.S. metropolitan areas analyzed in the project.

### `metro_area.metro_area_geoid`

- MySQL type: `char(5)`
- NULL allowed: no
- Key role: PK
- Source: `market_labels.csv`, column `metro_area_geoid`; load rule: copied as is
- Distinct values: 24
- Format: 5 characters, digits only
- Description (Nick/Nathan): Primary key; the Census Bureau's 5-digit code identifying the metro area (e.g., 12420 for Austin).

### `metro_area.census_metro_name`

- MySQL type: `varchar(80)`
- NULL allowed: no
- Key role: UNIQUE (uq_metro_area_census_metro_name)
- Source: `market_labels.csv`, column `census_metro_name`; load rule: copied as is
- Distinct values: 24
- Length as text: 22 to 57 characters
- Examples: `San Francisco-Oakland-Fremont, CA Metro Area`; `Indianapolis-Carmel-Greenwood, IN Metro Area`; `Boston-Cambridge-Newton, MA-NH Metro Area`
- Description (Nick/Nathan): The official Census name of the metro area (e.g., "Boston-Cambridge-Newton, MA-NH Metro Area"); unique for each metro.

### `metro_area.market_label`

- MySQL type: `varchar(30)`
- NULL allowed: no
- Key role: UNIQUE (uq_metro_area_market_label)
- Source: `market_labels.csv`, column `market_label`; load rule: copied as is
- Distinct values: 24
- Length as text: 6 to 21 characters
- Examples: `Oklahoma City`; `Chicago`; `Seattle`
- Description (Nick/Nathan): The team's short display name for the metro (e.g., "Chicago"); unique for each metro, making it a candidate key.

## `segment`

- Rows: **2**
- Source file: `working_dedup_v5/working_events.csv` (distinct (segment_id, segment) pairs)
- Table description: Ticketmaster's top-level event classification; after cleaning, the data contains 2 segments, Music and Sports.

### `segment.segment_id`

- MySQL type: `char(18)` (collation utf8mb4_bin)
- NULL allowed: no
- Key role: PK
- Source: `working_events.csv`, column `segment_id`; load rule: distinct values
- Distinct values: 2
- Format: 18 characters, letters and digits only (case-sensitive)
- Description (Nick/Nathan): Primary key; Ticketmaster's 18-character segment identifier (case-sensitive).

### `segment.segment`

- MySQL type: `varchar(20)`
- NULL allowed: no
- Key role: none
- Source: `working_events.csv`, column `segment`; load rule: distinct values
- Distinct values: 2
- Length as text: 5 to 6 characters
- Examples: `Music`; `Sports`
- Description (Nick/Nathan): The segment name: Music or Sports.

## `industry`

- Rows: **3**
- Source file: `working_dedup_v5/working_cbp2023_metros.csv` (distinct (naics_code, naics_label) pairs)
- Table description: One row for each of the 3 entertainment-related industry categories (NAICS codes) selected from the 2023 Census County Business Patterns.

### `industry.naics_code`

- MySQL type: `varchar(6)`
- NULL allowed: no
- Key role: PK
- Source: `working_cbp2023_metros.csv`, column `naics_code`; load rule: distinct values
- Distinct values: 3
- Length as text: 4 to 6 characters
- Examples: `7112`; `711320`; `711310`
- Description (Nick/Nathan): Primary key; the NAICS industry code (7112, 711310, or 711320).

### `industry.naics_label`

- MySQL type: `varchar(100)`
- NULL allowed: no
- Key role: none
- Source: `working_cbp2023_metros.csv`, column `naics_label`; load rule: distinct values
- Distinct values: 3
- Length as text: 16 to 75 characters
- Examples: `Promoters of performing arts, sports, and similar events without facilities`; `Promoters of performing arts, sports, and similar events with facilities`; `Spectator sports`
- Description (Nick/Nathan): The Census name for the industry code (e.g., "Spectator sports").

## `venue`

- Rows: **965**
- Source file: `working_dedup_v5/working_venues.csv` (copied one row per CSV row)
- Table description: One row for each Ticketmaster venue that hosts at least one event in the 24 metro areas; venue IDs are source-system records, not necessarily distinct physical buildings.

### `venue.venue_id`

- MySQL type: `varchar(15)` (collation utf8mb4_bin)
- NULL allowed: no
- Key role: PK
- Source: `working_venues.csv`, column `venue_id`; load rule: copied as is
- Distinct values: 965
- Format: 10 to 13 characters; 927 letters and digits only, 38 also contain `-` or `_` (case-sensitive)
- Description (Nick/Nathan): Primary key; Ticketmaster's venue identifier (case-sensitive).

### `venue.metro_area_geoid`

- MySQL type: `char(5)`
- NULL allowed: no
- Key role: FK → metro_area.metro_area_geoid
- Source: `working_venues.csv`, column `metro_area_geoid`; load rule: copied as is
- Distinct values: 24
- Format: 5 characters, digits only
- Description (Nick/Nathan): Foreign key to METRO_AREA; the metro area the venue is located in.

### `venue.venue_name`

- MySQL type: `varchar(80)`
- NULL allowed: no
- Key role: none
- Source: `working_venues.csv`, column `venue_name`; load rule: whitespace at both ends removed
- Distinct values: 903
- Length as text: 4 to 64 characters
- Examples: `Bowery Ballroom`; `Country Music Hall of Fame and Museum`; `Gentile Arena`
- Description (Nick/Nathan): The venue's name as listed on Ticketmaster (e.g., "Bowery Ballroom"); not unique, since different venue IDs can share a name.

### `venue.venue_address`

- MySQL type: `varchar(60)`
- NULL allowed: yes
- Key role: none
- Source: `working_venues.csv`, column `venue_address`; load rule: whitespace at both ends removed; blank → NULL
- NULLs: 16 of 965
- Distinct values: 883
- Length as text: 4 to 41 characters
- Examples: `1 Civic Center Plaza`; `3rd & B St.`; `203 W. Adams St.`
- Description (Nick/Nathan): Street address of the venue; NULL for 16 venues with no address listed.

### `venue.venue_city`

- MySQL type: `varchar(40)`
- NULL allowed: yes
- Key role: none
- Source: `working_venues.csv`, column `venue_city`; load rule: whitespace at both ends removed; blank → NULL
- NULLs: 0 of 965
- Distinct values: 164
- Length as text: 4 to 17 characters
- Examples: `Long Beach`; `Tacoma`; `Oklahoma City`
- Description (Nick/Nathan): City of the venue as listed by Ticketmaster; trailing spaces were removed during loading.

### `venue.venue_state`

- MySQL type: `char(2)`
- NULL allowed: yes
- Key role: none
- Source: `working_venues.csv`, column `venue_state`; load rule: blank → NULL
- NULLs: 0 of 965
- Distinct values: 20
- Length as text: 2 characters
- Examples: `MA`; `TN`; `IL`
- Description (Nick/Nathan): Two-letter state abbreviation of the venue (e.g., "MA").

### `venue.venue_postal_code`

- MySQL type: `char(5)`
- NULL allowed: yes
- Key role: none
- Source: `working_venues.csv`, column `venue_postal_code`; load rule: whitespace at both ends removed; blank → NULL
- NULLs: 0 of 965
- Distinct values: 447
- Length as text: 5 characters
- Examples: `46203`; `10001`; `80209`
- Description (Nick/Nathan): Five-digit ZIP code of the venue, stored as text to keep leading zeros.

### `venue.venue_latitude`

- MySQL type: `decimal(18,15)`
- NULL allowed: yes
- Key role: none
- Source: `working_venues.csv`, column `venue_latitude`; load rule: blank → NULL; cast to DECIMAL(18,15)
- NULLs: 0 of 965
- Distinct values: 808
- Length as text: 18 characters
- Examples: `36.161101000000000`; `33.420300000000000`; `41.888115370000000`
- Description (Nick/Nathan): Latitude of the venue from Ticketmaster; some venues share identical coordinates, so values may be approximate.

### `venue.venue_longitude`

- MySQL type: `decimal(18,15)`
- NULL allowed: yes
- Key role: none
- Source: `working_venues.csv`, column `venue_longitude`; load rule: blank → NULL; cast to DECIMAL(18,15)
- NULLs: 0 of 965
- Distinct values: 806
- Length as text: 19 to 20 characters
- Examples: `-112.076837000000000`; `-71.295700000000000`; `-87.657972120000000`
- Description (Nick/Nathan): Longitude of the venue from Ticketmaster; some venues share identical coordinates, so values may be approximate.

## `genre`

- Rows: **41**
- Source file: `working_dedup_v5/working_events.csv` (distinct (genre_id, segment_id, genre) rows)
- Table description: One row for each of the 41 Ticketmaster genres in the data, each belonging to exactly one segment (22 Music, 19 Sports).

### `genre.genre_id`

- MySQL type: `char(11)` (collation utf8mb4_bin)
- NULL allowed: no
- Key role: PK
- Source: `working_events.csv`, column `genre_id`; load rule: distinct values
- Distinct values: 41
- Format: 11 characters, letters and digits only (case-sensitive)
- Description (Nick/Nathan): Primary key; Ticketmaster's 11-character genre identifier (case-sensitive).

### `genre.segment_id`

- MySQL type: `char(18)` (collation utf8mb4_bin)
- NULL allowed: no
- Key role: FK → segment.segment_id
- Source: `working_events.csv`, column `segment_id`; load rule: distinct values
- Distinct values: 2
- Format: 18 characters, letters and digits only (case-sensitive)
- Description (Nick/Nathan): Foreign key to SEGMENT; the segment the genre belongs to.

### `genre.genre`

- MySQL type: `varchar(30)`
- NULL allowed: no
- Key role: none
- Source: `working_events.csv`, column `genre`; load rule: distinct values
- Distinct values: 41
- Length as text: 3 to 18 characters
- Examples: `Metal`; `Golf`; `Gymnastics`
- Description (Nick/Nathan): The genre name (e.g., "Metal," "Golf").

## `metro_demographic`

- Rows: **24**
- Source file: `working_dedup_v5/working_acs1_2025_metros.csv` (copied one row per CSV row)
- Table description: One row of 2025 American Community Survey (ACS) 1-year population and income estimates for each metro area.

### `metro_demographic.metro_area_geoid`

- MySQL type: `char(5)`
- NULL allowed: no
- Key role: PK; FK → metro_area.metro_area_geoid
- Source: `working_acs1_2025_metros.csv`, column `metro_area_geoid`; load rule: copied as is
- Distinct values: 24
- Format: 5 characters, digits only
- Description (Nick/Nathan): Primary key and foreign key to METRO_AREA; each metro has exactly one demographic record.

### `metro_demographic.population`

- MySQL type: `int`
- NULL allowed: no
- Key role: none
- Source: `working_acs1_2025_metros.csv`, column `population`; load rule: written as e.g. `2620945.0` in the CSV; checked to be whole numbers, then cast to an integer
- Distinct values: 24
- Length as text: 6 to 8 characters
- Examples: `2242028`; `1785500`; `3092665`
- Description (Nick/Nathan): Estimated total population of the metro area, from the 2025 ACS 1-year estimates.

### `metro_demographic.median_household_income`

- MySQL type: `int`
- NULL allowed: no
- Key role: none
- Source: `working_acs1_2025_metros.csv`, column `median_household_income`; load rule: written as e.g. `102427.0` in the CSV; checked to be whole numbers, then cast to an integer
- Distinct values: 24
- Length as text: 5 to 6 characters
- Examples: `102139`; `118759`; `166364`
- Description (Nick/Nathan): Estimated median household income of the metro area in dollars, from the 2025 ACS 1-year estimates.

## `metro_industry`

- Rows: **72**
- Source file: `working_dedup_v5/working_cbp2023_metros.csv` (copied one row per CSV row)
- Table description: Bridge table between METRO_AREA and INDUSTRY, with one row of 2023 County Business Patterns (CBP) counts for each metro and industry (24 metros × 3 industries = 72 rows).

### `metro_industry.metro_area_geoid`

- MySQL type: `char(5)`
- NULL allowed: no
- Key role: PK (part 1 of 2); FK → metro_area.metro_area_geoid
- Source: `working_cbp2023_metros.csv`, column `metro_area_geoid`; load rule: copied as is
- Distinct values: 24
- Format: 5 characters, digits only
- Description (Nick/Nathan): Part of the composite primary key; foreign key to METRO_AREA.

### `metro_industry.naics_code`

- MySQL type: `varchar(6)`
- NULL allowed: no
- Key role: PK (part 2 of 2); FK → industry.naics_code
- Source: `working_cbp2023_metros.csv`, column `naics_code`; load rule: copied as is
- Distinct values: 3
- Length as text: 4 to 6 characters
- Examples: `7112`; `711320`; `711310`
- Description (Nick/Nathan): Part of the composite primary key; foreign key to INDUSTRY.

### `metro_industry.establishments`

- MySQL type: `int`
- NULL allowed: yes
- Key role: none
- Source: `working_cbp2023_metros.csv`, column `establishments`; load rule: blank → NULL
- NULLs: 1 of 72
- Distinct values: 60
- Length as text: 1 to 3 characters
- Examples: `62`; `81`; `89`
- Description (Nick/Nathan): Number of business establishments (physical locations) in the metro for that industry, from 2023 CBP; NULL for El Paso, NAICS 711320, because the Census suppressed the value (fewer than 3 establishments, so the true count is between 0 and 2).

### `metro_industry.employees`

- MySQL type: `int`
- NULL allowed: yes
- Key role: none
- Source: `working_cbp2023_metros.csv`, column `employees`; load rule: blank → NULL
- NULLs: 1 of 72
- Distinct values: 70
- Length as text: 2 to 5 characters
- Examples: `665`; `682`; `1985`
- Description (Nick/Nathan): Number of paid employees in the metro for that industry during the pay period including March 12, from 2023 CBP; NULL for El Paso, NAICS 711320, for the same suppression reason.

## `event`

- Rows: **10,895**
- Source file: `working_dedup_v5/working_events.csv` (copied one row per CSV row). The CSV's segment_id, segment and genre columns are not stored in `event`; they fill `segment` and `genre`.
- Table description: One row for each cleaned Ticketmaster event listing scheduled from November 12, 2026 to January 31, 2027 in the 24 metro areas, after removing duplicates, ticket tiers, passes, non-events, and events missing a genre.

### `event.event_id`

- MySQL type: `varchar(25)` (collation utf8mb4_bin)
- NULL allowed: no
- Key role: PK
- Source: `working_events.csv`, column `event_id`; load rule: copied as is
- Distinct values: 10,895
- Format: 13 to 21 characters; 6,185 letters and digits only, 4,710 also contain `-` or `_` (case-sensitive)
- Description (Nick/Nathan): Primary key; Ticketmaster's event identifier (case-sensitive).

### `event.venue_id`

- MySQL type: `varchar(15)` (collation utf8mb4_bin)
- NULL allowed: no
- Key role: FK → venue.venue_id
- Source: `working_events.csv`, column `venue_id`; load rule: copied as is
- Distinct values: 965
- Format: 10 to 13 characters; 10,696 letters and digits only, 199 also contain `-` or `_` (case-sensitive)
- Description (Nick/Nathan): Foreign key to VENUE; the venue hosting the event.

### `event.genre_id`

- MySQL type: `char(11)` (collation utf8mb4_bin)
- NULL allowed: no
- Key role: FK → genre.genre_id
- Source: `working_events.csv`, column `genre_id`; load rule: copied as is
- Distinct values: 41
- Format: 11 characters, letters and digits only (case-sensitive)
- Description (Nick/Nathan): Foreign key to GENRE; the event's genre, which also determines its segment.

### `event.event_name`

- MySQL type: `varchar(400)`
- NULL allowed: no
- Key role: none
- Source: `working_events.csv`, column `event_name`; load rule: copied as is
- Distinct values: 7,030
- Length as text: 1 to 347 characters
- Examples: `All Elite Wrestling presents FULL GEAR`; `The War  And Treaty`; `Charlotte Hornets vs. Orlando Magic`
- Description (Nick/Nathan): The event's title as listed on Ticketmaster; not unique, since recurring shows repeat titles.

### `event.event_url`

- MySQL type: `varchar(255)`
- NULL allowed: yes
- Key role: none
- Source: `working_events.csv`, column `event_url`; load rule: blank → NULL
- NULLs: 0 of 10,895
- Distinct values: 10,869
- Length as text: 28 to 224 characters
- Examples: `https://www.ticketmaster.com/event/Z7r9jZ1A7PI8x`; `https://www.ticketmaster.com/oso-oso-los-angeles-california-11-15-2026/event/0900650BB3E89978`; `https://www.ticketmaster.com/san-antonio-spurs-vs-indiana-pacers-san-antonio-texas-01-06-2027/event/3A006507BB63D052`
- Description (Nick/Nathan): Link to the event's ticket listing; not unique, since 4 URLs are shared by 30 recurring-show listings.

### `event.status`

- MySQL type: `varchar(12)`
- NULL allowed: no
- Key role: none
- Source: `working_events.csv`, column `status`; load rule: copied as is
- Distinct values: 4
- Length as text: 6 to 11 characters
- Examples: `onsale`; `rescheduled`; `offsale`
- Description (Nick/Nathan): Ticketmaster's status for the listing: onsale, offsale, cancelled, or rescheduled.

### `event.local_date`

- MySQL type: `date`
- NULL allowed: no
- Key role: none
- Source: `working_events.csv`, column `local_date`; load rule: YYYY-MM-DD text stored as DATE
- Distinct values: 81
- Length as text: 10 characters
- Examples: `2026-12-10`; `2026-12-14`; `2027-01-03`
- Description (Nick/Nathan): Date of the event in the venue's local time.

### `event.local_time`

- MySQL type: `time`
- NULL allowed: yes
- Key role: none
- Source: `working_events.csv`, column `local_time`; load rule: blank → NULL, otherwise cast to TIME (`CASE` expression)
- NULLs: 245 of 10,895
- Distinct values: 74
- Length as text: 8 characters
- Examples: `22:01:00`; `19:05:00`; `11:00:00`
- Description (Nick/Nathan): Start time of the event in the venue's local time; NULL for 245 events with no listed start time.

### `event.subgenre`

- MySQL type: `varchar(30)`
- NULL allowed: yes
- Key role: none
- Source: `working_events.csv`, column `subgenre`; load rule: blank → NULL
- NULLs: 8,693 of 10,895
- Distinct values: 28
- Length as text: 3 to 18 characters
- Examples: `Bullriding`; `Gymnastics`; `Mixed Martial Arts`
- Description (Nick/Nathan): Ticketmaster's subgenre, recorded only for Sports events (e.g., "Mixed Martial Arts"); NULL for all Music events and 4 Sports events.

### `event.ticketing_platform`

- MySQL type: `varchar(40)`
- NULL allowed: yes
- Key role: none
- Source: `working_events.csv`, column `ticketing_platform`; load rule: blank → NULL
- NULLs: 0 of 10,895
- Distinct values: 24
- Length as text: 7 to 29 characters
- Examples: `tix.blumenthalarts.org`; `turntableindy.com`; `link.dice.fm`
- Description (Nick/Nathan): Website domain of the event's ticket link in event_url, without "www." (e.g., ticketmaster.com, ticketweb.com).
