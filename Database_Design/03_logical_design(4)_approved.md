# 03 Logical Design: International Student Services Management System (ISSM)

**Project stage:** 3 of 6 (Logical Design)
**Status:** Revision 4. **Approved.** The project owner approved Stage 3 – Logical Design on 2026-12-03. OI-1 to OI-9 are approved and applied. This document is the approved logical-design baseline for Stage 4.
**Source of truth:** `docs/01_requirement_analysis.md` (Revision 2, approved) and `docs/02_conceptual_design.md` (Revision 3, approved, with CD-01 to CD-08 accepted).
**Date:** 2026-12-02

---

## 1. Purpose and scope of logical design

This stage converts the approved conceptual model (16 entities, 38 relationships R01 to R38) into a **relational model**: a set of tables, columns, keys, and foreign keys. It also checks the design for normalization and traces every requirement and business rule to a table or column.

**In scope:** logical tables, logical data types, primary, alternate and foreign keys, NULL rules, normalization review, rule mapping, traceability, and the logical ER diagram.

**Out of scope (deferred to Stage 4):** MySQL data types (for example `INT`, `VARCHAR(50)`, `DATETIME`), indexes, stored procedures, triggers, CHECK syntax, storage engine, roles and grants, views, and the stored-counter decision for `booked_count`. No SQL is written in this stage.

**Logical data types used:** `identifier`, `short text`, `long text`, `date`, `time`, `datetime`, `boolean`, `integer`.

**Notation in this document:**
- **PK** primary key, **AK** alternate (candidate) key, **UK** unique, **FK** foreign key.
- **[OPTIONAL]** marks optional-scope tables and columns (Stage 1 priority S items FR-06 and FR-12).
- **[PROPOSED]** marks a design choice not yet signed off. Section 12 records how each OI decision was applied.

---

## 2. Approved conceptual design decisions (CD-01 to CD-08)

| ID | Approved decision | Effect on the logical design |
|---|---|---|
| CD-01 | Every appointment booking is linked to a service request (R05, D-02). | `APPOINTMENT_BOOKING.request_id` is NOT NULL. |
| CD-02 | A slot's category must equal the request's category (D-12, CR-03). | Enforced by composite foreign keys F11 and F12 (OI-1 approved); see Section 6.3. |
| CD-03 | A slot outside all defined terms is allowed (TR-02, R12). | No `term_id` column on slots. Term is derived from `slot_date`. |
| CD-04 | Separate status history tables (D-09). | `REQUEST_STATUS_HISTORY` and `STUDY_STATUS_HISTORY` are separate tables. |
| CD-05 | Checklist kept as optional scope (R14 to R16). | `REQUIRED_ITEM` and `REQUEST_CHECKLIST_ITEM` are marked [OPTIONAL]. |
| CD-06 | Creator and last-editor links are mandatory on the record side for the nine business entities. | Each of the nine tables has NOT NULL `created_by_staff_id` and `last_updated_by_staff_id`. Extended by OI-2 (TERM, approved), OI-3 (STAFF, bootstrap NULL only, approved), and OI-4 (REQUIRED_ITEM, REQUEST_CHECKLIST_ITEM, approved). |
| CD-07 | History rows have a creator link only (D-14). | `REQUEST_STATUS_HISTORY`, `STUDY_STATUS_HISTORY` and `AUDIT_LOG` have an actor column only. |
| CD-08 | Stored `booked_count` is deferred to Stage 4 (D-07). | No `booked_count` column in the logical model. It is derived from active bookings. |

---

## 3. Table list

The approved model has **16 entities**. Each entity becomes one table. No entity was merged, split, or dropped.

### 3.1 Core tables (11)

| # | Table | Source entity | Notes |
|---|---|---|---|
| 1 | STAFF | STAFF | Referenced by all accountability columns. |
| 2 | STUDENT | STUDENT | |
| 3 | SERVICE_CATEGORY | SERVICE_CATEGORY | |
| 4 | SERVICE_REQUEST | SERVICE_REQUEST | Central transactional table. |
| 5 | APPOINTMENT_SLOT | APPOINTMENT_SLOT | |
| 6 | APPOINTMENT_BOOKING | APPOINTMENT_BOOKING | |
| 7 | PERMIT_RECORD | PERMIT_RECORD | |
| 8 | INSURANCE_POLICY | INSURANCE_POLICY | |
| 9 | ACCOMMODATION_UNIT | ACCOMMODATION_UNIT | |
| 10 | ACCOMMODATION_ASSIGNMENT | ACCOMMODATION_ASSIGNMENT | Associative table (STUDENT to UNIT). |
| 11 | AUDIT_LOG | AUDIT_LOG | Append-only. |

### 3.2 Supporting tables (5)

| # | Table | Scope | Source entity |
|---|---|---|---|
| 12 | REQUEST_STATUS_HISTORY | Required | REQUEST_STATUS_HISTORY |
| 13 | TERM | Required | TERM |
| 14 | STUDY_STATUS_HISTORY | **[OPTIONAL]** | STUDY_STATUS_HISTORY |
| 15 | REQUIRED_ITEM | **[OPTIONAL]** | REQUIRED_ITEM |
| 16 | REQUEST_CHECKLIST_ITEM | **[OPTIONAL]** (associative) | REQUEST_CHECKLIST_ITEM |

**Totals:** 16 tables. Without the three optional tables, the model has **13 tables**. The Stage 1 estimate of "roughly 10 to 14 core tables" is met by the required tables (13), and the optional tables take it to 16.

---

## 4. Relational schema

Notation: `table(column PK, column FK→table.column, ...)`. Underlined keys are shown as PK. Accountability columns are shown on each table as `created_by_staff_id` and `last_updated_by_staff_id`. They are omitted from the schema lines below and described in Section 5.3.

```
STAFF(staff_id PK, staff_no AK, full_name, role, department, is_active)
        -- plus created_by / last_updated_by self-FK, NULL only for bootstrap admin (OI-3)

STUDENT(student_id PK, student_no AK, full_name, date_of_birth, nationality,
        gender, passport_no, email, phone, programme, faculty, study_level,
        enrolment_date, expected_end_date, study_status, is_active)
        AK: (passport_no, nationality)              -- BR-02, FR-04

SERVICE_CATEGORY(category_id PK, code AK, name, description,
                 is_appointment_type, is_medical, is_active)

SERVICE_REQUEST(request_id PK, reference_no AK, student_id FK→STUDENT.student_id,
                category_id FK→SERVICE_CATEGORY.category_id,
                assigned_staff_id FK→STAFF.staff_id NULL,
                requested_date, deadline_date NULL, status, note NULL,
                created_at, completed_at NULL)
        AK: (request_id, student_id)               -- target for CR-01
        AK: (request_id, category_id)              -- target for CR-03

APPOINTMENT_SLOT(slot_id PK, category_id FK→SERVICE_CATEGORY.category_id,
                 slot_date, start_time, end_time, clinic_name, capacity)
        AK: (slot_id, category_id)                 -- target for CR-03

APPOINTMENT_BOOKING(booking_id PK,
                    request_id FK→SERVICE_REQUEST.request_id,
                    slot_id FK→APPOINTMENT_SLOT.slot_id,
                    category_id (controlled denormalization, E-4; OI-1 approved),
                    status, booked_at, cancelled_at NULL, cancel_reason NULL,
                    outcome NULL, outcome_date NULL)
        FK (request_id, category_id)→SERVICE_REQUEST(request_id, category_id)   -- CR-03 (F11)
        FK (slot_id, category_id)→APPOINTMENT_SLOT(slot_id, category_id)        -- CR-03 (F12)

PERMIT_RECORD(permit_id PK, student_id FK→STUDENT.student_id,
              request_id FK→SERVICE_REQUEST.request_id NULL,
              permit_type, reference_no, issue_date, expiry_date)
        FK (request_id, student_id)→SERVICE_REQUEST(request_id, student_id)  -- CR-01

INSURANCE_POLICY(policy_id PK, student_id FK→STUDENT.student_id,
                 insurer_name, policy_no, coverage_start, coverage_end)

ACCOMMODATION_UNIT(unit_id PK, building, room_no, bed_count, unit_type)
        AK: (building, room_no)

ACCOMMODATION_ASSIGNMENT(assignment_id PK,
                         student_id FK→STUDENT.student_id,
                         unit_id FK→ACCOMMODATION_UNIT.unit_id,
                         check_in_date, check_out_date NULL)

AUDIT_LOG(audit_id PK, actor_staff_id FK→STAFF.staff_id,
          action, entity_name, entity_id, occurred_at, details NULL)
        (entity_name, entity_id): deliberate reference without FK; see Section 7, exception E-1

REQUEST_STATUS_HISTORY(history_id PK, request_id FK→SERVICE_REQUEST.request_id,
                       changed_by_staff_id FK→STAFF.staff_id,
                       old_status NULL, new_status, changed_at, reason NULL)

TERM(term_id PK, name AK, start_date, end_date)

-- OPTIONAL
STUDY_STATUS_HISTORY(history_id PK, student_id FK→STUDENT.student_id,
                     changed_by_staff_id FK→STAFF.staff_id,
                     old_status NULL, new_status, changed_at, reason NULL)

REQUIRED_ITEM(item_id PK, category_id FK→SERVICE_CATEGORY.category_id,
              item_name, is_active)
        AK: (category_id, item_name)

REQUEST_CHECKLIST_ITEM(request_id PK FK→SERVICE_REQUEST.request_id,
                       item_id PK FK→REQUIRED_ITEM.item_id,
                       is_received, received_date NULL)
```

