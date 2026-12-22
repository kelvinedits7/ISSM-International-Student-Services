# 04 Physical Design: International Student Services Management System (ISSM)

**Project stage:** 4 of 6 (Physical Design)
**Status:** Approved physical-design baseline (Revision 8 update). Revision 7 was approved on 2026-12-03. Revision 8 records the implemented database, actual test-data volumes, validation evidence and remaining performance/security limitations. The approved logical model and physical structures remain unchanged.
**Source of truth:**
- `docs/01_requirement_analysis.md` (Revision 2, approved)
- `docs/02_conceptual_design.md` (Revision 3, approved)
- `docs/03_logical_design(4).md` (Revision 4, **approved**; OI-1 to OI-9 applied)

**Target:** MySQL 8.0 or later, InnoDB, utf8mb4 (NFR-C1, NFR-C2).
**Date:** 2026-12-03

**Change history**

| Revision | Date | Change |
|---|---|---|
| 1 | 2026-12-03 | Initial physical design draft. |
| 2 | 2026-12-03 | Global lock order, accommodation locking (P17), error catalogue, operational workflow, test additions. |
| 3 | 2026-12-03 | All 19 Section 13 decisions recorded as resolved. Physical ERD extended to R01 to R38. Conditional E22 and T-52 removed. Named-lock and SIGNAL references corrected. Test table and traceability references fixed. |
| 4 | 2026-12-03 | Clarified P04 duplicate-key race handling; serialized P03/P10 staff deactivation and assignment; added active-category locking to P11/P12; defined P17 capacity checks for NULL checkout dates; aligned admin grants and added targeted tests T-73 to T-76. |
| 5 | 2026-12-03 | Reconciled Stage 3 approval record; removed BR-16 from slot creation; serialized medical booking term lookup with P19; added NFR-R4 delete-protection triggers; corrected restore-test coverage. |
| 6 | 2026-12-03 | Recorded project-owner approval of BR-14b as an additional security rule; made active-actor validation mandatory for all staff-initiated write procedures; specified actor-row locking, E01 handling and unconditional security tests. |
| 7 | 2026-12-03 | Recorded project-owner approval of the complete Stage 4 Physical Design for implementation. |
| 8 | 2026-12-13 | Reconciled the physical-design document with the implemented MySQL database; replaced planned large-scale generator volumes with actual test volumes; updated benchmark and completion notes without changing the approved schema design. |

---

## 0. Scope of this draft

This draft specifies the physical design. It does **not** contain implementation SQL, DDL, or executable procedure bodies. Implementation SQL and DDL may now be written against this approved specification. Procedure logic remains expressed as ordered steps, and test cases as scenarios with expected results.

The approved logical design is not changed. All 16 tables, 38 relationships (R01 to R38), 47 foreign-key constraints, the composite keys, and the approved decisions (CD-01 to CD-08, OI-1 to OI-9, E-1 to E-4) are carried forward as written in Stage 3.

**Decisions** in Section 13 are resolved and recorded as approved. Any change to them requires a new revision.

---

## 1. Conventions

- **Logical to physical type mapping** is in Section 2.
- **Error reporting.** Custom errors use SQLSTATE `45000` with a message beginning `ISSM-Exx:`. The catalogue is in Section 5.4. Constraint violations that cannot have custom messages (CHECK, FK) are pre-checked in the procedure so that NFR-U2 is met.
- **Actor identity.** Every write procedure derives the acting staff member from the connecting MySQL account (Section 9.2). It does not accept the actor as a parameter.
- **Lock order.** Every procedure acquires locks in this single global order. The lock sequence of each procedure is listed in Section 5.5.
  0. Named lock `GET_LOCK` (`issm.term_maintenance`) before any row lock: P19 always acquires it; P12 acquires it only for a medical booking after a preliminary read identifies a medical category. This serialises term maintenance with BR-07 medical-booking checks.
  1. `STUDENT` (when the operation is student-specific).
  2. `STAFF` rows for the acting staff member and any target staff member, acquired in ascending `staff_id` order. The acting staff row is held `FOR SHARE` for the transaction; a target row being changed is held `FOR UPDATE`. If actor and target are the same row, acquire it once `FOR UPDATE`.
  3. `SERVICE_CATEGORY` (shared lock when read for validation).
  4. `SERVICE_REQUEST`.

  Every staff-initiated write procedure P02–P19 must hold the acting staff row lock until commit or rollback. This prevents deactivation from racing with an operation and makes the approved BR-14b active-actor rule enforceable. P01 is the sole bootstrap exception because no staff actor exists yet. Read-only report procedures P20–P23 do not write business data and are governed by role grants.
  5. `APPOINTMENT_SLOT` or `ACCOMMODATION_UNIT` (never both in one procedure).
  6. Dependent rows: `APPOINTMENT_BOOKING`, `ACCOMMODATION_ASSIGNMENT`, `PERMIT_RECORD`, `INSURANCE_POLICY`, `REQUEST_STATUS_HISTORY`, `STUDY_STATUS_HISTORY`, `REQUEST_CHECKLIST_ITEM`.
  A procedure must never request a lock that is earlier in this order after taking a later one. Consistent ordering prevents deadlocks between procedures.
- **Dates.** Overlap tests treat both start and end dates as inclusive. Two periods overlap if `new_start <= existing_end` AND `new_end >= existing_start`. Adjacent periods (one ends on the day before the next starts) do not overlap. This definition is approved (Section 13, item 12).

---

## 2. Data types and column specifications

### 2.1 Logical to MySQL type mapping

| Logical type | MySQL type | Notes |
|---|---|---|
| identifier (surrogate PK and FK) | `INT UNSIGNED` | Auto-increment for PKs. About 4.29 billion values, comfortably sufficient for the implemented project dataset and providing room for future growth. |
| short text | `VARCHAR(n)` | Lengths below. utf8mb4 needs up to 4 bytes per character. |
| long text | `TEXT` | Used for `note`, `description`, `details`, `reason`. |
| date | `DATE` | |
| time | `TIME` | |
| datetime | `DATETIME` (seconds precision) | System-time columns default to `CURRENT_TIMESTAMP`. |
| boolean | `BOOLEAN` (`TINYINT(1)`) | `TRUE` and `FALSE` are stored as 1 and 0. |
| integer | `INT UNSIGNED` | Counts (capacity, bed_count). Zero is rejected by the CHECKs in Section 4. |

### 2.2 Character set and storage

- Database and all tables: `utf8mb4`, collation `utf8mb4_0900_ai_ci` (MySQL 8.0 default). Case-insensitive collation is approved for all text keys, including passport and reference numbers (Section 13, item 11). Identifier implications are in Section 2.5.
- Engine: `InnoDB` for every table (NFR-C1). Transactions and row locks depend on it.

### 2.3 Column specifications

Key: **PK** primary key, **UK** unique key, **FK** foreign key, **AI** auto-increment, **NN** NOT NULL, **[OPT]** optional scope. The CHECK column lists the CHECK constraints from Section 4. Accountability columns (`created_by_staff_id`, `last_updated_by_staff_id`) follow the rule in Section 2.4 and are not repeated.

**STAFF**

| Column | MySQL type | Null | Default | Keys / CHECK | Source |
|---|---|---|---|---|---|
| staff_id | INT UNSIGNED AI | NN | | PK | D-01 |
| staff_no | VARCHAR(20) | NN | | UK | FR-32 |
| full_name | VARCHAR(100) | NN | | | FR-32 |
| role | VARCHAR(20) | NN | | CHECK in (admin, officer, coordinator, analyst) | D-05, FR-32 |
| department | VARCHAR(100) | NN | | | FR-32 |
| is_active | BOOLEAN | NN | TRUE | | FR-32, BR-14 |
| created_by_staff_id | INT UNSIGNED | NULL (bootstrap only) | | FK self (F32) | OI-3 |
| last_updated_by_staff_id | INT UNSIGNED | NULL (bootstrap only) | | FK self (F32) | OI-3 |

**STUDENT**

| Column | MySQL type | Null | Default | Keys / CHECK | Source |
|---|---|---|---|---|---|
| student_id | INT UNSIGNED AI | NN | | PK | D-01 |
| student_no | VARCHAR(20) | NN | | UK | FR-02, BR-01 |
| full_name | VARCHAR(100) | NN | | | FR-01 (UTF-8) |
| date_of_birth | DATE | NN | | | FR-01 |
| nationality | VARCHAR(60) | NN | | UK with passport_no | FR-01, BR-02 |
| gender | VARCHAR(20) | NULL | | | FR-01, OI-7 |
| passport_no | VARCHAR(30) | NN | | UK with nationality | FR-01, BR-02, FR-04 |
| email | VARCHAR(254) | NULL | | | FR-01 |
| phone | VARCHAR(30) | NULL | | | FR-01 |
| programme | VARCHAR(120) | NULL | | | FR-02 |
| faculty | VARCHAR(120) | NULL | | | FR-02 |
| study_level | VARCHAR(30) | NULL | | | FR-02 |
| enrolment_date | DATE | NULL | | | FR-02 |
| expected_end_date | DATE | NULL | | | FR-02 |
| study_status | VARCHAR(20) | NN | 'Active' | CHECK in (Active, On leave, Graduated, Withdrawn) | FR-06, D-10 |
| is_active | BOOLEAN | NN | TRUE | | FR-05, NFR-R4 |

**SERVICE_CATEGORY**

| Column | MySQL type | Null | Default | Keys / CHECK | Source |
|---|---|---|---|---|---|
| category_id | INT UNSIGNED AI | NN | | PK | D-01 |
| code | VARCHAR(20) | NN | | UK | FR-07 |
| name | VARCHAR(100) | NN | | | FR-07 |
| description | TEXT | NULL | | | FR-07 |
| is_appointment_type | BOOLEAN | NN | FALSE | | R04, CR-03 |
| is_medical | BOOLEAN | NN | FALSE | | BR-07, OI-9 |
| is_active | BOOLEAN | NN | TRUE | | FR-07, BR-15 |

**SERVICE_REQUEST**

| Column | MySQL type | Null | Default | Keys / CHECK | Source |
|---|---|---|---|---|---|
| request_id | INT UNSIGNED AI | NN | | PK; AK (request_id, student_id) for F15; AK (request_id, category_id) for F11 | D-01, CR-01, CR-03 |
| reference_no | VARCHAR(30) | NN | | UK | FR-20 |
| student_id | INT UNSIGNED | NN | | FK F03 | R01, BR-03 |
| category_id | INT UNSIGNED | NN | | FK F04 | R02, BR-03 |
| assigned_staff_id | INT UNSIGNED | NULL | | FK F05 | R19, FR-13 |
| requested_date | DATE | NN | | | FR-08 |
| deadline_date | DATE | NULL | | | FR-20 |
| status | VARCHAR(20) | NN | 'Submitted' | CHECK in (Submitted, In Progress, Completed, Cancelled, Rejected); CHECK (status = 'Completed' OR completed_at IS NULL) | FR-09, E-2 |
| note | TEXT | NULL | | | FR-08 |
| created_at | DATETIME | NN | CURRENT_TIMESTAMP | | FR-08 |
| completed_at | DATETIME | NULL | | see status CHECK | FR-09, E-2 |

**APPOINTMENT_SLOT**

| Column | MySQL type | Null | Default | Keys / CHECK | Source |
|---|---|---|---|---|---|
| slot_id | INT UNSIGNED AI | NN | | PK; AK (slot_id, category_id) for F12 | D-01, CR-03 |
| category_id | INT UNSIGNED | NN | | FK F07 | R04, CR-03 |
| slot_date | DATE | NN | | | FR-15, TR-02 |
| start_time | TIME | NN | | | FR-15 |
| end_time | TIME | NN | | CHECK (end_time > start_time) | FR-15, NFR-R5 |
| clinic_name | VARCHAR(120) | NN | | | FR-15, A-02 |
| capacity | INT UNSIGNED | NN | | CHECK (capacity >= 1) | FR-15, BR-06 |

**APPOINTMENT_BOOKING**

| Column | MySQL type | Null | Default | Keys / CHECK | Source |
|---|---|---|---|---|---|
| booking_id | INT UNSIGNED AI | NN | | PK | D-01 |
| request_id | INT UNSIGNED | NN | | FK F09; composite FK F11 with category_id | R05, CD-01, CR-03 |
| slot_id | INT UNSIGNED | NN | | FK F10; composite FK F12 with category_id | R06 |
| category_id | INT UNSIGNED | NN | | Part of F11 and F12 (OI-1, E-4) | CR-03, OI-1 |
| status | VARCHAR(20) | NN | 'Active' | CHECK in (Active, Cancelled); CHECK (status = 'Cancelled' OR cancelled_at IS NULL) | FR-17, FR-18, E-2 |
| booked_at | DATETIME | NN | CURRENT_TIMESTAMP | | FR-16, BR-16 |
| cancelled_at | DATETIME | NULL | | see status CHECK | FR-18, E-2 |
| cancel_reason | VARCHAR(255) | NULL | | | FR-18 |
| outcome | VARCHAR(30) | NULL | | CHECK in (Attended, No-show, Result received) or NULL [S] | FR-19 |
| outcome_date | DATE | NULL | | [S] | FR-19 |

**PERMIT_RECORD**

| Column | MySQL type | Null | Default | Keys / CHECK | Source |
|---|---|---|---|---|---|
| permit_id | INT UNSIGNED AI | NN | | PK | D-01 |
| student_id | INT UNSIGNED | NN | | FK F14 | R07 |
| request_id | INT UNSIGNED | NULL | | Composite FK F15 with student_id (MATCH SIMPLE) | R08, CR-01 |
| permit_type | VARCHAR(60) | NN | | | FR-22, FR-24 |
| reference_no | VARCHAR(30) | NULL | | | FR-22, OI-7 |
| issue_date | DATE | NN | | | FR-22, BR-13 |
| expiry_date | DATE | NN | | CHECK (expiry_date > issue_date) | FR-22, BR-13 |

**INSURANCE_POLICY**