---

## 5. Data dictionary

Column properties:
- **Null:** NN = NOT NULL, NULL = nullable.
- **Default:** only where justified.
- **Source:** the approved conceptual entity, relationship, or FR/BR that justifies the column.

### 5.1 STAFF

| Column | Meaning | Logical type | Key | Null | Default | Source |
|---|---|---|---|---|---|---|
| staff_id | Internal identifier | identifier | PK | NN | system-generated | D-01 |
| staff_no | Office staff number | short text | AK | NN | | FR-32 |
| full_name | Staff member's name | short text | | NN | | FR-32 |
| role | Project role: admin, officer, coordinator, analyst | short text | | NN | | D-05, FR-32 |
| department | Department name | short text | | NN | | FR-32 |
| is_active | Whether the staff member can act | boolean | | NN | true | FR-32, BR-14 |
| created_by_staff_id | Staff who created the row. NULL only for the bootstrap administrator. | identifier | FK→STAFF.staff_id | NULL (bootstrap only) | | OI-3, FR-33 |
| last_updated_by_staff_id | Staff who made the latest change. NULL only for the bootstrap administrator. | identifier | FK→STAFF.staff_id | NULL (bootstrap only) | | OI-3, FR-33 |

*Note:* creator and last-editor columns added (OI-3 approved). Both are NULL only for the bootstrap administrator row. Every later staff row must have a non-NULL creator (Section 5.18). Stage 4 must enforce this.

### 5.2 STUDENT

| Column | Meaning | Logical type | Key | Null | Default | Source |
|---|---|---|---|---|---|---|
| student_id | Internal identifier | identifier | PK | NN | system-generated | D-01 |
| student_no | University student number | short text | AK | NN | | FR-02, BR-01 |
| full_name | Student's name (Chinese names stored as UTF-8) | short text | | NN | | FR-01 |
| date_of_birth | Date of birth | date | | NN | | FR-01 |
| nationality | Nationality | short text | AK (with passport_no) | NN | | FR-01, BR-02 |
| gender | Gender as recorded | short text | | NULL | | FR-01 |
| passport_no | Passport number | short text | AK (with nationality) | NN | | FR-01, BR-02, FR-04 |
| email | Contact email | short text | | NULL | | FR-01 |
| phone | Contact phone | short text | | NULL | | FR-01 |
| programme | Study programme | short text | | NULL | | FR-02 |
| faculty | Faculty or department | short text | | NULL | | FR-02 |
| study_level | Undergraduate, master, PhD | short text | | NULL | | FR-02 |
| enrolment_date | Date of enrolment | date | | NULL | | FR-02 |
| expected_end_date | Expected end of study | date | | NULL | | FR-02 |
| study_status | Current study status (active, on leave, graduated, withdrawn) | short text | | NN | 'Active' | FR-06, D-10 |
| is_active | Inactive student is kept with history, not deleted | boolean | | NN | true | FR-05, NFR-R4 |
| created_by_staff_id | Staff who created the record | identifier | FK→STAFF | NN | | CD-06, FR-33 |
| last_updated_by_staff_id | Staff who last changed the record | identifier | FK→STAFF | NN | | CD-06, FR-33 |

*Note:* `gender` is nullable (OI-7 approved). FR-01 lists gender as part of the profile, but no requirement makes it mandatory.

### 5.3 Accountability columns (all nine business tables)

These two columns appear in the nine business tables **SERVICE_REQUEST, APPOINTMENT_SLOT, APPOINTMENT_BOOKING, PERMIT_RECORD, INSURANCE_POLICY, ACCOMMODATION_UNIT, ACCOMMODATION_ASSIGNMENT, SERVICE_CATEGORY, STUDENT** (CD-06). By later approval they also appear in **TERM** (OI-2), **STAFF** (OI-3, NULL only for the bootstrap administrator), and **REQUIRED_ITEM** and **REQUEST_CHECKLIST_ITEM** (OI-4). They are shown in each data dictionary, with the same definition:

| Column | Meaning | Logical type | Key | Null | Default | Source |
|---|---|---|---|---|---|---|
| created_by_staff_id | Staff who created the row. Set once, never changed. | identifier | FK→STAFF.staff_id | NN | | CD-06, D-13 |
| last_updated_by_staff_id | Staff who made the latest change. On creation it equals created_by_staff_id. | identifier | FK→STAFF.staff_id | NN | | CD-06, D-13 |

Creation sets both columns to the same staff member. Updates change only `last_updated_by_staff_id`. Changes are also written to AUDIT_LOG. Stage 4 must enforce that `created_by_staff_id` never changes.

### 5.4 SERVICE_CATEGORY

| Column | Meaning | Logical type | Key | Null | Default | Source |
|---|---|---|---|---|---|---|
| category_id | Internal identifier | identifier | PK | NN | system-generated | D-01 |
| code | Short category code | short text | AK | NN | | FR-07 |
| name | Category name | short text | | NN | | FR-07 |
| description | Category description | long text | | NULL | | FR-07 |
| is_appointment_type | Categories that can have appointment slots (medical, permit appointment) | boolean | | NN | false | R04, CR-03 |
| is_medical | Category is a medical service. BR-07 applies only when this is true. | boolean | | NN | false | BR-07, OI-9 |
| is_active | Only active categories can be selected for new requests | boolean | | NN | true | FR-07, BR-15 |
| created_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF | NN | | CD-06 |
| last_updated_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF | NN | | CD-06 |

### 5.5 SERVICE_REQUEST

| Column | Meaning | Logical type | Key | Null | Default | Source |
|---|---|---|---|---|---|---|
| request_id | Internal identifier | identifier | PK; AK with student_id; AK with category_id | NN | system-generated | D-01, CR-01, CR-03 |
| reference_no | Office reference for the request | short text | AK | NN | | FR-20 |
| student_id | Student who made the request | identifier | FK→STUDENT.student_id | NN | | R01, BR-03 |
| category_id | Service category of the request | identifier | FK→SERVICE_CATEGORY.category_id | NN | | R02, BR-03 |
| assigned_staff_id | Responsible staff member (not accountability) | identifier | FK→STAFF.staff_id | NULL | | R19, FR-13 |
| requested_date | Date the student requested the service | date | | NN | | FR-08 |
| deadline_date | Deadline entered by the officer (permits) | date | | NULL | | FR-20 |
| status | One of Submitted, In Progress, Completed, Cancelled, Rejected | short text | | NN | 'Submitted' | FR-09 |
| note | Optional note | long text | | NULL | | FR-08 |
| created_at | When the request was opened | datetime | | NN | system time | FR-08 |
| completed_at | When status became Completed | datetime | | NULL | | FR-09 |
| created_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF | NN | | CD-06 |
| last_updated_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF | NN | | CD-06 |

*Note:* `completed_at` should be NULL unless `status` is Completed. This is a consistency check for Stage 4 (Section 7, exception E-2).

### 5.6 APPOINTMENT_SLOT

| Column | Meaning | Logical type | Key | Null | Default | Source |
|---|---|---|---|---|---|---|
| slot_id | Internal identifier | identifier | PK; AK with category_id | NN | system-generated | D-01, CR-03 |
| category_id | Service category offered by the slot | identifier | FK→SERVICE_CATEGORY.category_id | NN | | R04, CR-03 |
| slot_date | Date of the appointment. Determines the term (R12). | date | | NN | | FR-15, TR-02 |
| start_time | Start time | time | | NN | | FR-15 |
| end_time | End time | time | | NN | | FR-15 |
| clinic_name | External clinic or permit office name (text) | short text | | NN | | FR-15, A-02 |
| capacity | Maximum active bookings | integer | | NN | | FR-15, BR-06 |
| created_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF | NN | | CD-06 |
| last_updated_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF | NN | | CD-06 |

*Not stored:* `booked_count`. It is counted from active bookings (D-07, CD-08).