| Column | MySQL type | Null | Default | Keys / CHECK | Source |
|---|---|---|---|---|---|
| policy_id | INT UNSIGNED AI | NN | | PK | D-01 |
| student_id | INT UNSIGNED | NN | | FK F17 | R09 |
| insurer_name | VARCHAR(120) | NN | | | FR-25 |
| policy_no | VARCHAR(40) | NN | | | FR-25 |
| coverage_start | DATE | NN | | | FR-25, BR-09 |
| coverage_end | DATE | NN | | CHECK (coverage_end > coverage_start) | FR-25, BR-09 |

**ACCOMMODATION_UNIT**

| Column | MySQL type | Null | Default | Keys / CHECK | Source |
|---|---|---|---|---|---|
| unit_id | INT UNSIGNED AI | NN | | PK | D-01 |
| building | VARCHAR(60) | NN | | UK with room_no | FR-28 |
| room_no | VARCHAR(20) | NN | | UK with building | FR-28 |
| bed_count | INT UNSIGNED | NN | | CHECK (bed_count >= 1) | FR-28, BR-12 |
| unit_type | VARCHAR(40) | NN | | | FR-28 |

**ACCOMMODATION_ASSIGNMENT**

| Column | MySQL type | Null | Default | Keys / CHECK | Source |
|---|---|---|---|---|---|
| assignment_id | INT UNSIGNED AI | NN | | PK | D-01 |
| student_id | INT UNSIGNED | NN | | FK F20 | R10 |
| unit_id | INT UNSIGNED | NN | | FK F21 | R11 |
| check_in_date | DATE | NN | | | FR-29 |
| check_out_date | DATE | NULL | | CHECK (check_out_date IS NULL OR check_out_date > check_in_date) | FR-29, BR-11 |

**AUDIT_LOG** (append-only)

| Column | MySQL type | Null | Default | Keys / CHECK | Source |
|---|---|---|---|---|---|
| audit_id | INT UNSIGNED AI | NN | | PK | D-04 |
| actor_staff_id | INT UNSIGNED | NN | | FK F23 | R38, FR-35 |
| action | VARCHAR(40) | NN | | | FR-35 |
| entity_name | VARCHAR(64) | NN | | No FK (E-1) | FR-35 |
| entity_id | INT UNSIGNED | NN | | No FK (E-1) | FR-35 |
| occurred_at | DATETIME | NN | CURRENT_TIMESTAMP | | FR-33, FR-35 |
| details | TEXT | NULL | | | FR-35 |

**REQUEST_STATUS_HISTORY** (append-only)

| Column | MySQL type | Null | Default | Keys / CHECK | Source |
|---|---|---|---|---|---|
| history_id | INT UNSIGNED AI | NN | | PK | D-01 |
| request_id | INT UNSIGNED | NN | | FK F24 | R03 |
| changed_by_staff_id | INT UNSIGNED | NN | | FK F25 | R36, D-14 |
| old_status | VARCHAR(20) | NULL | | CHECK in (status list) or NULL | FR-10 |
| new_status | VARCHAR(20) | NN | | CHECK in (status list) | FR-10 |
| changed_at | DATETIME | NN | CURRENT_TIMESTAMP | | FR-10 |
| reason | TEXT | NULL | | | FR-10 |

**TERM**

| Column | MySQL type | Null | Default | Keys / CHECK | Source |
|---|---|---|---|---|---|
| term_id | INT UNSIGNED AI | NN | | PK | D-06 |
| name | VARCHAR(60) | NN | | UK | A-04 |
| start_date | DATE | NN | | CHECK (start_date <= end_date) | A-04, TR-01 |
| end_date | DATE | NN | | | A-04, TR-01 |

**STUDY_STATUS_HISTORY [OPT]**

| Column | MySQL type | Null | Default | Keys / CHECK | Source |
|---|---|---|---|---|---|
| history_id | INT UNSIGNED AI | NN | | PK | D-10 |
| student_id | INT UNSIGNED | NN | | FK F26 | R13 |
| changed_by_staff_id | INT UNSIGNED | NN | | FK F27 | R37, D-14 |
| old_status | VARCHAR(20) | NULL | | CHECK in (study status list) or NULL | FR-06 |
| new_status | VARCHAR(20) | NN | | CHECK in (study status list) | FR-06 |
| changed_at | DATETIME | NN | CURRENT_TIMESTAMP | | FR-06 |
| reason | TEXT | NULL | | | FR-06 |

**REQUIRED_ITEM [OPT]**

| Column | MySQL type | Null | Default | Keys / CHECK | Source |
|---|---|---|---|---|---|
| item_id | INT UNSIGNED AI | NN | | PK; UK (category_id, item_name) | D-01, FR-12 |
| category_id | INT UNSIGNED | NN | | FK F28 | R14 |
| item_name | VARCHAR(120) | NN | | UK with category_id | FR-12 |
| is_active | BOOLEAN | NN | TRUE | | FR-12 |

**REQUEST_CHECKLIST_ITEM [OPT]**

| Column | MySQL type | Null | Default | Keys / CHECK | Source |
|---|---|---|---|---|---|
| request_id | INT UNSIGNED | NN | | PK part; FK F29 (ON DELETE CASCADE, Section 6) | R15 |
| item_id | INT UNSIGNED | NN | | PK part; FK F30 | R16 |
| is_received | BOOLEAN | NN | FALSE | | FR-12 |
| received_date | DATE | NULL | | | FR-12 |

### 2.4 Accountability columns (13 tables)

Applies to: SERVICE_REQUEST, APPOINTMENT_SLOT, APPOINTMENT_BOOKING, PERMIT_RECORD, INSURANCE_POLICY, ACCOMMODATION_UNIT, ACCOMMODATION_ASSIGNMENT, SERVICE_CATEGORY, STUDENT (CD-06), TERM (OI-2), STAFF (OI-3), REQUIRED_ITEM and REQUEST_CHECKLIST_ITEM (OI-4).

- Both columns are `INT UNSIGNED`, `NN`, and FK to `STAFF.staff_id`, with the exception below.
- **STAFF exception (OI-3):** both columns are NULL only for the bootstrap administrator row. Every later staff row must have a non-NULL creator. See Section 5.1.
- **Immutability:** `created_by_staff_id` never changes after insert. Enforced by trigger (Section 7.2).
- **History tables** (REQUEST_STATUS_HISTORY, STUDY_STATUS_HISTORY, AUDIT_LOG) have an actor column only (D-14), with no last-editor column.

### 2.5 Case-insensitive identifier implications (Section 13, item 11)

- Under `utf8mb4_0900_ai_ci`, UNIQUE keys on text columns treat values that differ only by case as duplicates. Affected keys: `STUDENT.passport_no` (with nationality), `STUDENT.student_no`, `STAFF.staff_no`, `SERVICE_CATEGORY.code`, `SERVICE_REQUEST.reference_no`, `TERM.name`, and `REQUIRED_ITEM.item_name` (with category_id).
- Passport numbers `AB123456` and `ab123456` are therefore duplicates for FR-04 and BR-02.
- The account mapping (Section 9.2.1) compares `staff_no` case-insensitively. `issm_s0042` and `issm_S0042` would map to the same STAFF row. The installer must reject a new `staff_no` that matches an existing one case-insensitively.
- Values are stored as entered. Only comparisons are case-insensitive.

---

## 3. Keys, foreign keys and unique constraints

### 3.1 Primary and unique keys

Taken from Section 6.1 of the logical design. The physical design adds no keys beyond those listed there, with one addition: the composite UK (slot_id, category_id) and UK (request_id, category_id) and (request_id, student_id) are created as the targets of the composite foreign keys.

Unique keys in MySQL: `STAFF.staff_no`, `STUDENT.student_no`, `STUDENT(passport_no, nationality)`, `SERVICE_CATEGORY.code`, `SERVICE_REQUEST.reference_no`, `SERVICE_REQUEST(request_id, student_id)`, `SERVICE_REQUEST(request_id, category_id)`, `APPOINTMENT_SLOT(slot_id, category_id)`, `ACCOMMODATION_UNIT(building, room_no)`, `TERM.name`, `REQUIRED_ITEM(category_id, item_name)`.

### 3.2 Foreign-key constraints (47)

All 34 mapping entries (F01 to F34) from Section 6.2 of the logical design are implemented as listed. Count: 13 entries × 2 + 18 entries × 1 + 3 composite entries = **47 constraints**.

| Rule | Value |
|---|---|
| ON DELETE | As in Section 6.2 of the logical design. All RESTRICT except F29 (CASCADE, see Section 6). |
| ON UPDATE | RESTRICT for all constraints. For F11 and F12, see Section 3.3. |
| Nullable FKs | F05 (R19), F15 (R08), F32 (bootstrap only). F15 is skipped under MATCH SIMPLE when `request_id` is NULL. |

### 3.3 ON UPDATE RESTRICT for F11 and F12 (CR-03)

**F11** is the composite FK `APPOINTMENT_BOOKING(request_id, category_id)` → `SERVICE_REQUEST(request_id, category_id)`.
**F12** is the composite FK `APPOINTMENT_BOOKING(slot_id, category_id)` → `APPOINTMENT_SLOT(slot_id, category_id)`.

Both are set to **ON UPDATE RESTRICT**, as approved.

**How this preserves CR-03.** CR-03 requires that a booking's slot category equals its request's category. Each booking stores its own copy of `category_id` (OI-1), and F11 and F12 tie that copy to both parents.

- If someone tries to change `SERVICE_REQUEST.category_id` for a request that has an active or cancelled booking, the parent tuple `(request_id, category_id)` no longer exists. The child tuple in F11 would have no match. RESTRICT refuses the update, so the request keeps its category and the booking copy stays correct.
- The same happens if someone tries to change `APPOINTMENT_SLOT.category_id` for a slot with bookings. F12 refuses it.
- Without RESTRICT, a category change would leave bookings pointing to a category that no longer matches their request or slot. This is the stale-copy risk named in Section 7.5 of the logical design.

The composite key definitions are unchanged (Section 3.1). Only the update rule is set.

**Scope of the restriction.** Changing a request's category is refused while any booking exists for that request. A request with no bookings may change category. No procedure in this design changes request categories, so the restriction is a backstop. If a category-change feature is added later, it needs its own approval.

### 3.4 Composite FK for CR-01 (F15)

`PERMIT_RECORD(request_id, student_id)` → `SERVICE_REQUEST(request_id, student_id)`. Nullable `request_id` means the check is skipped when no request is linked (R08). ON UPDATE RESTRICT and ON DELETE RESTRICT.

---

## 4. CHECK constraints

MySQL 8.0 enforces CHECK constraints. The list below uses the approved rules. Where a rule needs the current date or another table, a procedure does the check instead (Section 5).

| # | Table | CHECK | Source |
|---|---|---|---|
| C-01 | STAFF.role | IN (admin, officer, coordinator, analyst) | D-05 |
| C-02 | STUDENT.study_status | IN (Active, On leave, Graduated, Withdrawn) | FR-06 |
| C-03 | SERVICE_REQUEST.status | IN (Submitted, In Progress, Completed, Cancelled, Rejected) | FR-09 |
| C-04 | SERVICE_REQUEST | status = 'Completed' OR completed_at IS NULL | E-2 |
| C-05 | APPOINTMENT_SLOT | end_time > start_time | NFR-R5 |
| C-06 | APPOINTMENT_SLOT.capacity | >= 1 (approved, Section 13, item 14) | BR-06 |
| C-07 | APPOINTMENT_BOOKING.status | IN (Active, Cancelled) | FR-17, FR-18 |
| C-08 | APPOINTMENT_BOOKING | status = 'Cancelled' OR cancelled_at IS NULL | E-2 |
| C-09 | APPOINTMENT_BOOKING.outcome | IN (Attended, No-show, Result received) OR NULL | FR-19 [S] |
| C-10 | PERMIT_RECORD | expiry_date > issue_date | BR-13 |
| C-11 | INSURANCE_POLICY | coverage_end > coverage_start | BR-09 |
| C-12 | ACCOMMODATION_UNIT.bed_count | >= 1 (approved, Section 13, item 14) | BR-12 |
| C-13 | ACCOMMODATION_ASSIGNMENT | check_out_date IS NULL OR check_out_date > check_in_date | BR-11 |
| C-14 | TERM | start_date <= end_date | TR-01 |
| C-15 | REQUEST_STATUS_HISTORY.old_status, new_status | IN (status list) (old_status may be NULL) | FR-10 |
| C-16 | STUDY_STATUS_HISTORY.old_status, new_status | IN (study status list) (old_status may be NULL) | FR-06 |
| C-17 | STUDENT | No CHECK for passport or nationality beyond UK | BR-02 |

**Not CHECK constraints (enforced by procedure, Section 5):** BR-04 transitions, BR-06, BR-07, BR-08, BR-10, BR-12, BR-14, BR-16, CR-01 (also FK), CR-03 type check, CR-04, FR-24, TR-01 overlap, TR-02, OI-3 bootstrap rule. BR-14b is an approved additional security rule (Section 15). CHECK cannot compare rows or use `CURRENT_DATE`.

**Known limitation:** the CHECK violation message is MySQL's default. Procedures pre-check each CHECK rule and raise a custom message, so the default message is only a backstop.

---

## 5. Stored procedures

### 5.1 Procedure catalogue

All staff-initiated write procedures P02–P19 use these common steps:

1. Resolve the acting staff member from the connecting MySQL account (Section 9.2); reject an account that does not map to exactly one STAFF row.
2. Start the transaction and acquire any earlier locks required by the global order in Section 1.
3. Lock the acting STAFF row `FOR SHARE`, verify `is_active = TRUE`, and hold the lock through commit or rollback. If the row is missing or inactive, raise E01. This is the approved additional security rule BR-14b.
4. Check that the actor's `role` is permitted for this procedure (defence in depth, Section 9.3).
5. Acquire remaining locks and perform checks and writes.
6. Write one AUDIT_LOG row for the action (FR-35, Section 5.3 of the logical design).
7. Commit. Any error rolls back and is re-raised.