### 5.7 APPOINTMENT_BOOKING

| Column | Meaning | Logical type | Key | Null | Default | Source |
|---|---|---|---|---|---|---|
| booking_id | Internal identifier | identifier | PK | NN | system-generated | D-01 |
| request_id | Request this booking serves | identifier | FK→SERVICE_REQUEST.request_id | NN | | R05, CD-01 |
| slot_id | Slot used | identifier | FK→APPOINTMENT_SLOT.slot_id | NN | | R06 |
| category_id | Category shared by request and slot. Controlled denormalization (E-4). | identifier | FK (composite F11, F12; see 6.3) | NN | | CR-03, OI-1 |
| status | Active or Cancelled | short text | | NN | 'Active' | FR-17, FR-18 |
| booked_at | When the booking was made | datetime | | NN | system time | FR-16, BR-16 |
| cancelled_at | When the booking was cancelled | datetime | | NULL | | FR-18 |
| cancel_reason | Reason for cancellation | short text | | NULL | | FR-18 |
| outcome | Attended, No-show, or Result received | short text | | NULL | | FR-19 (S) |
| outcome_date | Date of the outcome | date | | NULL | | FR-19 (S) |
| created_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF | NN | | CD-06, R22 |
| last_updated_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF | NN | | CD-06, R23 |

*Student:* there is **no `student_id` column**. The student is reached through `request_id` (CR-02, D-11).
*Note:* `cancelled_at` should be NULL unless `status` is Cancelled (exception E-2).

### 5.8 PERMIT_RECORD

| Column | Meaning | Logical type | Key | Null | Default | Source |
|---|---|---|---|---|---|---|
| permit_id | Internal identifier | identifier | PK | NN | system-generated | D-01 |
| student_id | Student who holds the permit | identifier | FK→STUDENT.student_id | NN | | R07 |
| request_id | Permit request that produced it (optional link) | identifier | FK (composite with student_id) | NULL | | R08, D-03, CR-01 |
| permit_type | Permit type or category | short text | | NN | | FR-22, FR-24 |
| reference_no | Permit reference number | short text | | NULL | | FR-22 |
| issue_date | Issue date | date | | NN | | FR-22, BR-13 |
| expiry_date | Expiry date | date | | NN | | FR-22, BR-13 |
| created_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF | NN | | CD-06, R24 |
| last_updated_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF | NN | | CD-06, R25 |

*Note:* `reference_no` is nullable (OI-7 approved). FR-22 requires document metadata, but no requirement makes the reference number mandatory.

### 5.9 INSURANCE_POLICY

| Column | Meaning | Logical type | Key | Null | Default | Source |
|---|---|---|---|---|---|---|
| policy_id | Internal identifier | identifier | PK | NN | system-generated | D-01 |
| student_id | Insured student | identifier | FK→STUDENT.student_id | NN | | R09 |
| insurer_name | Insurer name | short text | | NN | | FR-25 |
| policy_no | Policy number | short text | | NN | | FR-25 |
| coverage_start | Coverage start date | date | | NN | | FR-25, BR-09 |
| coverage_end | Coverage end date | date | | NN | | FR-25, BR-09 |
| created_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF | NN | | CD-06, R26 |
| last_updated_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF | NN | | CD-06, R27 |

### 5.10 ACCOMMODATION_UNIT

| Column | Meaning | Logical type | Key | Null | Default | Source |
|---|---|---|---|---|---|---|
| unit_id | Internal identifier | identifier | PK | NN | system-generated | D-01 |
| building | Building name | short text | AK (with room_no) | NN | | FR-28 |
| room_no | Room number | short text | AK (with building) | NN | | FR-28 |
| bed_count | Number of beds in the unit | integer | | NN | | FR-28, BR-12 |
| unit_type | Type of accommodation | short text | | NN | | FR-28 |
| created_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF | NN | | CD-06, R28 |
| last_updated_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF | NN | | CD-06, R29 |

### 5.11 ACCOMMODATION_ASSIGNMENT

| Column | Meaning | Logical type | Key | Null | Default | Source |
|---|---|---|---|---|---|---|
| assignment_id | Internal identifier | identifier | PK | NN | system-generated | D-01 |
| student_id | Student occupying the bed | identifier | FK→STUDENT.student_id | NN | | R10 |
| unit_id | Unit occupied | identifier | FK→ACCOMMODATION_UNIT.unit_id | NN | | R11 |
| check_in_date | Start of occupancy | date | | NN | | FR-29 |
| check_out_date | End of occupancy (NULL if open) | date | | NULL | | FR-29, BR-11 |
| created_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF | NN | | CD-06, R30 |
| last_updated_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF | NN | | CD-06, R31 |

### 5.12 AUDIT_LOG

| Column | Meaning | Logical type | Key | Null | Default | Source |
|---|---|---|---|---|---|---|
| audit_id | Internal identifier | identifier | PK | NN | system-generated | D-04 |
| actor_staff_id | Staff who performed the action | identifier | FK→STAFF.staff_id | NN | | R38, FR-35 |
| action | Action name (e.g., create, status change, cancel) | short text | | NN | | FR-35 |
| entity_name | Name of the table changed | short text | | NN | | FR-35 |
| entity_id | Identifier of the row changed | identifier | | NN | | FR-35 (see E-1) |
| occurred_at | When the action happened | datetime | | NN | system time | FR-33, FR-35 |
| details | Short description of the change | long text | | NULL | | FR-35 |

*Append-only:* no update or delete is allowed (D-14). No last-editor column.

### 5.13 REQUEST_STATUS_HISTORY

| Column | Meaning | Logical type | Key | Null | Default | Source |
|---|---|---|---|---|---|---|
| history_id | Internal identifier | identifier | PK | NN | system-generated | D-01 |
| request_id | Request whose status changed | identifier | FK→SERVICE_REQUEST.request_id | NN | | R03, BR-05 |
| changed_by_staff_id | Staff who made the change (creator of the row) | identifier | FK→STAFF.staff_id | NN | | R36, D-14 |
| old_status | Previous status (NULL for the first row) | short text | | NULL | | FR-10 |
| new_status | New status | short text | | NN | | FR-10 |
| changed_at | When the change happened | datetime | | NN | system time | FR-10 |
| reason | Reason for the change | long text | | NULL | | FR-10 |

*Append-only:* no last-editor column (D-14). The first row (old_status NULL, new_status Submitted) is created in the same transaction as the request (R03).

### 5.14 TERM

| Column | Meaning | Logical type | Key | Null | Default | Source |
|---|---|---|---|---|---|---|
| term_id | Internal identifier | identifier | PK | NN | system-generated | D-06 |
| name | Term name | short text | AK | NN | | A-04 |
| start_date | First day of term | date | | NN | | A-04, TR-01 |
| end_date | Last day of term | date | | NN | | A-04, TR-01 |
| created_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF.staff_id | NN | | OI-2, FR-33 |
| last_updated_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF.staff_id | NN | | OI-2, FR-33 |

*Note:* TERM accountability columns added (OI-2 approved). FR-33 requires them. TERM has no separate relationship number; its links are FK F31.

### 5.15 STUDY_STATUS_HISTORY [OPTIONAL]

| Column | Meaning | Logical type | Key | Null | Default | Source |
|---|---|---|---|---|---|---|
| history_id | Internal identifier | identifier | PK | NN | system-generated | D-10 |
| student_id | Student whose status changed | identifier | FK→STUDENT.student_id | NN | | R13 |
| changed_by_staff_id | Staff who changed the status (creator of the row) | identifier | FK→STAFF.staff_id | NN | | R37, D-14 |
| old_status | Previous status | short text | | NULL | | FR-06 |
| new_status | New status | short text | | NN | | FR-06 |
| changed_at | When the change happened | datetime | | NN | system time | FR-06 |
| reason | Reason for the change | long text | | NULL | | FR-06 |

### 5.16 REQUIRED_ITEM [OPTIONAL]

| Column | Meaning | Logical type | Key | Null | Default | Source |
|---|---|---|---|---|---|---|
| item_id | Internal identifier | identifier | PK | NN | system-generated | D-01 |
| category_id | Category that requires the item | identifier | FK→SERVICE_CATEGORY.category_id; AK with item_name | NN | | R14, FR-12 |
| item_name | Item name (e.g., passport copy) | short text | AK | NN | | FR-12 |
| is_active | Whether the item is currently required | boolean | | NN | true | FR-12 |
| created_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF.staff_id | NN | | OI-4, FR-33 |
| last_updated_by_staff_id | (accountability, see 5.3) | identifier | FK→STAFF.staff_id | NN | | OI-4, FR-33 |

### 5.17 REQUEST_CHECKLIST_ITEM [OPTIONAL]

| Column | Meaning | Logical type | Key | Null | Default | Source |
|---|---|---|---|---|---|---|
| request_id | Request | identifier | PK, FK→SERVICE_REQUEST.request_id | NN | | R15 |
| item_id | Required item | identifier | PK, FK→REQUIRED_ITEM.item_id | NN | | R16 |
| is_received | Whether the item has been received | boolean | | NN | false | FR-12 |
| received_date | Date the item was received | date | | NULL | | FR-12 |
| created_by_staff_id | Staff who attached the item to the request. Set once. | identifier | FK→STAFF.staff_id | NN | | OI-4, FR-33 |
| last_updated_by_staff_id | Staff who last changed `is_received` or `received_date`. | identifier | FK→STAFF.staff_id | NN | | OI-4, FR-33 |

*Note:* creator and last-editor columns added (OI-4 approved). `received_by_staff_id` is not added. It is a separate business fact and remains open (Section 5.18).

---

### 5.18 Accountability columns: definitions and open cases

| Column | Meaning | Where it appears | Status |
|---|---|---|---|
| `created_by_staff_id` | Staff who created the row. Never changes. | Nine business tables | Approved (CD-06) |
| `last_updated_by_staff_id` | Staff who made the latest change. Equal to `created_by_staff_id` at creation. | Nine business tables | Approved (CD-06) |
| `changed_by_staff_id` | Staff who made a status change. The history row is that change, so only a creator link applies. | REQUEST_STATUS_HISTORY; STUDY_STATUS_HISTORY [OPTIONAL] | Approved (R36, R37, D-14) |
| `actor_staff_id` | Staff who performed the logged action. | AUDIT_LOG | Approved (R38, D-14) |
| `received_by_staff_id` | Officer who recorded that a checklist item was received. A business fact about receipt, not an accountability column. | REQUEST_CHECKLIST_ITEM [OPTIONAL] | **Proposed (OI-4).** Not in the approved model. Useful only if the team wants to report who confirmed receipt, which is separate from who created or last changed the row. |

**Checklist rows and FR-33 (OI-4 approved, option a)**
FR-33 requires every create, update, or status change to record the staff member who performed it. Checklist rows are created and changed, so the accountability columns are applied:
- **REQUIRED_ITEM** gets `created_by_staff_id` and `last_updated_by_staff_id`.
- **REQUEST_CHECKLIST_ITEM** gets `created_by_staff_id` (who attached the item) and `last_updated_by_staff_id` (who last changed `is_received` or `received_date`).
- `received_by_staff_id` is **not** added. It is a separate business fact about receipt, not a substitute for these columns.

**TERM (OI-2 approved):** TERM gets the same two accountability columns (FR-33).

**Bootstrap administrator exception (OI-3 approved)**
The first administrator must exist before any other staff member can be created, so no other staff member can be its creator. Under OI-3:
1. STAFF has `created_by_staff_id` and `last_updated_by_staff_id` (self-referencing FKs, F32);
2. both columns are NULL only for the bootstrap administrator row;
3. every later staff row must have a non-NULL creator. Stage 4 must enforce this (for example, a CHECK or a procedure that is the only way to create staff).

This is the one documented exception to NOT NULL accountability.

---

## 6. Keys and foreign-key mapping

### 6.1 Primary keys and alternate keys

| Table | Primary key | Alternate / unique keys |
|---|---|---|
| STAFF | staff_id | staff_no |
| STUDENT | student_id | student_no; (passport_no, nationality) |
| SERVICE_CATEGORY | category_id | code |
| SERVICE_REQUEST | request_id | reference_no; (request_id, student_id) for CR-01; (request_id, category_id) for CR-03 |
| APPOINTMENT_SLOT | slot_id | (slot_id, category_id) for CR-03 |
| APPOINTMENT_BOOKING | booking_id | none |
| PERMIT_RECORD | permit_id | none |
| INSURANCE_POLICY | policy_id | none |
| ACCOMMODATION_UNIT | unit_id | (building, room_no) |
| ACCOMMODATION_ASSIGNMENT | assignment_id | none |
| AUDIT_LOG | audit_id | none |
| REQUEST_STATUS_HISTORY | history_id | none |
| TERM | term_id | name |
| STUDY_STATUS_HISTORY [OPTIONAL] | history_id | none |
| REQUIRED_ITEM [OPTIONAL] | item_id | (category_id, item_name) |
| REQUEST_CHECKLIST_ITEM [OPTIONAL] | (request_id, item_id) composite | none |

The composite alternate keys in SERVICE_REQUEST and APPOINTMENT_SLOT exist only so that CR-01 and CR-03 can be enforced by foreign keys. `request_id` is already unique, so these keys do not weaken the design.

### 6.2 Foreign-key mapping

| # | Child table (column) | Parent table (column) | Relationship | Null | On-delete rule (proposed, Stage 4) |
|---|---|---|---|---|---|
| F01 | STUDENT (created_by, last_updated_by) | STAFF | R34, R35 | NN | RESTRICT |
| F02 | SERVICE_CATEGORY (created_by, last_updated_by) | STAFF | R32, R33 | NN | RESTRICT |
| F03 | SERVICE_REQUEST.student_id | STUDENT.student_id | R01 | NN | RESTRICT |
| F04 | SERVICE_REQUEST.category_id | SERVICE_CATEGORY.category_id | R02 | NN | RESTRICT (BR-15) |
| F05 | SERVICE_REQUEST.assigned_staff_id | STAFF.staff_id | R19 | NULL | SET NULL |
| F06 | SERVICE_REQUEST (created_by, last_updated_by) | STAFF | R17, R18 | NN | RESTRICT |
| F07 | APPOINTMENT_SLOT.category_id | SERVICE_CATEGORY.category_id | R04 | NN | RESTRICT |
| F08 | APPOINTMENT_SLOT (created_by, last_updated_by) | STAFF | R20, R21 | NN | RESTRICT |
| F09 | APPOINTMENT_BOOKING.request_id | SERVICE_REQUEST.request_id | R05 | NN | RESTRICT |
| F10 | APPOINTMENT_BOOKING.slot_id | APPOINTMENT_SLOT.slot_id | R06 | NN | RESTRICT |
| F11 | APPOINTMENT_BOOKING (request_id, category_id) | SERVICE_REQUEST (request_id, category_id) | CR-03 | NN | RESTRICT |
| F12 | APPOINTMENT_BOOKING (slot_id, category_id) | APPOINTMENT_SLOT (slot_id, category_id) | CR-03 | NN | RESTRICT |
| F13 | APPOINTMENT_BOOKING (created_by, last_updated_by) | STAFF | R22, R23 | NN | RESTRICT |
| F14 | PERMIT_RECORD.student_id | STUDENT.student_id | R07 | NN | RESTRICT |
| F15 | PERMIT_RECORD (request_id, student_id) | SERVICE_REQUEST (request_id, student_id) | R08, CR-01 | NULL | RESTRICT |
| F16 | PERMIT_RECORD (created_by, last_updated_by) | STAFF | R24, R25 | NN | RESTRICT |
| F17 | INSURANCE_POLICY.student_id | STUDENT.student_id | R09 | NN | RESTRICT |
| F18 | INSURANCE_POLICY (created_by, last_updated_by) | STAFF | R26, R27 | NN | RESTRICT |
| F19 | ACCOMMODATION_UNIT (created_by, last_updated_by) | STAFF | R28, R29 | NN | RESTRICT |
| F20 | ACCOMMODATION_ASSIGNMENT.student_id | STUDENT.student_id | R10 | NN | RESTRICT |
| F21 | ACCOMMODATION_ASSIGNMENT.unit_id | ACCOMMODATION_UNIT.unit_id | R11 | NN | RESTRICT |
| F22 | ACCOMMODATION_ASSIGNMENT (created_by, last_updated_by) | STAFF | R30, R31 | NN | RESTRICT |
| F23 | AUDIT_LOG.actor_staff_id | STAFF.staff_id | R38 | NN | RESTRICT |
| F24 | REQUEST_STATUS_HISTORY.request_id | SERVICE_REQUEST.request_id | R03 | NN | RESTRICT |
| F25 | REQUEST_STATUS_HISTORY.changed_by_staff_id | STAFF.staff_id | R36 | NN | RESTRICT |
| F26 | STUDY_STATUS_HISTORY.student_id [OPTIONAL] | STUDENT.student_id | R13 | NN | RESTRICT |
| F27 | STUDY_STATUS_HISTORY.changed_by_staff_id [OPTIONAL] | STAFF.staff_id | R37 | NN | RESTRICT |
| F28 | REQUIRED_ITEM.category_id [OPTIONAL] | SERVICE_CATEGORY.category_id | R14 | NN | RESTRICT |
| F29 | REQUEST_CHECKLIST_ITEM.request_id [OPTIONAL] | SERVICE_REQUEST.request_id | R15 | NN | CASCADE (proposed) |
| F30 | REQUEST_CHECKLIST_ITEM.item_id [OPTIONAL] | REQUIRED_ITEM.item_id | R16 | NN | RESTRICT |
| F31 | TERM (created_by, last_updated_by) | STAFF | — | NN | RESTRICT |
| F32 | STAFF (created_by, last_updated_by) | STAFF | — | NULL (bootstrap only) | RESTRICT |
| F33 | REQUIRED_ITEM (created_by, last_updated_by) [OPTIONAL] | STAFF | — | NN | RESTRICT |
| F34 | REQUEST_CHECKLIST_ITEM (created_by, last_updated_by) [OPTIONAL] | STAFF | — | NN | RESTRICT |