P01 is explicitly exempt because it creates the first administrator before any STAFF actor exists. P20–P23 are read-only report procedures and do not perform business writes; their access is controlled by role grants.

| ID | Procedure | Role(s) | Logic summary | Rules |
|---|---|---|---|---|
| P01 | sp_bootstrap_admin | Installer only (owner account, no role grant) | Runs only if `STAFF` has zero rows. Installer-only bootstrap exception to BR-14b because no actor exists. Inserts the administrator with `created_by_staff_id` and `last_updated_by_staff_id` NULL. Writes no AUDIT_LOG row (no actor exists). | OI-3, E02 |
| P02 | sp_create_staff | admin | Validates active admin actor under BR-14b. Refuses if the staff table is empty (must use P01). Inserts with both accountability columns = actor. | OI-3, FR-32, FR-33, E03 |
| P03 | sp_update_staff | admin | Validates and locks the active admin actor under BR-14b; locks actor and target STAFF rows in ascending `staff_id` order (target `FOR UPDATE`) before changing role or `is_active`; sets `last_updated_by_staff_id` to actor. Deactivation updates STAFF and the installer locks the matching MySQL account (Section 9.5 C). | FR-32, BR-14 |
| P04 | sp_register_student | officer, admin | Pre-checks `(passport_no, nationality)`, then attempts the INSERT under the UNIQUE constraint. Handles duplicate-key error 1062 by rechecking that pair: if it now exists, raises E04; otherwise re-raises the original duplicate-key error (for example, duplicate `student_no`). Inserts with status 'Active'. | FR-01 to FR-04, BR-02, E04 |
| P05 | sp_update_student | officer, admin | Updates details. If study_status changes, writes one STUDY_STATUS_HISTORY row in the same transaction. | FR-05, FR-06 [OPT], NFR-R3, E19 |
| P06 | sp_create_category | admin | Inserts category with actor as creator and last editor. | FR-07 |
| P07 | sp_set_category_active | admin | Sets `is_active`. There is no delete procedure. Deletes are blocked by RESTRICT FKs. | BR-15, E05 |
| P08 | sp_open_request | officer | Locks STUDENT, then checks category is active (E05). Refuses if `requested_date` is before today (BR-16, A-07). Inserts request as 'Submitted' with `reference_no` supplied by the officer. Inserts the first REQUEST_STATUS_HISTORY row (old_status NULL) in the same transaction. | BR-03, BR-05, BR-16, OI-6, FR-08, FR-10, E05, E09 |
| P09 | sp_change_request_status | officer, admin | Locks the request. Checks the requested transition against the approved BR-04 table (Section 13, item 2). If the new status is 'Completed', checks required checklist items [OPT] (E07). Sets `completed_at` when the new status is 'Completed'. Writes one history row. Both changes are one transaction. | BR-04, BR-05, BR-08 [OPT], NFR-R3, E06, E07 |
| P10 | sp_assign_request | officer, coordinator | Validates and locks the active acting staff row under BR-14b; locks actor and target STAFF rows in ascending `staff_id` order, verifies the target `is_active = TRUE` (E08), then locks the SERVICE_REQUEST row and sets `assigned_staff_id`. P03 uses the same target STAFF-row lock when deactivating, preventing an assignment/deactivation race. | FR-13, BR-14, R19, E08 |
| P11 | sp_create_slot | coordinator, admin | Locks SERVICE_CATEGORY `FOR SHARE`; refuses if the category is inactive (E05) or is not an appointment type (E12). It does not apply BR-16 because creating a slot is not creating a booking or request. Inserts slot. | FR-15, BR-15, CR-03 type check, E05, E12 |
| P12 | sp_book_appointment | officer | Transactional booking. Locks SERVICE_CATEGORY `FOR SHARE` and rejects inactive categories (E05), then follows the lock and validation sequence in Section 5.2. | CR-02, CR-03, BR-06, BR-07, BR-15, BR-16, OI-1, FR-16, E05, E09 to E13 |
| P13 | sp_cancel_booking | officer, coordinator | Locks the booking. Refuses if not 'Active' (E18). Sets status 'Cancelled', `cancelled_at` = now, `cancel_reason` required. The slot's active count drops, releasing capacity (FR-18). Writes AUDIT_LOG. Coordinators may cancel but may not confirm (Section 13, item 7). | FR-18, UC-05, E18 |
| P14 | sp_record_outcome | officer | Sets outcome and outcome_date on an 'Active' booking. | FR-19 [S] |
| P15 | sp_record_permit | officer | Locks STUDENT. If `request_id` is given, checks the request belongs to the student (E21). Checks no overlapping permit of the same type exists for the student (E15), using inclusive overlap (Section 1). Inserts. | FR-22, FR-24, CR-01, BR-13, E15, E21, E25 |
| P16 | sp_record_insurance | officer | Locks STUDENT. Refuses if the period overlaps an existing policy for the student (E14), using inclusive overlap. Inserts. | FR-25, FR-26, BR-09, BR-10, E14, E25 |
| P17 | sp_assign_accommodation | officer | Locks STUDENT, then ACCOMMODATION_UNIT (Section 5.7). Checks capacity at each interval-change date, including open-ended assignments where `check_out_date` is NULL; raises E17 with the first conflicting date. Inserts. | FR-29, FR-30, BR-11, BR-12, UC-09, E17, E25 |
| P18 | sp_check_out | officer | Locks STUDENT, then ACCOMMODATION_UNIT, then the assignment row; sets `check_out_date` on an open assignment (refuses if already set) and validates `check_out_date > check_in_date`. | FR-29, BR-11, E25 |
| P19 | sp_create_term | admin | Acquires named lock `issm.term_maintenance` (Section 5.6). Refuses if the new range overlaps an existing term (E16). Inserts. | TR-01, E16, E23, E24 |
| P20 | rpt_students_without_insurance(p_date) | analyst, admin | Report 4 (Section 8). | UC-08 item 4 |
| P21 | rpt_permits_expiring(p_days) | analyst, officer, admin | Report 5. Default 60 days. | FR-23, UC-08 item 5 |
| P22 | rpt_accommodation_occupancy(p_date) | analyst, officer, admin | Report 6. Also FR-31 free beds. | FR-31, UC-08 item 6 |
| P23 | rpt_officer_workload(p_month) | analyst, admin | Report 7 (Section 8). | UC-08 item 7 |

**Role column.** The admin role may execute every operational procedure P02–P19 and report procedure P20–P23; P01 remains installer-only. Admin has SELECT on all base tables. All business-table writes still go through procedures; no ordinary role receives direct base-table DML. BR-14b applies to every staff-initiated write procedure P02–P19, regardless of role; P01 is the bootstrap exception because no actor exists, and P20–P23 are read-only. Other roles are limited to the procedures listed for them.

**Procedure access.** All P01 to P23 run with `SQL SECURITY DEFINER`, under the owner account `issm_owner`, which has restricted privileges (Section 9.5 D). Roles receive EXECUTE only, not table write privileges (Section 9).

### 5.1.1 P04 duplicate-key race handling

The `(passport_no, nationality)` UNIQUE key remains the final integrity guard. P04 performs an initial existence check for a clear fast-path E04 response, but does not rely on that check for concurrency. The INSERT is attempted inside the transaction. A local handler catches MySQL duplicate-key error 1062, rolls back the attempted insert, and rechecks `(passport_no, nationality)`: if the pair now exists, P04 raises E04; if it does not, P04 re-raises the original 1062 so a duplicate `student_no` or another unique-key conflict is not misreported as E04. The application must not convert every 1062 into E04.

### 5.2 Booking procedure (P12) for AC-04 and BR-06

This procedure is the main concurrency control. Steps, in order:

1. Resolve the actor from the connecting MySQL account. Perform a preliminary, non-locking read only to identify the student and whether the slot category is medical; do not rely on it for actor validation or final business checks.
2. If the preliminary category is medical, acquire `GET_LOCK('issm.term_maintenance', 10)` before any row lock. On timeout or NULL, raise E23.
3. Start the transaction.
4. Lock the STUDENT row (`FOR UPDATE`).
5. Lock the acting STAFF row (`FOR SHARE`), verify that it exists and `is_active = TRUE`, and hold the lock through commit or rollback; otherwise raise E01 under approved BR-14b.
6. Lock the SERVICE_CATEGORY row (`FOR SHARE`); reject `is_active = FALSE` with E05. A concurrent category deactivation must wait until this booking transaction completes.
7. Lock the SERVICE_REQUEST row (`FOR UPDATE`). Re-read `category_id`.
8. Lock the APPOINTMENT_SLOT row (`FOR UPDATE`). Read `category_id`, `slot_date`, and `capacity`.
9. Check `request.category_id = slot.category_id`. If not, E11. This is also enforced by F11 and F12 as a backstop.
10. Check the category has `is_appointment_type = TRUE` (E12).
11. Check `slot_date >= CURRENT_DATE` (E09, BR-16).
12. Count ACTIVE bookings for this slot. If count >= capacity, E10.
13. If the category has `is_medical = TRUE` (BR-07, OI-9):
    - Find the TERM whose range contains `slot_date` (TR-02). If none exists, BR-07 is not checked for this booking (CD-03).
    - If a term is found, count this student's other ACTIVE medical bookings whose slot date falls in that term. If count > 0, E13.
14. Insert the booking with status 'Active', creator and last editor = actor.
15. Write one AUDIT_LOG row.
16. Commit. If the medical named lock was acquired, release it immediately after commit.

**Error handling.** P12 declares an EXIT handler that rolls back, releases `issm.term_maintenance` if this session acquired it, and re-raises. The acting STAFF row lock is released by commit or rollback. The named lock is released on both success and every error path. A deadlock (MySQL error 1213) or lock wait timeout (1205) is not retried inside the procedure. The caller retries the whole call. The concurrency test harness performs this retry (Section 10.3).

**Why the slot lock is enough for BR-06.** Every booking insert locks the same slot row first, so counts and inserts for one slot run one at a time. The count taken under the lock is therefore exact.

**BR-07 and the student/term locks.** Locking the slot alone does not stop two bookings for the same student on different slots in the same term from both succeeding. The STUDENT row lock serialises those checks. The named lock shared with P19 prevents a term from being inserted or changed between P12's term lookup and its booking commit. P12 re-reads the category, slot date and term after acquiring the required locks. These locks serialize operations; they do not add business restrictions.

### 5.3 Reports and views

Section 8 lists which reports are views, procedures or direct queries.

### 5.4 Error catalogue (E01 to E25)

All custom errors use SQLSTATE `45000` and the exact message text below, prefixed `ISSM-Exx:` (NFR-U2). A message shown with `<...>` has a value inserted at run time. Each code is raised only by the procedure or trigger named, and each has the test shown.

| Code | SQLSTATE | Exact message text | Rule violated | Raised by | Test |
|---|---|---|---|---|---|
| E01 | 45000 | `ISSM-E01: Acting account is not an active staff member.` | Approved additional security rule BR-14b | Every staff-initiated write procedure P02–P19 (P01 bootstrap is exempt; P20–P23 are read-only) | T-25, T-79 |
| E02 | 45000 | `ISSM-E02: Bootstrap administrator already exists.` | OI-3 | P01 | T-42 |
| E03 | 45000 | `ISSM-E03: Staff table is empty; create the bootstrap administrator with P01.` | OI-3 | P02 | T-43 |
| E04 | 45000 | `ISSM-E04: A student with this passport number and nationality already exists.` | BR-02, FR-04 | P04 | T-02 |
| E05 | 45000 | `ISSM-E05: Service category is inactive.` | BR-15, FR-07 | P08, P11, P12 | T-61, T-73 |
| E06 | 45000 | `ISSM-E06: Status transition is not allowed.` | BR-04 | P09 | T-06 |
| E07 | 45000 | `ISSM-E07: A required checklist item is not received; the request cannot be completed.` | BR-08 [OPT] | P09 | T-15 |
| E08 | 45000 | `ISSM-E08: The staff member to be assigned is inactive.` | BR-14 | P10 | T-24 |
| E09 | 45000 | `ISSM-E09: Date is in the past; backdating is not allowed.` | BR-16, A-07 | P08, P12 | T-27, T-28 |
| E10 | 45000 | `ISSM-E10: Slot capacity is full.` | BR-06 | P12 | T-09 |
| E11 | 45000 | `ISSM-E11: Request category does not match slot category.` | CR-03 | P12 | T-31 |
| E12 | 45000 | `ISSM-E12: Category is not an appointment type.` | CR-03, D-12 | P11, P12 | T-32 |
| E13 | 45000 | `ISSM-E13: Student already has an active medical booking in this term.` | BR-07 | P12 | T-11 |
| E14 | 45000 | `ISSM-E14: Insurance period overlaps an existing policy for this student.` | BR-10 | P16 | T-17 |
| E15 | 45000 | `ISSM-E15: Permit overlaps an existing permit of the same type for this student.` | FR-24 | P15 | T-40 |
| E16 | 45000 | `ISSM-E16: Term range overlaps an existing term.` | TR-01 | P19 | T-37 |
| E17 | 45000 | `ISSM-E17: No free beds in this unit on <first conflicting date>.` | BR-12 | P17 | T-21, T-53 |
| E18 | 45000 | `ISSM-E18: Booking is not active.` | FR-18 | P13, P14 | T-62 |
| E19 | 45000 | `ISSM-E19: Physical deletion of a protected record or modification of an append-only history row is not allowed.` | NFR-R4, D-14, FR-35 | Triggers 7.1 and 7.2 | T-46, T-50 |
| E20 | 45000 | `ISSM-E20: created_by_staff_id cannot be changed after insert.` | D-13, FR-33 | Trigger 7.2 | T-45 |
| E21 | 45000 | `ISSM-E21: Linked request belongs to a different student.` | CR-01 | P15 | T-29 |
| E22 | — | **Not used.** No student-level accommodation-overlap rule is approved (Section 13, item 18). No procedure raises this code. | None | None | None |
| E23 | 45000 | `ISSM-E23: Term maintenance lock not acquired; try again.` | Section 5.6 (serialisation of TR-01) | P19 | T-54 |
| E24 | 45000 | `ISSM-E24: Term start date must not be after its end date.` | TR-01, NFR-R5 | P19 | T-36 |
| E25 | 45000 | `ISSM-E25: Date order is invalid; the end must be after the start.` | BR-09, BR-11, BR-13, NFR-R5 | P11, P15, P16, P17, P18 | T-16, T-19, T-23 |

Errors that come from MySQL itself, not from ISSM, are listed separately: duplicate key (1062), foreign-key refusal (1451, 1452), privilege refusal (1142, 1044), deadlock (1213), and lock wait timeout (1205). The caller handles these (Section 5.2, Section 5.6).


### 5.5 Lock sequence per procedure

Each procedure takes its locks in the global order of Section 1. The "shared" marker means `FOR SHARE`.

| Procedure | Lock sequence | Notes |
|---|---|---|
| P03 sp_update_staff | STAFF actor and target rows in ascending `staff_id` order (actor `FOR SHARE`, target `FOR UPDATE`; one `FOR UPDATE` lock if same row) | Validates active actor under BR-14b and serialises deactivation with assignment |
| P08 sp_open_request | STUDENT → STAFF actor (`FOR SHARE`) → SERVICE_CATEGORY (shared) → insert SERVICE_REQUEST and history row | Request is new, so no lock is needed on it |
| P09 sp_change_request_status | STUDENT → STAFF actor (`FOR SHARE`) → SERVICE_REQUEST → insert REQUEST_STATUS_HISTORY | STUDENT is read first to respect the order |
| P10 sp_assign_request | STAFF actor and target rows in ascending `staff_id` order (actor `FOR SHARE`, target `FOR UPDATE`; one `FOR UPDATE` lock if same row) → SERVICE_REQUEST | Validates active actor and active assignee; P03 uses the same target-row lock |
| P11 sp_create_slot | STAFF actor (`FOR SHARE`) → SERVICE_CATEGORY (`FOR SHARE`) → insert APPOINTMENT_SLOT | Actor lock enforces BR-14b; category lock protects active/type checks |
| P12 sp_book_appointment | For medical bookings: GET_LOCK (`issm.term_maintenance`) → STUDENT → STAFF actor (`FOR SHARE`) → SERVICE_CATEGORY (shared) → SERVICE_REQUEST → APPOINTMENT_SLOT → insert APPOINTMENT_BOOKING. Non-medical bookings omit the named lock. | Section 5.2; BR-14b actor lock applies to both paths |
| P13 sp_cancel_booking | STAFF actor (`FOR SHARE`) → APPOINTMENT_SLOT → APPOINTMENT_BOOKING | Actor lock enforces BR-14b; slot lock before booking row, so cancellations and bookings serialise on the slot |
| P14 sp_record_outcome | STAFF actor (`FOR SHARE`) → APPOINTMENT_BOOKING | Actor lock enforces BR-14b before the booking update |
| P15 sp_record_permit | STUDENT → STAFF actor (`FOR SHARE`) → SERVICE_REQUEST (shared, if linked) → insert PERMIT_RECORD | |
| P16 sp_record_insurance | STUDENT → STAFF actor (`FOR SHARE`) → insert INSURANCE_POLICY | |
| P17 sp_assign_accommodation | STUDENT → STAFF actor (`FOR SHARE`) → ACCOMMODATION_UNIT → insert ACCOMMODATION_ASSIGNMENT | Section 5.7; capacity is checked at interval-change dates, including NULL end dates |
| P18 sp_check_out | STUDENT → STAFF actor (`FOR SHARE`) → ACCOMMODATION_UNIT → ACCOMMODATION_ASSIGNMENT | Same order as P17 |
| P19 sp_create_term | GET_LOCK (`issm.term_maintenance`, step 0) → STAFF actor (`FOR SHARE`) → insert TERM | Section 5.6; P12 medical bookings acquire the same lock before row locks |

Any new procedure must be added to this table before it is written, and must follow the same order. For every staff-initiated write procedure P02–P19, the acting STAFF row is included in the STAFF lock phase and held `FOR SHARE` through transaction completion; target STAFF rows are locked `FOR UPDATE`. Actor and target rows are acquired in ascending `staff_id` order. P01 is the bootstrap exception.

### 5.6 P19 term creation: named lock

**Why a named lock.** A new term range cannot be protected by `SELECT ... FOR UPDATE`. The same named lock is also acquired by P12 for medical bookings, so a term cannot be inserted concurrently between the BR-07 term lookup and booking commit. There is no existing row to lock, and locking a gap is not reliable across MySQL configurations. Two concurrent inserts could therefore both pass the overlap check (TR-01). A session-level named lock serialises all term creation.

**Steps.**
1. Validate inputs. If `start_date > end_date`, raise E24 before any lock is taken.
2. Call `GET_LOCK('issm.term_maintenance', 10)`. The name and 10-second timeout are approved (Section 13, item 19).
   - Returns 1: lock acquired. Continue.
   - Returns 0: timeout. Raise E23. Nothing has been written.
   - Returns NULL: error. Raise E23 with the reason in the message.
3. Start the transaction. Check for any TERM whose range overlaps the new range (`new_start <= existing_end AND new_end >= existing_start`). If one exists, raise E16.
4. Insert the TERM row with creator and last editor set to the actor.
5. Write the AUDIT_LOG row.
6. `COMMIT`.
7. `RELEASE_LOCK('issm.term_maintenance')`.

**Release on exceptions.** The procedure declares an EXIT handler for SQLEXCEPTION. The handler runs `ROLLBACK`, then calls `RELEASE_LOCK('issm.term_maintenance')` **only if this session holds the lock** (GET_LOCK returned 1), then re-raises the original error. The lock is therefore released on every error path after acquisition, including E16, which is raised after acquisition. E24 is raised in step 1, before the lock is taken, so no release is needed for it. If GET_LOCK returned 0 or NULL (E23), nothing is held, and the handler only rolls back and re-raises.

**Session-level behaviour.** `GET_LOCK` is held by the session, not by the transaction, so `COMMIT` does not release it. The explicit release is required. If a session dies before releasing, MySQL releases the lock when the connection closes, so a crashed caller cannot block others indefinitely.

**Timeouts on row locks.** P12, P17, P18 and others wait for InnoDB row locks. If the wait exceeds `innodb_lock_wait_timeout` (default 50 seconds), MySQL returns error 1205. The procedure does not swallow the error. The caller retries the whole call, the same as for deadlock 1213 (Section 10.3). The default is kept and recorded in the test results.

**Tests.** T-54 (E23 after timeout, no row written), T-55 (lock released after E16, so a second session acquires it at once), T-36 to T-38 (TR-01), and a medical-booking/term-creation interleaving test (added to the concurrency test plan).

### 5.7 P17 accommodation assignment: student and unit locks

**Problem addressed.** Two sessions assigning different students to the same unit could each count fewer than `bed_count` beds in use, and both insert. Writes for the same student are serialised by the STUDENT lock. The lock adds no business rule.

**Steps.**
1. Derive the actor from the connecting account, check the procedure role, then lock the acting STAFF row `FOR SHARE` and verify `is_active = TRUE`. Hold the lock through commit or rollback; otherwise raise E01 (approved BR-14b).
2. Validate dates: `check_out_date` if present must be after `check_in_date` (E25).
3. Start the transaction.
4. Lock the STUDENT row (FOR UPDATE). This serialises every accommodation assignment for that student.
5. Lock the ACCOMMODATION_UNIT row (FOR UPDATE). This serialises every assignment to that unit.
6. Evaluate occupancy at the finite set of dates on which occupancy can change, rather than iterating every calendar day. Candidate dates are `check_in_date`, every existing assignment's `check_in_date` within the candidate interval, and every existing non-NULL `check_out_date + INTERVAL 1 DAY` within the candidate interval. For each candidate date `d`, count existing assignments on this unit satisfying `check_in_date <= d AND (check_out_date IS NULL OR check_out_date >= d)`. Include the proposed assignment in the count for dates it covers. This boundary-date method works when the proposed `check_out_date` is NULL (open-ended) and identifies the earliest date at which occupancy would exceed `bed_count`.
7. If the count exceeds `bed_count` at any candidate date, raise E17 with the earliest conflicting date. Existing open-ended assignments are treated as continuing indefinitely. A NULL proposed `check_out_date` is also treated as open-ended.
8. No student-level accommodation-overlap rule exists (Section 13, item 18). E22 is not raised, and no overlap check is made. The STUDENT lock in step 4 serialises writes for the student and does not add a restriction.
9. Insert the assignment with creator and last editor set to the actor.
10. Write the AUDIT_LOG row.
11. `COMMIT`.

**Why both locks are needed.** The STUDENT lock serialises writes for that student, because no other assignment for that student can start while this one runs. It enforces no additional rule. The UNIT lock makes the bed count exact, because no other assignment to that unit can start while the count runs. Taking the locks in this order is required to avoid deadlock with P18 and with any procedure that touches both rows.

**Release.** Locks are released at `COMMIT` or `ROLLBACK`. The EXIT handler rolls back on any error, so no lock is held after an error.

**Tests.** T-21 (single over-capacity case), T-22 (back-to-back assignments), T-53 (20 concurrent attempts on a 1-bed unit: exactly one succeeds). T-52 confirms that two overlapping assignments for one student are both accepted, because no student-level overlap rule is approved (Section 13, item 18).

---

## 6. Cascade rule for F29

F29 (REQUEST_CHECKLIST_ITEM.request_id → SERVICE_REQUEST) retains ON DELETE CASCADE (Section 13, item 9). NFR-R4 requires deletion of students, service requests, or accommodation units with history to be prevented or handled as a soft delete. No ordinary role has DELETE privileges. In addition, BEFORE DELETE protection triggers prevent physical deletion of a STUDENT, SERVICE_REQUEST, or ACCOMMODATION_UNIT when dependent business/history records exist. A SERVICE_REQUEST created through P08 always has its first REQUEST_STATUS_HISTORY row (OI-6), so F29 cannot be reached by deleting a request with history. Student and unit records with history are retained and deactivated where the approved schema provides an `is_active` flag; service requests are retained through their status/history rather than physically deleted.

---

## 7. Triggers and their justification

The design uses triggers only where a rule must apply to every writer, including the owner account. Procedures do the rest.

### 7.1 Append-only triggers

- **Tables:** AUDIT_LOG, REQUEST_STATUS_HISTORY, STUDY_STATUS_HISTORY.
- **Events:** BEFORE UPDATE and BEFORE DELETE raise E19.
- **Why a trigger:** role grants already remove UPDATE and DELETE for every role (Section 9). The trigger protects against change by the owner account, which has DDL and DML rights. Since the owner is the procedure definer, this guard is the only table-level control on history.

### 7.2 NFR-R4 delete-protection triggers

- **Tables:** STUDENT, SERVICE_REQUEST, ACCOMMODATION_UNIT.
- **Event:** BEFORE DELETE. If the target row has dependent business or history records, raise E19 and refuse the physical deletion. This protects students with study/request history, requests with status/checklist/booking history, and units with accommodation assignments.
- **Soft-delete path:** where `is_active` exists, use the approved deactivation procedure; SERVICE_REQUEST is retained through its status and history. No ordinary role has DELETE privileges. The trigger is a final safeguard for owner-level operations.

### 7.3 Accountability immutability trigger

- **Tables:** the 13 tables in Section 2.4.
- **Event:** BEFORE UPDATE. Raises E20 if `created_by_staff_id` changes.
- **Why a trigger:** the logical design (Section 5.3) requires that Stage 4 enforce "`created_by_staff_id` never changes". No procedure is the right place for it, because a direct UPDATE by the owner would bypass procedures.
- **What procedures do not repeat:** procedures do not re-check immutability. They set `last_updated_by` only.

### 7.4 Triggers not used (and why)

| Candidate | Decision | Reason |
|---|---|---|
| BR-16 backdating | Procedure only | New requests are refused by P08 and bookings are refused by P12 when their requested/slot dates are in the past. P11 slot creation is not subject to BR-16. Roles have no direct INSERT on requests or bookings. A trigger would duplicate the procedure checks. BR-16 applies to new requests and bookings (Section 13, item 3). |
| BR-06 capacity | Procedure only | The lock and count in P12 are the only correct place. A trigger cannot take the lock first. |
| BR-07, BR-10, FR-24, TR-01, TR-02 | Procedure only | Multi-row checks under locks. Triggers would run without the lock order and would duplicate P12, P15, P16, P19. |
| BR-14 | Procedure only | Assignment checks the target staff member's active status in P10. BR-14b is a separately approved additional security rule (not an original Stage 1 rule); it checks the acting staff member for every staff-initiated write procedure P02–P19. |
| Status transitions (BR-04) | Procedure only | One place, one transaction with the history row (NFR-R3). |
| Status CHECK (C-03) | CHECK constraint | Static list, no triggers needed. |

---

## 8. Views and reports (FR-36, FR-37, NFR-S3)

### 8.1 Views (at least 2 required)

| ID | Name | Type | Purpose | Base tables |
|---|---|---|---|---|
| V-01 | v_request_summary_by_category | View | Report 1: open requests by category and status. | SERVICE_REQUEST, SERVICE_CATEGORY |
| V-02 | v_slot_utilization | View | Report 3: active bookings, capacity, and free places per slot and clinic. Derived count (`booked_count` is not stored, CD-08). | APPOINTMENT_SLOT, APPOINTMENT_BOOKING |
| V-03 | v_overdue_requests | View | Report 2: open requests whose requested date has passed. | SERVICE_REQUEST |
| V-04 | v_possible_duplicate_requests | View | Report 8: students with more than one request in the same category in the same TERM. | SERVICE_REQUEST, SERVICE_CATEGORY, TERM |
| V-05 | v_student_masked | View | NFR-S3, A-05. Passport number and contact details masked. Used by analysts. | STUDENT |
| V-06 | v_request_masked | View | Request list for analysts with student identity masked. | SERVICE_REQUEST, STUDENT (via V-05 masking rules) |