**Counting foreign keys.** There are **34 mapping entries** (F01 to F34). Mapping entries are not the same as foreign-key constraints:
- 13 entries (F01, F02, F06, F08, F13, F16, F18, F19, F22, F31, F32, F33, F34) each describe **two** single-column constraints (created_by and last_updated_by): 26 constraints.
- 18 entries describe **one** single-column constraint each: 18 constraints.
- 3 entries (F11, F12, F15) each describe **one composite** constraint over two columns: 3 constraints.

Total: **47 foreign-key constraints** (44 single-column, 3 composite). Check: 13 × 2 + 18 × 1 + 3 = 47, and 13 + 18 + 3 = 34 entries.

F15 is nullable. Under MATCH SIMPLE (MySQL's default), the check is skipped when `request_id` is NULL, which is the required behaviour for R08.

F32 (STAFF self-referencing) has both columns NULL only for the bootstrap administrator row; every later staff row must have a non-NULL creator. Stage 4 must enforce this.

**Delete rules:** no physical delete is planned for business records (NFR-R4). The rules above are proposals for Stage 4 and only matter if a delete is ever attempted.

### 6.3 Enforcement of CR-03: slot category equals request category

A plain foreign key cannot compare two other tables' columns. The design uses composite keys:

- `SERVICE_REQUEST` has the candidate key `(request_id, category_id)`.
- `APPOINTMENT_SLOT` has the candidate key `(slot_id, category_id)`.
- `APPOINTMENT_BOOKING` carries `category_id` and has two composite foreign keys (F11, F12). If the request's category and the slot's category differ, one of the two composite keys cannot match, and the insert fails.

This adds one redundant column, `category_id`, to `APPOINTMENT_BOOKING`. The redundancy is deliberate: it is the only way to enforce CR-03 without a trigger. It does **not** add a student link, so CR-02 is preserved. It also breaks 3NF for that one table; the trade-off is explained in Section 7.5. This controlled denormalization was approved under OI-1 and is retained for CR-03 (E-4).

The check that the category is an appointment type (`is_appointment_type` = true) cannot be expressed as a foreign key. It is enforced in the booking procedure or a trigger (Stage 4).

---

## 7. Normalization review

### 7.1 First normal form (1NF)
Every table has a primary key. Every column holds one atomic value: there are no repeating groups, lists, or multi-valued fields. Multi-valued facts are modelled as rows: a student's accommodation over time is one row per assignment; a request's checklist items are one row per item (optional); a booking is one row per request-slot use. The student is reached through the request.

**Result:** all 16 tables are in 1NF.

### 7.2 Second normal form (2NF)
2NF requires every non-key column to depend on the whole primary key. This matters only for tables with composite keys:

| Table | Composite key | Non-key columns | Check |
|---|---|---|---|
| REQUEST_CHECKLIST_ITEM [OPTIONAL] | (request_id, item_id) | is_received, received_date | Both describe the specific request-item pair. Neither depends on only one part. |
| ACCOMMODATION_UNIT | AK (building, room_no), with unit_id as the surrogate key | bed_count, unit_type | Both describe the room. They depend on the whole key (the room), not part of it. |
| REQUIRED_ITEM [OPTIONAL] | AK (category_id, item_name) | is_active | Depends on the item, which the composite key identifies. |

All other tables use a single-column surrogate key, so 2NF holds automatically.

**Result:** all tables are in 2NF.

### 7.3 Third normal form (3NF)
3NF requires that no non-key column depends on another non-key column. Checks for the main risks:

| Potential dependency | Analysis | Result |
|---|---|---|
| `SERVICE_REQUEST.category_id` determines the category name and appointment flag | Those facts are stored once in SERVICE_CATEGORY, not copied into requests. | No transitive dependency. |
| `APPOINTMENT_BOOKING` student | The student is not stored on the booking. It is reached through `request_id` (CR-02, D-11). | No transitive dependency. Storing `student_id` would have created one. |
| `APPOINTMENT_SLOT.slot_date` determines the term | Term is derived by date range. It is not stored on the slot, and no `term_id` column exists (TR-02). | No transitive dependency. |
| `ACCOMMODATION_UNIT`: building and room determine bed count | Bed count depends on the room, which is the unit key. | No transitive dependency. |
| `STUDENT.study_status` and `STUDY_STATUS_HISTORY` | The current status is stored once on STUDENT. History rows are separate facts. | No redundancy beyond the approved design. |
| Accountability columns (`created_by`, `last_updated_by`) | They depend on the row, and the staff member's name is stored once on STAFF. | No transitive dependency. |
| `clinic_name` on APPOINTMENT_SLOT | Depends on the slot, since the clinic is where that slot is held. | No transitive dependency. |
| `APPOINTMENT_BOOKING.category_id` (OI-1 only) | Dependencies: `booking_id` → `request_id`, and `request_id` → `category_id` (through SERVICE_REQUEST). So `category_id` depends on `request_id`, a non-key column. This is a transitive dependency. | **3NF violation, kept on purpose (E-4).** See Section 7.5. |

**Result:** all tables are in 3NF, except APPOINTMENT_BOOKING if `category_id` is retained (OI-1, E-4). Without that column, all tables are in 3NF.

### 7.4 Deliberate exceptions and redundancies

| ID | Exception | Reason | Control |
|---|---|---|---|
| **E-1** | AUDIT_LOG stores `entity_name` and `entity_id` as a generic reference to any table, with no foreign key. | A single audit table must describe changes to many different tables. A foreign key can only point to one table. | Only the application procedures write audit rows. The table is append-only. The report must state that this reference is not checked by MySQL. |
| **E-2** | Status and timestamp pairs: `SERVICE_REQUEST.status` with `completed_at`, and `APPOINTMENT_BOOKING.status` with `cancelled_at`. | Both hold related facts, so the timestamp is partly redundant with the status. | Consistency CHECK in Stage 4: `completed_at` is NULL unless status is Completed; `cancelled_at` is NULL unless status is Cancelled. Not a functional-dependency violation: neither timestamp is determined by `status` alone. The rule is a conditional CHECK. |
| **E-3** | `booked_count` is not stored. | It is derived. Storing it would duplicate data. | Derived from active bookings (CD-08). |
| **E-4** | `APPOINTMENT_BOOKING.category_id` (retained under approved OI-1). **A 3NF violation, kept on purpose.** | It repeats the category already determined by `request_id` (and by `slot_id`). It is needed so that CR-03 can be enforced by foreign keys. | Forced equal to both parents by composite foreign keys F11 and F12. Full analysis in Section 7.5. |

**Overall:** the design is in **3NF except for one deliberate, controlled denormalization**: E-4, `APPOINTMENT_BOOKING.category_id`. That table is in 2NF but not 3NF. E-1 to E-3 are documented exceptions, but they do not break 3NF. Section 7.5 explains E-4.

### 7.5 Controlled denormalization: APPOINTMENT_BOOKING.category_id (E-4)

**Functional dependencies involved**
- `booking_id` determines `request_id` and `slot_id` (the booking's own links).
- `request_id` determines `category_id` (in SERVICE_REQUEST).
- `slot_id` determines `category_id` (in APPOINTMENT_SLOT).

If `category_id` is stored on APPOINTMENT_BOOKING, it depends on `request_id`, a non-key column, through a transitive dependency. The table is therefore **not in 3NF** while the column is present.

**Why it is kept (approved OI-1 decision)**
CR-03 requires a booking's slot category to equal its request's category. A plain foreign key compares a child column with a single parent key, so it cannot compare two different parents. Carrying `category_id` on the booking lets two composite foreign keys do the comparison:
- F11 `(request_id, category_id)` → SERVICE_REQUEST
- F12 `(slot_id, category_id)` → APPOINTMENT_SLOT

An insert whose two parents disagree on category fails, with no trigger or procedure needed.

**Trade-offs**

| Cost | Control |
|---|---|
| The category is stored in three tables, so one copy could go stale. | The booking's category is set only from the request at creation and is never edited directly. |
| A change to a request's category after bookings exist would leave the booking's copy wrong. | Proposed for Stage 4 to confirm: `SERVICE_REQUEST.category_id` may not change while bookings reference it. F11 with ON UPDATE RESTRICT would refuse such a change. |
| The database, not the application, must keep the copies consistent. | F11 and F12 enforce this, so no application code is required. |

**OI-1 resolution:** OI-1 is approved. `category_id` remains on APPOINTMENT_BOOKING, and F11/F12 enforce consistency with both parent categories. The rejection scenario is no longer applicable.

---

## 8. Business rule mapping (BR-01 to BR-16, FR-24)

| Rule | Logical location | Mechanism (Stage 4) |
|---|---|---|
| BR-01 Student number unique | STUDENT.student_no (AK) | Unique key |
| BR-02 Passport + nationality identify a person | STUDENT (passport_no, nationality) (AK) | Unique key |
| BR-03 Request has exactly one student and one category | SERVICE_REQUEST.student_id, category_id | NOT NULL foreign keys F03, F04 |
| BR-04 Allowed status transitions | SERVICE_REQUEST.status | Procedure checks transition table; CHECK on allowed values |
| BR-05 Every status change creates a history row | REQUEST_STATUS_HISTORY | Status change and history insert in one transaction (NFR-R3) |
| BR-06 Bookings do not exceed capacity | APPOINTMENT_SLOT.capacity; APPOINTMENT_BOOKING.slot_id, status | Booking procedure locks the slot row and counts active bookings (D-07, CD-08) |
| BR-07 One active medical booking per student per term, applying only to slots inside a TERM (CD-03) | Student: APPOINTMENT_BOOKING → SERVICE_REQUEST.student_id. Term: the TERM row with start_date ≤ slot_date ≤ end_date. Medical category: OI-9. | Booking procedure: if a TERM covers the slot date, refuse the booking when the student already has another active medical booking in that term. If no TERM covers the slot date, BR-07 is not checked (TR-02). Stage 4 must test both branches. |
| BR-08 Cannot complete with missing required items [OPTIONAL] | REQUEST_CHECKLIST_ITEM.is_received, SERVICE_REQUEST.status | Procedure check before setting Completed |
| BR-09 Insurance end after start | INSURANCE_POLICY.coverage_start, coverage_end | CHECK |
| BR-10 No overlapping active insurance per student | INSURANCE_POLICY.student_id, coverage dates | Procedure or trigger checking date overlap |
| BR-11 Check-out after check-in, if present | ACCOMMODATION_ASSIGNMENT.check_in_date, check_out_date | CHECK (NULL allowed) |
| BR-12 Beds not exceeded per date | ACCOMMODATION_UNIT.bed_count; ACCOMMODATION_ASSIGNMENT dates | Procedure counting overlapping assignments per date |
| BR-13 Permit expiry after issue | PERMIT_RECORD.issue_date, expiry_date | CHECK |
| BR-14 Inactive staff cannot be assigned work | Approved rule, applied to **assignment**: STAFF.is_active is checked when SERVICE_REQUEST.assigned_staff_id is set (R19, FR-13). APPOINTMENT_BOOKING.created_by_staff_id and last_updated_by_staff_id are **not** assignment fields; they record who acted, and are covered by BR-14b below. | Procedure check on assignment |
| BR-14b **[PROPOSED, not in Stage 1 requirements]** Staff performing an action must be active | Proposal: an inactive staff member cannot create or change a business row, so the acting-staff columns (created_by, last_updated_by, changed_by, actor) must refer to an active staff member at the time of the action. This goes beyond the approved text of BR-14 and needs your approval. | Procedure check against STAFF.is_active, Stage 4 |
| BR-15 Categories in use cannot be deleted | SERVICE_CATEGORY.is_active; F04, F07 RESTRICT | RESTRICT foreign keys; deactivate instead of delete |
| BR-16 No backdated new bookings | APPOINTMENT_BOOKING.booked_at; APPOINTMENT_SLOT.slot_date | Booking procedure rejects a slot whose slot_date is before the current date (A-07). Stage 1 Revision 2 specifies a procedure or trigger. |
| FR-24 No overlapping active permits of the same type | PERMIT_RECORD.student_id, permit_type, issue_date, expiry_date | Procedure or trigger checking date overlap |

---

## 9. Integrity constraint mapping (CR-01 to CR-04, TR-01 to TR-02)

| Rule | Logical mechanism | Status |
|---|---|---|
| **CR-01** Linked permit and request have the same student | Composite foreign key F15: PERMIT_RECORD (request_id, student_id) → SERVICE_REQUEST (request_id, student_id). Skipped when request_id is NULL. | Enforced by a foreign key. No procedure needed. |
| **CR-02** Booking student is the request's student | No `student_id` on APPOINTMENT_BOOKING. Student is reached through F09 and F03. | Enforced structurally. |
| **CR-03** Slot category equals request category, and is an appointment type | Composite foreign keys F11 and F12 enforce equal category (OI-1 approved). The `is_appointment_type` check is enforced by booking procedure or trigger. | Partly enforced by foreign keys; type check in procedure. OI-1 approved. |
| **CR-04** Checklist item's category matches the request's category | `REQUEST_CHECKLIST_ITEM` joins `REQUIRED_ITEM` to get `category_id`; compare with `SERVICE_REQUEST.category_id` via a procedure check at insert/update of checklist rows (since FK cannot cross the associative table). | Enforced by procedure. OI-5 approved. |
| **TR-01** Term ranges do not overlap; start on or before end | `start_date <= end_date` is a CHECK. Non-overlap across rows is enforced by the term-creation procedure. | Partly CHECK; non-overlap in procedure. |
| **TR-02** Slot date maps to at most one term | No term column on slots (CD-03). The term is found by date range in the booking procedure. Because TR-01 guarantees no overlap, at most one term matches. | Enforced by procedure, using TR-01. |

---

## 10. Requirement traceability matrix

| Requirement | Tables and columns |
|---|---|
| FR-01 student profile | STUDENT (full_name, date_of_birth, nationality, gender, passport_no, email, phone) |
| FR-02 study information | STUDENT (student_no, programme, faculty, study_level, enrolment_date, expected_end_date) |
| FR-03 register and search students | STUDENT (student_no, full_name, nationality, programme) |
| FR-04 no duplicate passport + nationality | STUDENT AK (passport_no, nationality) |
| FR-05 inactive student kept | STUDENT.is_active |
| FR-06 study status and history [OPTIONAL] | STUDENT.study_status; STUDY_STATUS_HISTORY |
| FR-07 service categories | SERVICE_CATEGORY (code, name, description, is_active, is_appointment_type) |
| FR-08 open a request | SERVICE_REQUEST (student_id, category_id, requested_date, note) |
| FR-09 status set | SERVICE_REQUEST.status |
| FR-10 status history | REQUEST_STATUS_HISTORY (old_status, new_status, changed_by_staff_id, changed_at, reason) |
| FR-11 not complete with missing items | SERVICE_REQUEST.status; REQUEST_CHECKLIST_ITEM.is_received (BR-08) [OPTIONAL] |
| FR-12 checklist [OPTIONAL] | REQUIRED_ITEM; REQUEST_CHECKLIST_ITEM |
| FR-13 assign to responsible staff | SERVICE_REQUEST.assigned_staff_id |
| FR-14 overdue list | SERVICE_REQUEST.deadline_date, requested_date, status (query) |
| FR-15 appointment slots | APPOINTMENT_SLOT (slot_date, start_time, end_time, clinic_name, capacity) |
| FR-16 booking within capacity | APPOINTMENT_BOOKING (slot_id, status); APPOINTMENT_SLOT.capacity (BR-06) |
| FR-17 one active medical booking per term | APPOINTMENT_BOOKING, SERVICE_REQUEST.student_id, TERM (BR-07; applies only to slots inside a TERM, CD-03) |
| FR-18 cancel booking | APPOINTMENT_BOOKING (status, cancelled_at, cancel_reason) |
| FR-19 outcome [OPTIONAL in priority] | APPOINTMENT_BOOKING (outcome, outcome_date) |
| FR-20 permit service request | SERVICE_REQUEST (reference_no, deadline_date) with category of permit type |
| FR-21 permit appointments | APPOINTMENT_SLOT, APPOINTMENT_BOOKING (same rules as FR-15, FR-16) |
| FR-22 permit metadata | PERMIT_RECORD (permit_type, reference_no, issue_date, expiry_date, created_by_staff_id) |
| FR-23 permits expiring soon | PERMIT_RECORD.expiry_date (query) |
| FR-24 no overlapping permits | PERMIT_RECORD (student_id, permit_type, dates) (Section 8) |
| FR-25 insurance policy | INSURANCE_POLICY (insurer_name, policy_no, coverage_start, coverage_end) |
| FR-26 no overlapping insurance | INSURANCE_POLICY (student_id, dates) (BR-10) |
| FR-27 insurance expiring or missing | INSURANCE_POLICY (query over STUDENT) |
| FR-28 accommodation units | ACCOMMODATION_UNIT (building, room_no, bed_count, unit_type) |
| FR-29 accommodation assignment | ACCOMMODATION_ASSIGNMENT (student_id, unit_id, check_in_date, check_out_date) |
| FR-30 beds available | ACCOMMODATION_UNIT.bed_count; ACCOMMODATION_ASSIGNMENT dates (BR-12) |
| FR-31 occupancy per building | ACCOMMODATION_UNIT, ACCOMMODATION_ASSIGNMENT (query) |
| FR-32 staff records | STAFF (staff_no, full_name, role, department, is_active) |
| FR-33 record who did each change | created_by_staff_id, last_updated_by_staff_id (nine tables); changed_by_staff_id; actor_staff_id; AUDIT_LOG |
| FR-34 MySQL role per staff role | STAFF.role (mapping is a Stage 4 grant design; not a table) |
| FR-35 audit table [priority C] | AUDIT_LOG |
| FR-36 at least 8 reports | Queries over the tables above (designed in Stage 4 as views and queries) |
| FR-37 at least 2 views | Views are a Stage 4 object; the logical tables above are their sources |

---

## 11. Optional-scope tables and columns

| Optional item | Tables | Columns | Dependencies that can be removed with it |
|---|---|---|---|
| Study status history (FR-06, R13, R37) | STUDY_STATUS_HISTORY | STUDENT.study_status can stay as a required column | F26, F27 |
| Checklist (FR-12, R14 to R16, BR-08) | REQUIRED_ITEM, REQUEST_CHECKLIST_ITEM | None | F28, F29, F30; BR-08 check in the completion procedure |
| Outcome recording (FR-19, priority S) | Not optional scope under Stage 2 (only FR-06 and FR-12 are). Listed for information only | outcome, outcome_date on APPOINTMENT_BOOKING | Nothing else depends on them |

**If all optional items are removed:** the model has **13 tables**, and the completion procedure no longer checks BR-08. STUDENT.study_status remains as a plain attribute.

---

## 12. Open technical and design decisions

### 12.1 Approved decisions (OI-1 to OI-9)

| ID | Question | Recommendation |
|---|---|---|
| **OI-1** | CR-03 requires `category_id` on APPOINTMENT_BOOKING, enforced by composite foreign keys F11 and F12. This is a controlled denormalization (E-4, Section 7.5) and breaks 3NF for this one table. | **Approved.** Retain the controlled denormalization. Stage 4 uses F11 and F12 with update restrictions so category changes cannot invalidate existing bookings. |
| **OI-2** | TERM is not one of the nine business tables in CD-06, so it has no accountability columns. FR-33 says every create or update must record the staff member, which may include TERM. Add creator and last-editor columns to TERM? | **Approved.** TERM receives `created_by_staff_id` and `last_updated_by_staff_id` (see Section 5.14). |
| **OI-3** | STAFF has no accountability columns in the approved model (CD-06 lists nine other tables), but FR-33 could apply to staff records. Proposal: add `created_by_staff_id` and `last_updated_by_staff_id` to STAFF, NULL only for the bootstrap administrator (Section 5.18). This was a proposed extension to the approved conceptual model; it is applied under the approved OI-3 decision. | **Approved.** STAFF receives `created_by_staff_id` and `last_updated_by_staff_id` as self-referencing FKs (F32), NULL only for the bootstrap administrator row. Every later staff row must have a non-NULL creator. Stage 4 must enforce this. |
| **OI-4** | REQUIRED_ITEM and REQUEST_CHECKLIST_ITEM have no accountability columns in the approved model (CD-06). FR-33 appears to apply to them. Decide (a) whether FR-33 applies to checklist rows (Section 5.18), and (b) if so, which columns to add. Separately, decide whether `received_by_staff_id` is wanted. It is not a substitute for creator and last-editor columns. | **Approved.** Both tables receive `created_by_staff_id` and `last_updated_by_staff_id`. `received_by_staff_id` is **not** added; it remains a separate business fact about receipt, not an accountability column (see Section 5.18). |
| **OI-5** | A checklist item should belong to the same category as the request it is tracked against. This rule is not in the approved constraints. Add it as CR-04, or leave it unenforced? | **Approved.** Add as CR-04 (see Section 9). Enforced by a procedure check because a foreign key cannot cross the associative table. |
| **OI-6** | REQUEST_STATUS_HISTORY must have at least one row per request (R03). A foreign key cannot enforce "at least one". | **Approved.** The first row is inserted in the same transaction as the request. |
| **OI-7** | `STUDENT.gender` and `PERMIT_RECORD.reference_no` were NOT NULL in the earlier draft, by my choice and not by requirement. | **Approved.** Both fields remain nullable. |
| **OI-8** | Record timestamps (created_at, updated_at) are not in the conceptual model for most tables. The audit log holds times for changes. Add `created_at` and `last_updated_at` to all nine business tables? | **Approved.** Do not add the extra timestamps to business tables; use AUDIT_LOG for change times. |
| **OI-9** | BR-07 applies only to medical check-up bookings, but no logical column identifies a category as medical. | **Approved.** Add boolean `SERVICE_CATEGORY.is_medical`; BR-07 applies only when it is TRUE. |

### 12.2 Deferred to Stage 4 (physical design)

| Item | Note |
|---|---|
| Stored `booked_count` (CD-08, D-07) | Decide with measurements, after the booking procedure exists. |
| MySQL data types for each logical type | `identifier`, `short text`, `long text`, `date`, `time`, `datetime`, `boolean`, `integer` map to MySQL types. |
| Indexes | Candidate indexes will come from the traceability queries (FR-14, FR-17, FR-23, FR-27, FR-31, FR-36). |
| Status values | CHECK constraint or a lookup table. Decide in Stage 4. |
| Consistency checks (E-2) | `completed_at` and `cancelled_at` tied to status. |
| Overlap and capacity checks | Stored procedures or triggers for FR-24, FR-26, BR-06, BR-07, BR-10, BR-12, BR-16, TR-01, TR-02. |
| Foreign-key delete rules | Proposed in Section 6.2. |
| Storage engine | InnoDB (NFR-C1). |
| Roles, grants, masking views | FR-34, NFR-S1 to NFR-S3. |
| Record timestamps | **Resolved under OI-8.** No additional `created_at` / `last_updated_at` columns are added to business tables; AUDIT_LOG retains change times. |

---

## 13. Logical ER diagram

Relationship labels use the approved R-numbers from the conceptual model. Accountability links to STAFF are shown as attributes (`created_by_staff_id`, `last_updated_by_staff_id`) rather than lines, to keep the diagram readable. Their full list is in Section 6.2 (F01, F02, F06, F08, F13, F16, F18, F19, F22).

```mermaid
erDiagram
    STAFF {
        number staff_id PK
        text staff_no UK
        text full_name
        text role
        text department
        boolean is_active
    }

    STUDENT {
        number student_id PK
        text student_no UK
        text passport_no
        text nationality
        text full_name
        date date_of_birth
        text gender
        text email
        text phone
        text programme
        text faculty
        text study_level
        date enrolment_date
        date expected_end_date
        text study_status
        boolean is_active
        number created_by_staff_id FK
        number last_updated_by_staff_id FK
    }

    SERVICE_CATEGORY {
        number category_id PK
        text code UK
        text name
        text description
        boolean is_appointment_type
        boolean is_active
        number created_by_staff_id FK
        number last_updated_by_staff_id FK
    }

    SERVICE_REQUEST {
        number request_id PK
        text reference_no UK
        number student_id FK
        number category_id FK
        number assigned_staff_id FK
        date requested_date
        date deadline_date
        text status
        text note
        datetime created_at
        datetime completed_at
        number created_by_staff_id FK
        number last_updated_by_staff_id FK
    }

    APPOINTMENT_SLOT {
        number slot_id PK
        number category_id FK
        date slot_date
        time start_time
        time end_time
        text clinic_name
        number capacity
        number created_by_staff_id FK
        number last_updated_by_staff_id FK
    }

    APPOINTMENT_BOOKING {
        number booking_id PK
        number request_id FK
        number slot_id FK
        number category_id FK
        text status
        datetime booked_at
        datetime cancelled_at
        text cancel_reason
        text outcome
        date outcome_date
        number created_by_staff_id FK
        number last_updated_by_staff_id FK
    }

    PERMIT_RECORD {
        number permit_id PK
        number student_id FK
        number request_id FK
        text permit_type
        text reference_no
        date issue_date
        date expiry_date
        number created_by_staff_id FK
        number last_updated_by_staff_id FK
    }

    INSURANCE_POLICY {
        number policy_id PK
        number student_id FK
        text insurer_name
        text policy_no
        date coverage_start
        date coverage_end
        number created_by_staff_id FK
        number last_updated_by_staff_id FK
    }

    ACCOMMODATION_UNIT {
        number unit_id PK
        text building
        text room_no
        number bed_count
        text unit_type
        number created_by_staff_id FK
        number last_updated_by_staff_id FK
    }

    ACCOMMODATION_ASSIGNMENT {
        number assignment_id PK
        number student_id FK
        number unit_id FK
        date check_in_date
        date check_out_date
        number created_by_staff_id FK
        number last_updated_by_staff_id FK
    }

    AUDIT_LOG {
        number audit_id PK
        number actor_staff_id FK
        text action
        text entity_name
        number entity_id
        datetime occurred_at
        text details
    }

    REQUEST_STATUS_HISTORY {
        number history_id PK
        number request_id FK
        number changed_by_staff_id FK
        text old_status
        text new_status
        datetime changed_at
        text reason
    }

    TERM {
        number term_id PK
        text name UK
        date start_date
        date end_date
        number created_by_staff_id FK
        number last_updated_by_staff_id FK
    }

    STUDY_STATUS_HISTORY {
        number history_id PK
        number student_id FK
        number changed_by_staff_id FK
        text old_status
        text new_status
        datetime changed_at
        text reason
    }

    REQUIRED_ITEM {
        number item_id PK
        number category_id FK
        text item_name
        boolean is_active
        number created_by_staff_id FK
        number last_updated_by_staff_id FK
    }

    REQUEST_CHECKLIST_ITEM {
        number request_id PK
        number item_id PK
        boolean is_received
        date received_date
        number created_by_staff_id FK
        number last_updated_by_staff_id FK
    }

    SERVICE_CATEGORY ||--o{ SERVICE_REQUEST : "R02"
    STUDENT ||--o{ SERVICE_REQUEST : "R01"
    STAFF |o--o{ SERVICE_REQUEST : "R19 assigned"
    SERVICE_REQUEST ||--|{ REQUEST_STATUS_HISTORY : "R03"
    SERVICE_CATEGORY ||--o{ APPOINTMENT_SLOT : "R04"
    SERVICE_REQUEST ||--o{ APPOINTMENT_BOOKING : "R05"
    APPOINTMENT_SLOT ||--o{ APPOINTMENT_BOOKING : "R06"
    STUDENT ||--o{ PERMIT_RECORD : "R07"
    SERVICE_REQUEST |o--o{ PERMIT_RECORD : "R08 optional link"
    STUDENT ||--o{ INSURANCE_POLICY : "R09"
    STUDENT ||--o{ ACCOMMODATION_ASSIGNMENT : "R10"
    ACCOMMODATION_UNIT ||--o{ ACCOMMODATION_ASSIGNMENT : "R11"
    TERM |o..o{ APPOINTMENT_SLOT : "R12 derived by slot_date"
    STUDENT ||--o{ STUDY_STATUS_HISTORY : "R13 optional"
    SERVICE_CATEGORY ||--o{ REQUIRED_ITEM : "R14 optional"
    SERVICE_REQUEST ||--o{ REQUEST_CHECKLIST_ITEM : "R15 optional"
    REQUIRED_ITEM ||--o{ REQUEST_CHECKLIST_ITEM : "R16 optional"
    STAFF ||--o{ AUDIT_LOG : "R38"
```

**Diagram notes:**
- `APPOINTMENT_BOOKING` has no student column or line (CR-02).
- `category_id` on APPOINTMENT_BOOKING appears only because of the proposal in OI-1. If OI-1 is rejected, remove that attribute and the CR-03 check moves to a trigger.
- The R12 line is dotted because TERM and APPOINTMENT_SLOT are linked by date range, not by a key.
- AUDIT_LOG's `entity_name` and `entity_id` are not a foreign key (E-1).
- Mermaid does not show the composite foreign keys F11, F12 and F15 as lines. They are listed in Section 6.2.

---

## 14. Summary and review checklist

### 14.1 Summary

- **Tables: 16** = 11 core + 5 supporting. Three are optional (STUDY_STATUS_HISTORY, REQUIRED_ITEM, REQUEST_CHECKLIST_ITEM). Without them: 13 tables.
- **Foreign keys:** 34 mapping entries (F01 to F34) describe **47 foreign-key constraints**: 44 single-column and 3 composite (F11, F12, F15). Added F31–F34 for TERM, STAFF, REQUIRED_ITEM, and REQUEST_CHECKLIST_ITEM accountability columns (OI-2, OI-3, OI-4 approved).
- **Accountability columns:** nine business tables + TERM + STAFF (bootstrap exception) + REQUIRED_ITEM + REQUEST_CHECKLIST_ITEM have `created_by_staff_id` and `last_updated_by_staff_id`. History and audit tables have an actor column only.
- **Normalization:** the design is in 3NF except for one controlled denormalization, `APPOINTMENT_BOOKING.category_id` (E-4, Section 7.5), kept for CR-03 (OI-1). E-1 to E-3 are documented exceptions that do not break 3NF.
- **Key design points:**
  - Booking's student is derived through the request. There is no student column on the booking (CR-02).
  - CR-01 is enforced by a composite foreign key. Its nullable link is skipped when no request is linked.
  - CR-03 needs a redundant `category_id` on the booking to be enforced by foreign keys (OI-1).
  - TERM is linked to slots by date, with no foreign key (TR-02).
  - `booked_count` is not stored (CD-08).
- **Approved design decisions:** OI-1 through OI-9 are approved and applied in this revision. OI-1 retains the controlled 3NF exception for `APPOINTMENT_BOOKING.category_id` to enforce CR-03.

### 14.2 Approved design review checklist

| Check | Result |
|---|---|
| Every conceptual entity is represented by a table | Yes, all 16 |
| Every stored relationship (R01 to R11, R13 to R16, R17 to R38, excluding R12) has a foreign key or is structurally represented | Yes. R12 is derived; R19 is nullable; R08 is nullable composite |
| No student foreign key on APPOINTMENT_BOOKING | Confirmed. No `student_id` column |
| All foreign keys reference a primary or candidate key | Yes. F11 and F12 reference the AK (request_id, category_id) and (slot_id, category_id). F15 references the AK (request_id, student_id). |
| Nullable relationships remain nullable | R08 (PERMIT_RECORD.request_id), R19 (SERVICE_REQUEST.assigned_staff_id). Staff links on the record side are NOT NULL, as approved in CD-06 |
| Optional entities and columns are marked | Yes, Sections 3, 5, 11 and the diagram |
| booked_count is not a stored column | Confirmed |
| History rows have creator links only | Confirmed for REQUEST_STATUS_HISTORY, STUDY_STATUS_HISTORY, AUDIT_LOG |
| Permit-to-request link is optional | Confirmed (request_id NULL allowed) |
| Permit and request share a student (CR-01) | Enforced by F15 |
| Slot category equals request category (CR-03) | Enforced by F11 and F12 under approved OI-1 |
| Normalization explained | Yes, Section 7. 3NF except the controlled exception E-4 (Section 7.5) |
| No SQL, no physical types, no indexes | Confirmed |
| BR-07 applies only to slots inside a TERM (CD-03) | Yes, Section 8 and FR-17 row |
| Foreign-key count is correct | 34 mapping entries, 47 constraints (Section 6.2) |
| Accountability roles distinguished | `created_by`, `last_updated_by`, `changed_by`, and `actor` are distinct; `received_by_staff_id` is not added under OI-4; Section 5.18 |
| Stage 3 approved | **Yes.** Approved by the project owner on 2026-12-03. OI-1 through OI-9 are approved and applied. |
| Checklist accountability (OI-4) | Applied. Both REQUIRED_ITEM and REQUEST_CHECKLIST_ITEM have `created_by_staff_id` and `last_updated_by_staff_id`. `received_by_staff_id` not added (Section 5.18). |
| BR-14 applied to assignment only; acting-staff rule is BR-14b (proposed) | Yes, Section 8 |

### 14.3 Stage 3 approval record

The project owner approved Stage 3 – Logical Design, Revision 4, on 2026-12-03. OI-1 through OI-9 are approved and applied as documented in Section 12.1. Stage 4 – Physical Design is authorized to proceed using this document as its logical-design baseline.