**Masking rule (V-05, V-06).** Passport number: keep the first 2 characters and replace the rest with `*`. Email: keep the first character and the domain. Phone: keep the last 3 digits. Name: shown in full, because report 4 needs it to identify students. This rule is approved (Section 13, item 8).

**SECURITY.** Views run as `SQL SECURITY DEFINER`. Analysts have SELECT on views only, so they do not need base-table privileges.

### 8.2 The eight UC-08 reports

| # | Report (UC-08) | Implementation | Object | Source |
|---|---|---|---|---|
| 1 | Open service requests by category and status | View | V-01 | FR-36 |
| 2 | Overdue requests (requested date passed, not completed) | View | V-03 | FR-14, FR-36 |
| 3 | Appointment utilisation by slot and clinic | View | V-02 | FR-36 |
| 4 | Students with no active insurance on a given date | Stored procedure | P20 | FR-27, FR-36 |
| 5 | Permits expiring within 60 days | Stored procedure | P21 | FR-23, FR-36 |
| 6 | Accommodation occupancy by building on a given date | Stored procedure | P22 | FR-31, FR-36 |
| 7 | Officer workload (status-history actions per staff member per month) | Stored procedure | P23 | FR-36 |
| 8 | Students with more than one request in the same category in the same term | View | V-04 | FR-36 |

**Summary of report mechanisms:** 4 views (1, 2, 3, 8), 4 stored procedures (4, 5, 6, 7), 0 direct queries. The views and procedures serve as the "2 views" requirement (FR-37) with 4 views. Procedures are used where a date or month parameter is needed, since views cannot take parameters.

**Report 7 definition (approved, Section 13, item 6).** Officer workload = number of REQUEST_STATUS_HISTORY rows with `changed_by_staff_id` = that staff member and `changed_at` within the month.

**Report 2 definition (approved, Section 13, item 4).** Overdue uses `requested_date` (UC-08). `deadline_date` is displayed as a separate column (FR-14).

---

## 9. Users, roles and permissions (FR-34, NFR-S1, NFR-S2)

### 9.1 Roles

Four MySQL roles: `role_admin`, `role_officer`, `role_coordinator`, `role_analyst`. Each role maps to one value of `STAFF.role` (FR-34).

| Object type | admin | officer | coordinator | analyst |
|---|---|---|---|---|
| Base tables (any) | No direct DML | No direct DML | No direct DML | No access |
| Base tables, SELECT | All 16 base tables | STUDENT, SERVICE_REQUEST, SERVICE_CATEGORY, REQUIRED_ITEM, REQUEST_CHECKLIST_ITEM, REQUEST_STATUS_HISTORY, APPOINTMENT_SLOT, APPOINTMENT_BOOKING, TERM, PERMIT_RECORD, INSURANCE_POLICY, ACCOMMODATION_UNIT, ACCOMMODATION_ASSIGNMENT | APPOINTMENT_SLOT, APPOINTMENT_BOOKING, SERVICE_REQUEST (columns needed for scheduling), TERM, V-05 | None |
| Views | All | All except none | V-02, V-05 | V-01 to V-06 |
| Procedures (EXECUTE) | P02 to P19 and P20 to P23 (P01 remains installer-only) | P04, P05, P08 to P10, P12 to P18, P20 to P23 | P10, P11, P13 | P20 to P23 only |

**Analyst (NFR-S2, AC-07).** The analyst has no privilege on base tables and no write procedure. The analyst reads only views V-01 to V-06 and runs the four report procedures.

**Admin (STAFF).** Only P01 (owner) creates the first admin. P02 creates others. No role has direct INSERT on STAFF.

### 9.2 Actor identity and account mapping

**Mapping.** One MySQL account per staff member, named `issm_<staff_no>`. Example: staff_no `S0042` maps to account `issm_S0042`. The procedure derives the staff member from the connecting account name with a lookup on `STAFF.staff_no`. No separate mapping table is needed.

**Constraints on the convention.** `staff_no` must use letters and digits only, and the account name must not exceed 32 characters (MySQL limit). This convention is approved (Section 13, item 10).

**Why the procedure uses the connecting account.** `USER()` returns the connecting account even inside a `SQL SECURITY DEFINER` procedure (`CURRENT_USER()` returns the definer, so it is not used). Using `USER()` prevents an officer from acting as another staff member by passing a different ID.

### 9.2.2 Approved BR-14b active-actor enforcement

The project owner approved BR-14b as an additional security rule for this physical design. For every staff-initiated write procedure P02–P19:

1. Resolve the actor from the authenticated connecting account using the account-to-STAFF mapping; callers cannot supply or override the actor ID.
2. Begin the transaction and acquire any earlier locks required by the global order in Section 1.
3. Lock the acting STAFF row `FOR SHARE`; confirm that exactly one row maps to the account and that `is_active = TRUE`.
4. If the mapping is missing, ambiguous, or inactive, raise E01 and roll back before any business-table write or AUDIT_LOG insert.
5. Hold the actor row lock until commit or rollback. This makes concurrent deactivation serialize with in-flight writes: an in-flight write completes before P03 can deactivate the actor; after deactivation commits, subsequent writes fail with E01.

For procedures that also change a target STAFF row (P03 and P10), acquire actor and target rows in ascending `staff_id` order. Lock the actor `FOR SHARE` and target `FOR UPDATE`; if they are the same row, acquire it once `FOR UPDATE` and validate that it was active at the start of the operation. P01 is the sole exception because it creates the first staff account. Read-only report procedures P20–P23 do not perform business writes and are not subject to BR-14b; their GRANTs remain authoritative.

### 9.3 Defence in depth: role check inside procedures

Each procedure checks the actor's `STAFF.role` against the list in Section 5.1. This is a second layer. The first layer is the GRANT. The check matters if an account is granted the wrong role. This approach is approved (Section 13, item 5).

### 9.4 Authentication

- Authentication plugin: `caching_sha2_password` (MySQL 8.0 default).
- Passwords are set by the owner at account creation. They are never stored in the repository.
- Deactivating a staff member in STAFF (P03) is followed by the installer workflow in Section 9.5 C: lock the corresponding MySQL account and terminate its existing sessions. Independently, every staff-initiated write procedure P02–P19 enforces approved BR-14b by locking the acting STAFF row `FOR SHARE` and rejecting an inactive actor with E01.
- Owner accounts: `issm_owner` (DDL and procedure definer) and `issm_installer` (runs P01 once). Neither account is given to any staff role.

---

### 9.5 Operational workflow

**A. Creating a staff record and its MySQL account**
1. The admin runs P02 (`sp_create_staff`). This inserts the STAFF row with `staff_no`, name, role, department and `is_active` = TRUE. Both accountability columns are set to the admin's own ID (OI-3).
2. The installer script (`05_security/02_account_template.sql`) runs once per new staff member. The installer, not the admin, creates the account:
   - Account name `issm_<staff_no>` (Section 9.2, Section 13, item 10).
   - Authentication with `caching_sha2_password`. The initial password is set by the installer and delivered out of band. It is not stored in the repository.
   - `ALTER USER ... PASSWORD EXPIRE` so the staff member must change it at first login.
3. The installer checks the mapping (Section 9.2.1 below) before it grants anything. If the check fails, the account is not created.

**9.2.1 One-to-one mapping check.** The installer runs this check after creating an account, and the test suite runs it for all accounts:
- Every `issm_%` account maps to exactly one STAFF row, through `staff_no = SUBSTRING(user, 6)`.
- `staff_no` is UNIQUE (Section 3.1), so no two accounts can map to the same row.
- Every STAFF row with `is_active` = TRUE has exactly one account. Every STAFF row with `is_active` = FALSE has an account in the LOCKED state.
- No account exists without a STAFF row.
The check is a query. It produces a list of violations, which must be empty.

**B. Assigning the four roles**
- Each account is granted one role: `role_admin`, `role_officer`, `role_coordinator` or `role_analyst`.
- The role must equal `STAFF.role` for that staff member. The installer compares the two before the grant. A mismatch stops the grant and is reported.
- `SET DEFAULT ROLE` is set to the single role, so the role is active at login.
- Procedure-level role checks (Section 9.3) use the same `STAFF.role` value, so the grant and the procedure check cannot disagree without the installer catching it.
- Changing a role is an UPDATE of `STAFF.role` by the admin (P03), followed by re-running the installer step for that account: revoke the old role, grant the new one, and set the default role.

**C. Deactivating staff and locking their accounts**
1. P03 validates its acting admin under BR-14b and locks the actor and target STAFF rows in ascending `staff_id` order (target `FOR UPDATE`). It sets `is_active` = FALSE and commits. P10 takes the same target STAFF-row lock before checking the assignee, so assignment and deactivation serialize. Every other staff-initiated write procedure holds the actor row `FOR SHARE` for its transaction; deactivation therefore waits for in-flight writes, and later writes by the inactive actor fail with E01. The installer then locks the MySQL account and terminates existing sessions.
2. The installer runs `03_lock_deactivated.sql` for that staff member, which executes `ALTER USER issm_<staff_no> ACCOUNT LOCK`. This blocks new logins.
3. Existing sessions are closed by the installer (`KILL` on the account's connection IDs) so the lock takes effect at once.
4. Reactivation is the reverse: P03 sets `is_active` = TRUE, then the installer runs `ALTER USER ... ACCOUNT UNLOCK`.
5. Deactivated staff keep their STAFF row and their history. They are never deleted (NFR-R4).

**D. Restricting the definer account**
- `issm_owner` owns all procedures, views and triggers. It is used only by the installer for DDL and for the one-time P01.
- No role, staff account or person receives its password for routine work. The password is held by the course team.
- `issm_owner` is granted no login for routine use. After installation it is locked with `ALTER USER issm_owner ACCOUNT LOCK`. The installer unlocks it only for a rebuild.
- Because the procedures run as `SQL SECURITY DEFINER`, the definer's rights are applied without logging in as the definer. Locking the account does not stop the procedures. This is checked by T-57.
- Staff connect only with their own accounts. No account is granted the `SUPER` privilege or `GRANT OPTION`.

**E. Preventing analysts from reaching personal base tables**
- `role_analyst` receives SELECT on views V-01 to V-06 and EXECUTE on P20 to P23 only (Section 9.1).
- No SELECT privilege is granted on any base table to `role_analyst`. This includes STUDENT, PERMIT_RECORD, INSURANCE_POLICY and ACCOMMODATION_ASSIGNMENT.
- Views V-05 and V-06 mask passport and contact data (Section 8.1), so analyst reports show only masked values.
- Views run as `SQL SECURITY DEFINER`, so they read base tables under the owner's rights. The analyst never needs base-table rights to read a view.
- Tested by T-47, T-58, T-59 and T-60.

**F. Testing masked views and prohibited updates**
- Masked views: log in as an analyst account, `SELECT` from V-05 and V-06, and check that passport numbers and contact fields are masked (T-58).
- Prohibited direct access: the same analyst account attempts `SELECT` from STUDENT (T-59) and `UPDATE` on V-05 (T-60). Both must return MySQL error 1142 or 1044.
- Prohibited updates by officers: an officer account attempts `UPDATE STUDENT` directly. It must be refused, because officers change students only through P05 (T-60b, see Section 10.6).

---

## 10. Test plan

### 10.1 Rule-by-rule test cases

Each row is a test. The expected result is an error, a success, or a constraint refusal. Error codes are in Section 5.4.

| ID | Rule | Scenario | Expected |
|---|---|---|---|
| T-01 | BR-01 | Insert a second student with the same student_no | Refused (UK) |
| T-02 | BR-02, FR-04 | Register a student with an existing passport and nationality (P04) | E04 |
| T-03 | BR-02 | Same passport number, different nationality | Allowed |
| T-04 | BR-03 | Request with no student or no category | Refused (NOT NULL) |
| T-05 | BR-04 | Submitted to In Progress, then In Progress to Completed (P09) | Allowed |
| T-06 | BR-04 | Completed to In Progress | E06 |
| T-07 | BR-05, NFR-R3 | Status change creates exactly one history row | Row count = 1 |
| T-08 | NFR-R3 | Force the history insert to fail | Status unchanged (rollback) |
| T-09 | BR-06 | Slot capacity 3, book 4 sequentially | Fourth refused, E10 |
| T-10 | BR-06, AC-04 | Capacity 10, 25 concurrent attempts (Section 10.3) | Exactly 10 succeed |
| T-11 | BR-07 | Student books a second medical slot in the same term | E13 |
| T-12 | BR-07, TR-02, CD-03 | Medical booking on a slot outside all terms | Allowed |
| T-13 | BR-07 | Non-medical category, two bookings in the same term | Allowed |
| T-14 | BR-07, lock order | One student, two medical slots in the same term, 2 concurrent attempts | Exactly one succeeds |
| T-15 | BR-08 [OPT] | Complete a request with an unreceived required item | E07 |
| T-16 | BR-09 | Insurance end equals start (P16) | E25 |
| T-17 | BR-10 | Overlapping insurance for the same student (P16) | E14 |
| T-18 | BR-10 | Insurance ending the day before a new policy starts | Allowed |
| T-19 | BR-11 | Check-out before check-in (P18) | E25 |
| T-20 | BR-11 | Open assignment (no check-out) | Allowed |
| T-21 | BR-12, FR-30 | Assignment exceeding beds on one date | E17 with the first conflicting date |
| T-22 | BR-12 | Back-to-back assignments in a full unit | Allowed |
| T-23 | BR-13 | Permit with expiry equal to issue | E25 |
| T-24 | BR-14 | Assign request to inactive staff (P10) | E08 |
| T-25 | BR-14b | Inactive actor attempts to create a booking through P12 | E01; no booking or audit row is written |
| T-26 | BR-15 | Delete a category used by a request | Refused (FK RESTRICT) |
| T-27 | BR-16 | Open a request with a requested date in the past (P08), then attempt to book a slot dated yesterday (P12) | E09 in both cases |
| T-28 | BR-16 | Book a slot dated tomorrow | Allowed |
| T-29 | CR-01 | Permit linked to a request of another student (P15) | E21 |
| T-30 | CR-02 | Catalogue check: APPOINTMENT_BOOKING has no student column | Confirmed |
| T-31 | CR-03 | Slot category differs from request category (P12) | E11 |
| T-32 | CR-03 | Category is not an appointment type (P12) | E12 |
| T-33 | CR-03, OI-1 | Update SERVICE_REQUEST.category_id with a booking present | Refused (F11, ON UPDATE RESTRICT) |
| T-34 | CR-03, OI-1 | Update APPOINTMENT_SLOT.category_id with a booking present | Refused (F12, ON UPDATE RESTRICT) |
| T-35 | CR-04 [OPT] | Checklist item from another category attached to a request | Refused by procedure |
| T-36 | TR-01 | Term with start after end | Refused (C-14); procedure pre-check E24 |
| T-37 | TR-01 | Term overlapping an existing term (P19) | E16 |
| T-38 | TR-01 | Adjacent terms | Allowed |
| T-39 | TR-02 | Slot date inside exactly one term, and a slot date inside none | Lookup returns one term, then none |
| T-40 | FR-24 | Overlapping permit of the same type (P15) | E15 |
| T-41 | FR-24 | Overlapping permit of a different type | Allowed |
| T-42 | OI-3 | Run P01 twice | Second run refused, E02 |
| T-43 | OI-3 | P02 with an empty staff table | Refused, E03 |
| T-44 | OI-3 | Non-bootstrap staff row with NULL creator (direct insert by owner) | Refused (FK or pre-check) |
| T-45 | 5.3, E20 | UPDATE created_by_staff_id on any of the 13 tables | Refused, E20 |
| T-46 | D-14, E19 | UPDATE or DELETE an AUDIT_LOG or history row (owner account) | Refused, E19 |
| T-47 | AC-07 | Analyst UPDATE on STUDENT | Refused, MySQL error 1142 |
| T-48 | FR-33 | Every write procedure leaves creator and last editor = actor | Verified by query |
| T-49 | E-2 | Status Submitted with completed_at set | Refused (C-04) |
| T-50 | NFR-R4 | Owner-level DELETE of a student, request, or unit with dependent history | Refused by NFR-R4 BEFORE DELETE trigger (E19); ordinary roles also lack DELETE grants |

### 10.2 Coverage check

Every approved BR-01 to BR-16, CR-01 to CR-04, TR-01, TR-02, FR-04, FR-24, OI-3, BR-14b and AC-07 has at least one test above. BR-14b is an approved additional security rule, not a claim that it was part of the original Stage 1 requirements. CR-04 and BR-08 are tested only if the checklist is in scope.

### 10.3 AC-04 concurrency test

- **Setup:** one slot with capacity 10. Fresh data for each run.
- **Attempts:** 25 simultaneous sessions, each calling P12 for a different student and request on the same slot. (Minimum 20 per AC-04.)
- **Synchronisation:** each client connects, then waits on a named server lock held by the harness. The harness releases it so all clients start together.
- **Retry:** a client that gets deadlock error 1213 retries its call up to 3 times.
- **Expected:** exactly 10 bookings succeed; 15 return E10; the final count of ACTIVE bookings is 10; no slot count ever exceeds capacity.
- **Repetitions:** run 10 times. Record each result.
- **Tooling:** shell script with the `mysql` command-line client run as parallel processes. Python is not used for the harness, because Q-07 allows Python only for data generation.

A second run uses capacity 1 with 20 attempts and expects exactly 1 success.

| T-77 | BR-07 / TR-01 concurrency | Interleave a medical booking for a date with P19 term creation; run both sessions concurrently | Shared named lock serializes them; booking evaluates the committed term state and BR-07 is not bypassed |
| T-78 | BR-16 | Attempt to book an appointment slot dated yesterday through P12 | E09 |
| T-79 | BR-14b | Attempt staff-initiated writes through representative procedures P02–P19 using an inactive mapped account; include P03 and P10 race cases | Every call is refused with E01 before business writes; no business or AUDIT_LOG rows are written. P01 remains installer-only bootstrap; P20–P23 are read-only. |

### 10.4 Test harness output

Each test writes PASS or FAIL with the observed error code. No test is marked PASS without an observed result.

| T-50 | NFR-R4 | Owner-level DELETE of a student, request, or unit with dependent history | Refused by NFR-R4 BEFORE DELETE trigger (E19); ordinary roles also lack DELETE grants |
| T-51 | BR-01 positive | Register a student with a new student_no and passport | Allowed |
| T-52 | Section 13, item 18 (no accommodation-overlap rule) | Two overlapping accommodation assignments for one student (P17) | Both accepted; no E22 raised. This is a no-new-rule verification, not a BR-10 or FR-24 test. |
| T-53 | BR-12, NFR-R2, AC-04 | 20 concurrent P17 calls on a 1-bed unit for the same dates, different students | Exactly one succeeds; the others return E17 |
| T-54 | E23, Section 5.6 | Session A holds `issm.term_maintenance`; session B calls P19 | E23 after the 10-second timeout; no TERM row written |
| T-55 | Section 5.6 release on exception | P19 raises E16 after acquiring the lock, then another session calls P19 at once | Second call acquires the lock with no wait |
| T-56 | Section 9.5 C | Deactivate a staff member, lock the account, attempt login | Login refused |
| T-57 | Section 9.5 D | Attempt login as issm_owner; then run P04 as a staff account | Login refused; P04 succeeds (definer rights work while locked) |
| T-58 | NFR-S3, A-05 | Analyst SELECT on v_student_masked | Passport masked; email and phone masked |
| T-59 | NFR-S2, AC-07 | Analyst SELECT on STUDENT directly | MySQL error 1142 |
| T-60 | Section 9.5 E, F | Analyst UPDATE on v_student_masked; officer UPDATE on STUDENT directly | Both refused (1142 or 1044) |
| T-60b | Section 9.5 F | Officer calls P05 to change a student's programme | Allowed, with one AUDIT_LOG row |
| T-61 | E05 | Open a request in an inactive category (P08) | E05 |
| T-62 | E18 | Cancel an already-cancelled booking (P13) | E18 |
| T-63 | BR-06 positive | Capacity 3: book 3, cancel 1, book again | Last booking allowed |
| T-64 | CR-01 positive | Permit linked to a request of the same student | Allowed |
| T-65 | CR-03 positive | Booking where request and slot categories match and are appointment types | Allowed |
| T-66 | OI-3 positive | P01 once, then P02 creates staff | Creator and last editor set to the admin |
| T-67 | BR-14 positive | Assign a request to an active staff member (P10) | Allowed |
| T-68 | FR-24 positive | Permit of a different type overlapping in dates | Allowed |
| T-69 | BR-09, BR-11, BR-13 positive | Valid insurance period, valid check-out, valid permit | Allowed |
| T-70 | AC-09 | Restore on a clean MySQL 8.x server (Section 10.6) | Restore succeeds; row counts match; all T-01 to T-79 (including T-60b) pass again |
| T-71 | AC-08, NFR-P1 | Run Q1 to Q7 against the implemented dataset and record available EXPLAIN evidence; separately identify any uncompleted before/after index comparison or controlled timing test | Evidence and limitations recorded in Section 12.3 |
| T-72 | Section 2.4, FR-33 | Every write procedure run once; list rows where creator or last editor is NULL | Zero rows (except the bootstrap admin, OI-3) |
| T-73 | BR-15, P11/P12 | Attempt to create a slot and book against an inactive category | Both operations refused with E05; category deactivation waits for an in-flight transaction holding the shared category lock |
| T-74 | BR-14, P03/P10 | Concurrently deactivate a staff member and assign a request to that staff member | Operations serialize on the STAFF row; assignment either completes before deactivation or is refused with E08 after deactivation |
| T-75 | BR-12, P17 | Assign an open-ended accommodation period (`check_out_date` NULL) when capacity is available, then when it is full | First succeeds; second fails with E17 and the first conflicting date |
| T-76 | BR-02, P04 | Two sessions concurrently register the same passport/nationality pair | Exactly one succeeds; the other returns E04, not a generic 1062; duplicate student_no remains native duplicate-key error |

### 10.5 E01 to E25 error tests

Every code in Section 5.4 has a defined test case. Each execution must assert the SQLSTATE 45000 and the message text prefix. No implementation or test execution results are claimed in this draft.

| Code | Test(s) | Status |
|---|---|---|
| E01 | T-25, T-79 | Test specified; execution pending |
| E02 | T-42 | Test specified; execution pending |
| E03 | T-43 | Test specified; execution pending |
| E04 | T-02 | Test specified; execution pending |
| E05 | T-61 | Test specified; execution pending |
| E06 | T-06 | Test specified; execution pending |
| E07 | T-15 | Test specified; execution pending (only if checklist is in scope) |
| E08 | T-24 | Test specified; execution pending |
| E09 | T-27 | Test specified; execution pending |
| E10 | T-09, T-10 | Test specified; execution pending |
| E11 | T-31 | Test specified; execution pending |
| E12 | T-32 | Test specified; execution pending |
| E13 | T-11 | Test specified; execution pending |
| E14 | T-17 | Test specified; execution pending |
| E15 | T-40 | Test specified; execution pending |
| E16 | T-37 | Test specified; execution pending |
| E17 | T-21, T-53 | Test specified; execution pending |
| E18 | T-62 | Test specified; execution pending |
| E19 | T-46 | Test specified; execution pending |
| E20 | T-45 | Test specified; execution pending |
| E21 | T-29 | Test specified; execution pending |
| E22 | Not used (no approved rule) | Not applicable | Not applicable; T-52 verifies that no E22 is raised |
| E23 | T-54 | Test specified; execution pending |
| E24 | T-36 | Test specified; execution pending |
| E25 | T-16, T-19, T-23 | Test specified; execution pending |

### 10.6 Operational and restore tests

- **Concurrency (AC-04).** Section 10.3: 25 sessions on a 10-place slot (requirement: at least 20), run 10 times. A second run: 20 sessions on a 1-place slot. Expected: exactly the capacity succeeds, and the active count never exceeds capacity.
- **Restore (AC-09).** `09_restore/restore_test.sh` takes the dump from the build machine and restores it to a clean MySQL 8.x server with no prior ISSM objects. Pass criteria: no errors on restore; row counts equal the build machine's counts; the procedure list, view list, trigger list and role list equal the expected lists; T-01 to T-79 (including T-60b) pass on the restored server.
- **Mapping (Section 9.5 A).** The one-to-one mapping query returns zero violations.
- **Benchmark (AC-08, NFR-P1).** The implemented dataset contains 600 students, 1,200 service requests and 160 appointment bookings. The audit recorded EXPLAIN plans for four indexed query patterns. A full benchmark against the former large-scale targets was not performed.

---

### 10.7 Test references

Test IDs T-01 to T-79, plus T-60b, are used in this document. Every test ID must be defined in Sections 10.1 to 10.6. All 19 Section 13 decisions are resolved, and BR-14b is approved as an additional security rule in Section 15. Physical design approval remains pending.

---

## 11. Physical ERD and file layout

### 11.1 Physical ERD

The diagram shows the physical types, keys and the three composite FKs (F11, F12, F15). Relationship labels use R01 to R38 and carry the optional markings. Composite FKs are shown as notes, because Mermaid cannot draw a line for a two-column key.

```mermaid
erDiagram
    STAFF {
        int staff_id PK
        varchar staff_no UK
        varchar full_name
        varchar role
        varchar department
        boolean is_active
        int created_by_staff_id FK
        int last_updated_by_staff_id FK
    }
    STUDENT {
        int student_id PK
        varchar student_no UK
        varchar full_name
        date date_of_birth
        varchar nationality
        varchar gender
        varchar passport_no
        varchar email
        varchar phone
        varchar programme
        varchar faculty
        varchar study_level
        date enrolment_date
        date expected_end_date
        varchar study_status
        boolean is_active
        int created_by_staff_id FK
        int last_updated_by_staff_id FK
    }
    SERVICE_CATEGORY {
        int category_id PK
        varchar code UK
        varchar name
        text description
        boolean is_appointment_type
        boolean is_medical
        boolean is_active
        int created_by_staff_id FK
        int last_updated_by_staff_id FK
    }
    SERVICE_REQUEST {
        int request_id PK
        varchar reference_no UK
        int student_id FK
        int category_id FK
        int assigned_staff_id FK
        date requested_date
        date deadline_date
        varchar status
        text note
        datetime created_at
        datetime completed_at
        int created_by_staff_id FK
        int last_updated_by_staff_id FK
    }
    APPOINTMENT_SLOT {
        int slot_id PK
        int category_id FK
        date slot_date
        time start_time
        time end_time
        varchar clinic_name
        int capacity
        int created_by_staff_id FK
        int last_updated_by_staff_id FK
    }
    APPOINTMENT_BOOKING {
        int booking_id PK
        int request_id FK
        int slot_id FK
        int category_id FK
        varchar status
        datetime booked_at
        datetime cancelled_at
        varchar cancel_reason
        varchar outcome
        date outcome_date
        int created_by_staff_id FK
        int last_updated_by_staff_id FK
    }
    PERMIT_RECORD {
        int permit_id PK
        int student_id FK
        int request_id FK
        varchar permit_type
        varchar reference_no
        date issue_date
        date expiry_date
        int created_by_staff_id FK
        int last_updated_by_staff_id FK
    }
    INSURANCE_POLICY {
        int policy_id PK
        int student_id FK
        varchar insurer_name
        varchar policy_no
        date coverage_start
        date coverage_end
        int created_by_staff_id FK
        int last_updated_by_staff_id FK
    }
    ACCOMMODATION_UNIT {
        int unit_id PK
        varchar building
        varchar room_no
        int bed_count
        varchar unit_type
        int created_by_staff_id FK
        int last_updated_by_staff_id FK
    }
    ACCOMMODATION_ASSIGNMENT {
        int assignment_id PK
        int student_id FK
        int unit_id FK
        date check_in_date
        date check_out_date
        int created_by_staff_id FK
        int last_updated_by_staff_id FK
    }
    AUDIT_LOG {
        int audit_id PK
        int actor_staff_id FK
        varchar action
        varchar entity_name
        int entity_id
        datetime occurred_at
        text details
    }
    REQUEST_STATUS_HISTORY {
        int history_id PK
        int request_id FK
        int changed_by_staff_id FK
        varchar old_status
        varchar new_status
        datetime changed_at
        text reason
    }
    TERM {
        int term_id PK
        varchar name UK
        date start_date
        date end_date
        int created_by_staff_id FK
        int last_updated_by_staff_id FK
    }
    STUDY_STATUS_HISTORY {
        int history_id PK
        int student_id FK
        int changed_by_staff_id FK
        varchar old_status
        varchar new_status
        datetime changed_at
        text reason
    }
    REQUIRED_ITEM {
        int item_id PK
        int category_id FK
        varchar item_name
        boolean is_active
        int created_by_staff_id FK
        int last_updated_by_staff_id FK
    }
    REQUEST_CHECKLIST_ITEM {
        int request_id PK
        int item_id PK
        boolean is_received
        date received_date
        int created_by_staff_id FK
        int last_updated_by_staff_id FK
    }

    SERVICE_CATEGORY ||--o{ SERVICE_REQUEST : "R02 classifies"
    STUDENT ||--o{ SERVICE_REQUEST : "R01 submits"
    STAFF |o--o{ SERVICE_REQUEST : "R19 assigned (optional)"
    SERVICE_REQUEST ||--|{ REQUEST_STATUS_HISTORY : "R03 has history"
    SERVICE_CATEGORY ||--o{ APPOINTMENT_SLOT : "R04 offers"
    SERVICE_REQUEST ||--o{ APPOINTMENT_BOOKING : "R05 is booked via"
    APPOINTMENT_SLOT ||--o{ APPOINTMENT_BOOKING : "R06 holds"
    STUDENT ||--o{ PERMIT_RECORD : "R07 holds"
    SERVICE_REQUEST |o--o{ PERMIT_RECORD : "R08 may produce (optional link)"
    STUDENT ||--o{ INSURANCE_POLICY : "R09 covered by"
    STUDENT ||--o{ ACCOMMODATION_ASSIGNMENT : "R10 is assigned"
    ACCOMMODATION_UNIT ||--o{ ACCOMMODATION_ASSIGNMENT : "R11 hosts"
    TERM |o..o{ APPOINTMENT_SLOT : "R12 slot date falls in (derived, no FK)"
    STUDENT ||--o{ STUDY_STATUS_HISTORY : "R13 has (OPTIONAL)"
    SERVICE_CATEGORY ||--o{ REQUIRED_ITEM : "R14 defines (OPTIONAL)"
    SERVICE_REQUEST ||--o{ REQUEST_CHECKLIST_ITEM : "R15 tracks (OPTIONAL)"
    REQUIRED_ITEM ||--o{ REQUEST_CHECKLIST_ITEM : "R16 is tracked as (OPTIONAL)"
    STAFF ||--o{ AUDIT_LOG : "R38 performs"
```

**Staff accountability relationships (R17–R35, R36–R37):** the following supplemental ERD makes each staff-to-record relationship explicit. `created_by_staff_id` is mandatory except for the bootstrap administrator exception in R34; `last_updated_by_staff_id` follows the nullable/optional convention defined in Section 2.4. R36 and R37 are mandatory history-actor links.

```mermaid
erDiagram
    STAFF ||--o{ SERVICE_REQUEST : "R17 created_by"
    STAFF ||--o{ SERVICE_REQUEST : "R18 last_updated_by"
    STAFF ||--o{ APPOINTMENT_SLOT : "R20 created_by"
    STAFF ||--o{ APPOINTMENT_SLOT : "R21 last_updated_by"
    STAFF ||--o{ APPOINTMENT_BOOKING : "R22 created_by"
    STAFF ||--o{ APPOINTMENT_BOOKING : "R23 last_updated_by"
    STAFF ||--o{ PERMIT_RECORD : "R24 created_by"
    STAFF ||--o{ PERMIT_RECORD : "R25 last_updated_by"
    STAFF ||--o{ INSURANCE_POLICY : "R26 created_by"
    STAFF ||--o{ INSURANCE_POLICY : "R27 last_updated_by"
    STAFF ||--o{ ACCOMMODATION_UNIT : "R28 created_by"
    STAFF ||--o{ ACCOMMODATION_UNIT : "R29 last_updated_by"
    STAFF ||--o{ ACCOMMODATION_ASSIGNMENT : "R30 created_by"
    STAFF ||--o{ ACCOMMODATION_ASSIGNMENT : "R31 last_updated_by"
    STAFF ||--o{ STUDENT : "R32 created_by"
    STAFF ||--o{ STUDENT : "R33 last_updated_by"
    STAFF |o--o{ STAFF : "R34 bootstrap created_by"
    STAFF |o--o{ STAFF : "R35 last_updated_by"
    STAFF ||--o{ REQUEST_STATUS_HISTORY : "R36 changed_by"
    STAFF ||--o{ STUDY_STATUS_HISTORY : "R37 changed_by"
```

**Composite keys and FKs not drawn above:**
- **F11** `APPOINTMENT_BOOKING(request_id, category_id)` → `SERVICE_REQUEST(request_id, category_id)`. ON UPDATE RESTRICT. Relates R05 and CR-03.
- **F12** `APPOINTMENT_BOOKING(slot_id, category_id)` → `APPOINTMENT_SLOT(slot_id, category_id)`. ON UPDATE RESTRICT. Relates R06 and CR-03.
- **F15** `PERMIT_RECORD(request_id, student_id)` → `SERVICE_REQUEST(request_id, student_id)`. Nullable. Relates R08 and CR-01.

**Staff accountability links:** R17–R35, R36 and R37 are shown individually in the supplemental relationship diagram below. Each label identifies the corresponding logical relationship and its FK role. The full mapping is also listed in Section 11.2.

### 11.2 Relationship traceability (R01 to R38)

| R | Physical FK | Notes |
|---|---|---|
| R01 | F03 | |
| R02 | F04 | |
| R03 | F24 | |
| R04 | F07 | |
| R05 | F09, F11 | F11 is composite with category_id |
| R06 | F10, F12 | F12 is composite with category_id |
| R07 | F14 | |
| R08 | F15 | Optional link, composite with student_id |
| R09 | F17 | |
| R10 | F20 | |
| R11 | F21 | |
| R12 | None | Derived in P12, P11, P19. No FK. |
| R13 | F26 | OPTIONAL |
| R14 | F28 | OPTIONAL |
| R15 | F29 | OPTIONAL. CASCADE (Section 6) |
| R16 | F30 | OPTIONAL |
| R17 | F06 (created_by) | |
| R18 | F06 (last_updated_by) | |
| R19 | F05 | Nullable |
| R20 | F08 (created_by) | |
| R21 | F08 (last_updated_by) | |
| R22 | F13 (created_by) | |
| R23 | F13 (last_updated_by) | |
| R24 | F16 (created_by) | |
| R25 | F16 (last_updated_by) | |
| R26 | F18 (created_by) | |
| R27 | F18 (last_updated_by) | |
| R28 | F19 (created_by) | |
| R29 | F19 (last_updated_by) | |
| R30 | F22 (created_by) | |
| R31 | F22 (last_updated_by) | |
| R32 | F02 (created_by) | |
| R33 | F02 (last_updated_by) | |
| R34 | F01 (created_by) | |
| R35 | F01 (last_updated_by) | |
| R36 | F25 | Creator of history row |
| R37 | F27 | OPTIONAL |
| R38 | F23 | Actor of audit row |
| (TERM) | F31 (2 constraints) | OI-2 |
| (STAFF) | F32 (2 constraints, bootstrap NULL) | OI-3 |
| (REQUIRED_ITEM) | F33 (2 constraints) | OI-4, OPTIONAL |
| (REQUEST_CHECKLIST_ITEM) | F34 (2 constraints) | OI-4, OPTIONAL |

### 11.3 File layout (NFR-M1)

All files are created after approval. The layout is:

```
db/
  README.md                       Build order, install steps, version notes
  01_schema/
    01_create_tables.sql          16 tables, columns, types, PK, UK, CHECK
    02_foreign_keys.sql           47 FK constraints (F01 to F34 expanded)
    03_indexes.sql                Indexes from Section 12
  02_routines/
    01_staff_bootstrap.sql       P01, P02, P03
    02_students_categories.sql   P04 to P07
    03_requests.sql              P08 to P10
    04_booking.sql               P11 to P14 (P12 is the concurrency-critical procedure)
    05_permits_insurance.sql     P15, P16
    06_accommodation.sql         P17, P18
    07_terms.sql                 P19
    08_reports.sql               P20 to P23
  03_triggers/
    01_append_only.sql           AUDIT_LOG, REQUEST_STATUS_HISTORY, STUDY_STATUS_HISTORY
    02_accountability.sql        Creator immutability on 13 tables
  04_views/
    01_views.sql                 V-01 to V-06
  05_security/
    01_roles.sql                 Four roles and grants (Section 9.1)
    02_account_template.sql      Account creation template. No passwords.
    03_lock_deactivated.sql      ACCOUNT LOCK for inactive staff
  06_data/
    01_generate_data.sql         Q-07 SQL test-data generator (Section 12)
    02_verify_data.sql           Row counts and rule checks after load
  07_tests/
    01_rule_tests.sql            T-01 to T-50
    02_concurrency/
      run_ac04.sh                Parallel mysql clients, barrier, retry
      results/                   Recorded outputs
  08_benchmark/
    01_explain_before.sql        Queries Q1 to Q7 before indexes
    02_explain_after.sql         Same queries after indexes
    results/
  09_restore/
    restore_test.sh              AC-09 clean-server restore
  99_drop_all.sql                Reset for tests only
docs/
  04_physical_design.md          This document
```

Rule for file naming: numbered prefix per stage. Build order is the numbering.

---

## 12. Indexes, data generation and benchmarks (NFR-P1 to NFR-P3)

### 12.1 Proposed indexes

Indexes follow the access paths in NFR-P2. InnoDB creates indexes automatically for FKs and UKs, so only extra indexes are listed. Each index is justified by an EXPLAIN plan before and after (NFR-P3). Indexes that do not improve a measured query are removed.

| Index | Table | Columns | Access path |
|---|---|---|---|
| IX-01 | STUDENT | full_name | FR-03 search by name |
| IX-02 | STUDENT | programme | FR-03 search by programme |
| IX-03 | STUDENT | nationality | FR-03 search by nationality |
| IX-04 | SERVICE_REQUEST | student_id, status | Requests by student (NFR-P2) |
| IX-05 | SERVICE_REQUEST | category_id, status | Report 1 |
| IX-06 | SERVICE_REQUEST | status, requested_date | Report 2 (overdue) |
| IX-07 | APPOINTMENT_SLOT | slot_date | Bookings by date (NFR-P2) |
| IX-08 | APPOINTMENT_SLOT | category_id, slot_date | Slot lookup by category |
| IX-09 | APPOINTMENT_BOOKING | slot_id, status | BR-06 count under lock (P12 step 10) and report 3 |
| IX-10 | APPOINTMENT_BOOKING | request_id, status | BR-07 student lookup (P12 step 11) |
| IX-11 | PERMIT_RECORD | student_id, permit_type, issue_date | FR-24 overlap check |
| IX-12 | PERMIT_RECORD | expiry_date | Report 5 |
| IX-13 | INSURANCE_POLICY | student_id, coverage_end | BR-10 overlap check; report 4 |
| IX-14 | ACCOMMODATION_ASSIGNMENT | unit_id, check_in_date | BR-12 overlap check; report 6 |
| IX-15 | TERM | start_date, end_date | TR-02 lookup by slot date |
| IX-16 | AUDIT_LOG | entity_name, entity_id | Audit lookup |
| IX-17 | REQUEST_STATUS_HISTORY | changed_by_staff_id, changed_at | Report 7 |
| IX-18 | REQUEST_STATUS_HISTORY | request_id, changed_at | History for one request |

### 12.2 Test data generator (Q-07)

- **Language:** SQL only (recursive common table expressions and set-based inserts). No Python.
- **Implemented volumes (NFR-P1, revised):** 600 students; 1,200 service requests; 160 appointment bookings; 32 appointment slots; 180 permit records; 160 insurance policies; 40 accommodation units; 160 accommodation assignments; 40 study-status history rows; 4,400 request checklist items; 2,400 request-status history rows; 9,407 audit-log rows at the recorded audit snapshot; 4 staff; and 6 service categories.
- **Dataset scope.** These are the actual generated test volumes used for the project validation. The former large-scale targets (50,000 students, 200,000 requests and 100,000 bookings) were not loaded and are not reported as completed.
- **Rule compliance.** The generated data was checked using the project's automated integrity-validation suite. The final test report records 32 tests passed, 0 needing review. This is evidence for the tested dataset and does not establish large-scale capacity.
- **Synthetic data.** Test student and operational records are fictional/synthetic.

### 12.3 Benchmark plan (AC-08, NFR-P2, NFR-P3)

| Query | Purpose | Target |
|---|---|---|
| Q1 | Student by student_no | Under 200 ms |
| Q2 | Requests by student | Under 200 ms |
| Q3 | Bookings by slot date | Under 200 ms |
| Q4 | Active count per slot (BR-06) | Under 200 ms |
| Q5 | Student's medical bookings in a term (BR-07) | Under 200 ms |
| Q6 | Insurance overlap for one student (BR-10) | Under 200 ms |
| Q7 | Report 1 (V-01) | Under 200 ms |

- For each query: EXPLAIN before indexes, EXPLAIN after indexes, and timing over repeated runs.
- At least 5 queries are reported (AC-08). This plan covers 7.
- Machine and MySQL configuration are recorded with the results (A-06, Q-09).
- **Available results and limitations:** the security/performance audit recorded EXPLAIN plans for four query patterns. All four used an index (`type=ref`) for the relevant lookup. The audit's client-observed elapsed times included launching `mysql.exe` and establishing a connection, so they are not pure SQL execution times and are not used to claim the 200 ms target was met. A controlled repeated-query benchmark and EXPLAIN comparison before and after index creation remain outstanding.

---

## 13. Decisions and resolutions

All 19 decisions below have been reviewed and approved or explicitly resolved. They are part of this physical design revision; changes require a new revision.

| # | Item | Recommendation | Why it matters |
|---|---|---|---|
| 1 | Student-row lock for student-specific booking, insurance and permit checks. | **Approved.** STUDENT is locked first in P12, P15, P16 and P17. The lock serialises writes for that student. It adds no business rule. | Serialises BR-07, BR-10 and FR-24 checks (T-14). |
| 2 | BR-04 transition table. | **Approved.** Submitted → In Progress, Submitted → Cancelled, Submitted → Rejected, In Progress → Completed, In Progress → Cancelled, In Progress → Rejected. Completed, Cancelled and Rejected are terminal. Verified against FR-09 (five statuses; Cancelled and Rejected as terminal exits) and BR-04 (Submitted → In Progress, In Progress → Completed, Submitted → Cancelled, all included). | Used by P09 and E06. |
| 3 | BR-16 scope. | **Approved.** BR-16 applies to new requests and bookings (A-07). Creating an appointment slot is not a booking. | P08, P12; E09; T-27, T-78. |
| 4 | Overdue definition (Report 2, V-03). | **Approved.** Uses `requested_date`. `deadline_date` is displayed separately. | V-03. |
| 5 | Role check inside procedures (Section 9.3). | **Approved.** Retained as a second layer behind the grants. | Section 9.3, P-level checks. |
| 6 | Report 7 definition (officer workload). | **Approved.** Counts status-history actions per staff member per month. | P23. |
| 7 | Coordinator booking actions. | **Approved.** Coordinators may cancel bookings (P13) but may not confirm them. No confirmed status exists in the approved model. | P13; P12 is officer-only (Section 9.1). |
| 8 | Masking rules for V-05 and V-06. | **Approved.** Passport keeps the first 2 characters; email keeps the first character and the domain; phone keeps the last 3 digits; name shown in full. | NFR-S3, A-05; masking tests T-58, T-60. |
| 9 | F29 ON DELETE CASCADE. | **Approved.** Retained. Ordinary roles have no DELETE privilege; NFR-R4 triggers also block owner-level deletion of protected students, requests and units with dependent history. | F29; T-50. |
| 10 | Account naming `issm_<staff_no>`. | **Approved.** | Section 9.2, 9.5. |
| 11 | Case-insensitive collation. | **Approved.** Identifier effects are in Section 2.5. | Section 2.2, 2.5. |
| 12 | Inclusive overlap periods. | **Approved.** Adjacent periods are allowed. | Section 1; P15, P16, P17; T-18, T-38. |
| 13 | Insurance and permit "active" status. | **Approved.** Every stored insurance and permit record is treated as active. | BR-10, FR-24; P15, P16. |
| 14 | CHECKs for capacity and bed_count. | **Approved.** `capacity >= 1` (C-06) and `bed_count >= 1` (C-12) are enforced. | Section 2.3, Section 4. |
| 15 | Derived `booked_count`. | **Approved.** Kept derived under the slot lock. Storage is not decided until benchmark evidence exists (Section 12.3). | CD-08, D-07, V-02. |
| 16 | Procedures run as `SQL SECURITY DEFINER`. | **Approved.** Owner privileges are restricted (Section 9.5 D). | Section 5.1, 9.5 D. |
| 17 | Account lock for deactivated staff. | **Approved.** The installer locks the MySQL account when staff are deactivated (Section 9.5 C). | T-56. |
| 18 | Student-level accommodation overlap. | **Resolved: no rule.** No student-level accommodation-overlap restriction is introduced. The STUDENT lock serialises writes only. | Section 5.7; E22 not used; T-52. |
| 19 | P19 named lock and timeout. | **Approved.** `issm.term_maintenance`, 10-second timeout. | Section 5.6; E23; T-54, T-55. |


---

## 14. Traceability (AC-10)

| Requirement or rule | Tables and columns | Procedures, triggers and views | Tests |
|---|---|---|---|
| FR-01, FR-02 | STUDENT | P04, P05 | T-02, T-03 |
| FR-03 | STUDENT | Indexes IX-01 to IX-03 | Query benchmark |
| FR-04, BR-02 | STUDENT UK (passport_no, nationality) | P04 | T-02, T-03 |
| FR-05 | STUDENT.is_active | P05 | Procedure test |
| FR-06 [OPT] | STUDENT.study_status; STUDY_STATUS_HISTORY | P05 | Procedure test |
| FR-07 | SERVICE_CATEGORY | P06, P07 | Procedure test |
| FR-08 | SERVICE_REQUEST | P08 | T-04 |
| FR-09 | SERVICE_REQUEST.status | C-03 | T-05, T-06 |
| FR-10 | REQUEST_STATUS_HISTORY | P08, P09 | T-07 |
| FR-11, BR-08 [OPT] | SERVICE_REQUEST, REQUEST_CHECKLIST_ITEM | P09 | T-15 |
| FR-12 [OPT] | REQUIRED_ITEM, REQUEST_CHECKLIST_ITEM | P09 | T-15, T-35 |
| FR-13, BR-14 | SERVICE_REQUEST.assigned_staff_id | P10 | T-24 |
| FR-14 | SERVICE_REQUEST | V-03 | Report test |
| FR-15 | APPOINTMENT_SLOT | P11 | Procedure test |
| FR-16, BR-06 | APPOINTMENT_SLOT, APPOINTMENT_BOOKING | P12 | T-09, T-10 |
| FR-17, BR-07 | APPOINTMENT_BOOKING, SERVICE_REQUEST, TERM | P12 | T-11, T-12, T-13, T-14 |
| FR-18 | APPOINTMENT_BOOKING | P13 | Procedure test |
| FR-19 [S] | APPOINTMENT_BOOKING.outcome | P14 | Procedure test |
| FR-20 | SERVICE_REQUEST (reference_no, deadline_date) | P08 | Procedure test |
| FR-21 | APPOINTMENT_SLOT, APPOINTMENT_BOOKING | P11, P12 | T-09, T-10 |
| FR-22 | PERMIT_RECORD | P15 | Procedure test |
| FR-23 | PERMIT_RECORD.expiry_date | P21 | Report test |
| FR-24 | PERMIT_RECORD | P15 | T-40, T-41 |
| FR-25 | INSURANCE_POLICY | P16 | Procedure test |
| FR-26, BR-10 | INSURANCE_POLICY | P16 | T-17, T-18 |
| FR-27 | INSURANCE_POLICY, STUDENT | P20 | Report test |
| FR-28 | ACCOMMODATION_UNIT | Section 2.3 (no procedure) | T-21 (unit setup), Section 10.6 load check |
| FR-29, BR-11 | ACCOMMODATION_ASSIGNMENT | P17, P18 | T-19, T-20 |
| FR-30, BR-12 | ACCOMMODATION_UNIT, ACCOMMODATION_ASSIGNMENT | P17 | T-21, T-22 |
| FR-31 | ACCOMMODATION_UNIT, ACCOMMODATION_ASSIGNMENT | P22 | Report test |
| FR-32 | STAFF | P02, P03 | T-43 |
| FR-33 | Accountability columns (13 tables) | All write procedures; trigger 7.2 | T-45, T-48 |
| FR-34 | STAFF.role; MySQL roles | Section 9 | T-47 |
| FR-35 | AUDIT_LOG | Written by every write procedure; trigger 7.1 | T-46 |
| FR-36 | Views V-01 to V-04; procedures P20 to P23 | Section 8.2 | Report tests |
| FR-37 | Views V-01 to V-06 | Section 8.1 | Report tests |
| NFR-R1 | All keys and NOT NULL | Section 2 and 3 | T-01, T-04 |
| NFR-R2 | APPOINTMENT_SLOT, ACCOMMODATION_UNIT | P12, P17 | T-10, T-21 |
| NFR-R3 | Status and history | P05, P09 | T-07, T-08 |
| NFR-R4 | No DELETE grants on business tables | Section 9 | T-50 |
| NFR-R5 | Dates and times | C-05, C-10, C-11, C-13, C-14 | T-16, T-19, T-23, T-36 |
| NFR-S1 | Roles | Section 9.1 | T-47 |
| NFR-S2 | Analyst read-only | Section 9.1 | T-47 |
| NFR-S3, A-05 | V-05, V-06 | Section 8.1 | Masking test |
| NFR-S4 | Application code (none in Stage 4 scope) | Not applicable | Not applicable |
| NFR-S5 | Column set (Section 2) | Section 2 | Column catalogue check |
| NFR-P1 | Dataset | Section 12.2 | Row count check |
| NFR-P2 | Indexes | Section 12.1 | Benchmark Q1 to Q7 |
| NFR-P3 | EXPLAIN | Section 12.3 | Benchmark |
| NFR-C1, NFR-C2 | Engine and charset | Section 2.2 | Catalogue check |
| NFR-U2 | SIGNAL messages | Section 5.4 | Each error test |
| NFR-M1, NFR-M2 | File layout | Section 11.3 | Build check |
| CR-01 | PERMIT_RECORD F15 | P15 | T-29 |
| CR-02 | APPOINTMENT_BOOKING (no student column) | Structure | T-30 |
| CR-03 | F11, F12 (ON UPDATE RESTRICT), P12 | P12 | T-31 to T-34 |
| CR-04 [OPT] | REQUEST_CHECKLIST_ITEM | Procedure (in P09 or a checklist procedure) | T-35 |
| TR-01 | TERM | C-14, P19 | T-36, T-37, T-38 |
| TR-02 | TERM, APPOINTMENT_SLOT | P12 step 11 | T-39 |
| BR-01 | STUDENT.student_no UK | | T-01 |
| BR-03 | SERVICE_REQUEST NOT NULL | | T-04 |
| BR-04 | SERVICE_REQUEST.status | P09 | T-05, T-06 |
| BR-05 | REQUEST_STATUS_HISTORY | P08, P09 | T-07 |
| BR-09 | INSURANCE_POLICY | C-11, P16 | T-16 |
| BR-13 | PERMIT_RECORD | C-10, P15 | T-23 |
| BR-14 | STAFF.is_active | P10, P12 | T-24 |
| BR-14b | Approved additional security rule: acting STAFF must be active for every staff-initiated write | P02–P19; E01; actor STAFF row locked for transaction | T-25, T-79 |
| BR-15 | SERVICE_CATEGORY | P07, F04, F07 | T-26 |
| BR-16 | APPOINTMENT_SLOT, APPOINTMENT_BOOKING | P11, P12 | T-27, T-28 |
| OI-1 | APPOINTMENT_BOOKING.category_id | F11, F12 | T-33, T-34 |
| OI-2 | TERM accountability | Section 2.4 | T-45 |
| OI-3 | STAFF bootstrap | P01, P02 | T-42, T-43, T-44 |
| OI-4 | REQUIRED_ITEM, REQUEST_CHECKLIST_ITEM accountability | Section 2.4 | T-45 |
| OI-6 | First history row | P08 | T-07 |
| OI-7 | Nullable gender, reference_no | Section 2.3 | Catalogue check |
| OI-8 | No record timestamps added | Section 2.3 | Catalogue check |
| OI-9 | is_medical | P12 step 11 | T-11, T-13 |
| AC-04 | APPOINTMENT_SLOT lock | P12 | Section 10.3 |
| AC-07 | Analyst roles | Section 9.1 | T-47 |
| AC-08 | Benchmark | Section 12.3 | Benchmark results |
| AC-09 | Restore | Section 11.3 (`restore_test.sh`) | Restore test |
| AC-10 | This table | | |
| E-1 | AUDIT_LOG entity reference (no FK) | Section 2.3 | Catalogue check |
| E-2 | Status and timestamp pairs | C-04, C-08 | T-49 |
| E-3 | booked_count derived | V-02 | Section 12.3 |
| E-4 | APPOINTMENT_BOOKING.category_id | F11, F12 | T-31, T-33, T-34 |

---

## 15. Stage 4 status and remaining approval checkpoint

- **Design decisions:** all 19 decisions in Section 13 are resolved and recorded as approved.
- **Additional security rule BR-14b:** **Approved by the project owner on 2026-12-03.** Every staff-initiated write procedure P02–P19 must verify that the acting account maps to an existing active STAFF row. The procedure locks that actor row `FOR SHARE` for the duration of the transaction and raises E01 if the actor is missing or inactive. P01 is exempt because it creates the bootstrap administrator before any STAFF actor exists. P20–P23 are read-only reports and are controlled by role grants. BR-14b is an additional security rule approved for this physical design; it is not misrepresented as an original Stage 1 requirement.
- **Implementation status:** MySQL implementation has been created and tested in the project schemas. The populated validation database contains 16 tables, 6 views, 23 stored procedures and 22 triggers. The automated validation report records 32/32 tests passed.
- **Completed evidence:** row-count and integrity validation; accommodation date-range/capacity diagnostic; read-only EXPLAIN/index audit; fresh-install rehearsal; and final package static audit.
- **Remaining limitations:** the former large-scale dataset was not generated; the 200 ms target has not been conclusively demonstrated by controlled SQL-only timing; EXPLAIN-before-and-after comparison is incomplete; actual concurrent-session race testing and effective per-role login testing still require separate evidence. The security audit found grants assigned inconsistently across schemas, so final-schema privileges require reconciliation before claiming full least-privilege compliance.
- **Reporting rule:** distinguish design specifications, implemented database objects, tests actually executed, and tests still outstanding. Do not describe every test in Section 10 as passed merely because the automated 32-test suite passed.
