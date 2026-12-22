# 02 Conceptual Design: International Student Services Management System (ISSM)

**Project stage:** 2 of 6 (Conceptual Design)
**Status:** Draft for review (Revision 3). Stage 3 (Logical Design) must not begin until approved.
**Source of truth:** `docs/01_requirement_analysis.md` (Revision 2, approved).
**Date:** 2026-12-02

**Revision 3 changes:** (1) Every relationship now has a unique number, R01 to R38. The reused R21 is gone. (2) Creator and last-editor links are modelled for all nine business entities covered by FR-33, including SERVICE_REQUEST, APPOINTMENT_SLOT, ACCOMMODATION_UNIT, SERVICE_CATEGORY, and STUDENT. (3) The diagram, relationship tables, and Section 4.3 agree on mandatory and optional staff links. (4) Relationship totals are restated by category. (5) All approved decisions and constraints are kept unchanged.

---

## 1. Purpose and approach

This stage turns the approved requirements into a **conceptual model**: the entities the system must record, their key attributes, and how they relate. It answers *what* data exists and *how* it connects. It does not decide table layouts, data types, foreign-key column names, indexes, or stored counters. Those belong to Stages 3 and 4.

Approach:
1. Identify the things (entities) named in the requirements.
2. Assign each a primary key and the attributes the requirements name.
3. Identify relationships, with **cardinality** (how many on each side) and **participation** (whether a side must always take part).
4. Resolve many-to-many relationships with associative entities.
5. Mark what is derived or not stored, so the model does not hold duplicate facts.

**Notation:** crow's-foot notation, rendered by Mermaid.
- `||` exactly one (mandatory); `|o` zero or one (optional); `o{` zero or many; `|{` one or many.
- A dotted line (`..`) marks a **derived** relationship that is not stored as a key.
- Each relationship carries a number `R01` to `R38` in its label. The number is the reference used everywhere in this document.

**Optional scope marking:** items marked **[OPTIONAL]** belong to "if time allows" scope (Stage 1, FR-06 and FR-12, both priority S). They can be removed without changing the core design.

---

## 2. ER diagram

```mermaid
erDiagram
    %% CORE ENTITIES (11)
    STAFF {
        number staff_id PK
        text staff_no UK
        text full_name
        text role
        text department
        flag is_active
    }

    STUDENT {
        number student_id PK
        text student_no UK
        text full_name
        date date_of_birth
        text nationality
        text gender
        text passport_no
        text email
        text phone
        text programme
        text faculty
        text study_level
        date enrolment_date
        date expected_end_date
        text study_status
        flag is_active
    }

    SERVICE_CATEGORY {
        number category_id PK
        text code UK
        text name
        text description
        flag is_appointment_type
        flag is_active
    }

    SERVICE_REQUEST {
        number request_id PK
        text reference_no UK
        date requested_date
        date deadline_date
        text status
        text note
        datetime created_at
        datetime completed_at
    }

    APPOINTMENT_SLOT {
        number slot_id PK
        date slot_date
        text start_time
        text end_time
        text clinic_name
        number capacity
    }

    APPOINTMENT_BOOKING {
        number booking_id PK
        text status
        datetime booked_at
        datetime cancelled_at
        text cancel_reason
        text outcome
        date outcome_date
    }

    PERMIT_RECORD {
        number permit_id PK
        text permit_type
        text reference_no
        date issue_date
        date expiry_date
    }

    INSURANCE_POLICY {
        number policy_id PK
        text insurer_name
        text policy_no
        date coverage_start
        date coverage_end
    }

    ACCOMMODATION_UNIT {
        number unit_id PK
        text building
        text room_no
        number bed_count
        text unit_type
    }

    ACCOMMODATION_ASSIGNMENT {
        number assignment_id PK
        date check_in_date
        date check_out_date
    }

    AUDIT_LOG {
        number audit_id PK
        text action
        text entity_name
        number entity_id
        datetime occurred_at
        text details
    }

    %% SUPPORTING ENTITIES (5), three of them OPTIONAL
    REQUEST_STATUS_HISTORY {
        number history_id PK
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
    }

    %% OPTIONAL: study status history (FR-06, priority S)
    STUDY_STATUS_HISTORY {
        number history_id PK
        text old_status
        text new_status
        datetime changed_at
        text reason
    }

    %% OPTIONAL: checklist (FR-12, priority S, decision Q-03)
    REQUIRED_ITEM {
        number item_id PK
        text item_name
        flag is_active
    }

    REQUEST_CHECKLIST_ITEM {
        number request_id PK
        number item_id PK
        flag is_received
        date received_date
    }

    %% CORE BUSINESS RELATIONSHIPS (stored)
    SERVICE_CATEGORY ||--o{ SERVICE_REQUEST : "R02 classifies"
    STUDENT ||--o{ SERVICE_REQUEST : "R01 submits"
    SERVICE_REQUEST ||--|{ REQUEST_STATUS_HISTORY : "R03 has history"
    SERVICE_CATEGORY ||--o{ APPOINTMENT_SLOT : "R04 offers"
    SERVICE_REQUEST ||--o{ APPOINTMENT_BOOKING : "R05 is booked via"
    APPOINTMENT_SLOT ||--o{ APPOINTMENT_BOOKING : "R06 holds"
    STUDENT ||--o{ PERMIT_RECORD : "R07 holds"
    SERVICE_REQUEST |o--o{ PERMIT_RECORD : "R08 may produce [OPTIONAL link]"
    STUDENT ||--o{ INSURANCE_POLICY : "R09 covered by"
    STUDENT ||--o{ ACCOMMODATION_ASSIGNMENT : "R10 is assigned"
    ACCOMMODATION_UNIT ||--o{ ACCOMMODATION_ASSIGNMENT : "R11 hosts"

    %% DERIVED RELATIONSHIP (not a stored key)
    TERM |o..o{ APPOINTMENT_SLOT : "R12 slot date falls in (derived)"

    %% OPTIONAL SUPPORTING RELATIONSHIPS
    STUDENT ||--o{ STUDY_STATUS_HISTORY : "R13 has [OPTIONAL]"
    SERVICE_CATEGORY ||--o{ REQUIRED_ITEM : "R14 defines [OPTIONAL]"
    SERVICE_REQUEST ||--o{ REQUEST_CHECKLIST_ITEM : "R15 tracks [OPTIONAL]"
    REQUIRED_ITEM ||--o{ REQUEST_CHECKLIST_ITEM : "R16 is tracked as [OPTIONAL]"

    %% STAFF: assignment, creator and last-editor links for each business record
    STAFF |o--o{ SERVICE_REQUEST : "R19 is assigned (FR-13)"
    STAFF ||--o{ SERVICE_REQUEST : "R17 creates"
    STAFF ||--o{ SERVICE_REQUEST : "R18 last edits"
    STAFF ||--o{ APPOINTMENT_SLOT : "R20 creates"
    STAFF ||--o{ APPOINTMENT_SLOT : "R21 last edits"
    STAFF ||--o{ APPOINTMENT_BOOKING : "R22 creates"
    STAFF ||--o{ APPOINTMENT_BOOKING : "R23 last edits"
    STAFF ||--o{ PERMIT_RECORD : "R24 creates"
    STAFF ||--o{ PERMIT_RECORD : "R25 last edits"
    STAFF ||--o{ INSURANCE_POLICY : "R26 creates"
    STAFF ||--o{ INSURANCE_POLICY : "R27 last edits"
    STAFF ||--o{ ACCOMMODATION_UNIT : "R28 creates"
    STAFF ||--o{ ACCOMMODATION_UNIT : "R29 last edits"
    STAFF ||--o{ ACCOMMODATION_ASSIGNMENT : "R30 creates"
    STAFF ||--o{ ACCOMMODATION_ASSIGNMENT : "R31 last edits"
    STAFF ||--o{ SERVICE_CATEGORY : "R32 creates"
    STAFF ||--o{ SERVICE_CATEGORY : "R33 last edits"
    STAFF ||--o{ STUDENT : "R34 creates"
    STAFF ||--o{ STUDENT : "R35 last edits"
    STAFF ||--o{ REQUEST_STATUS_HISTORY : "R36 changes status (creator of row)"
    STAFF ||--o{ STUDY_STATUS_HISTORY : "R37 changes study status [OPTIONAL]"
    STAFF ||--o{ AUDIT_LOG : "R38 performs"
```

**Notes on the diagram**
- The student of an appointment booking is **not drawn as a direct line**. A booking reaches its student only through its service request (R05, with D-11).
- `booked_count` is not shown. It is derived from active bookings (D-07).
- R12 is dotted because a slot is linked to a term by its date, not by a stored key.
- Creator links (R17, R20, R22, R24, R26, R28, R30, R32, R34) and last-editor links (R18, R21, R23, R25, R27, R29, R31, R33, R35) are shown as separate lines. They answer different questions (Section 4.3).

---

## 3. Entities

### 3.1 Core entities (11)

| Entity | Purpose | Primary key | Key attributes | Requirement source |
|---|---|---|---|---|
| **STUDENT** | Each international student served by the office. | student_id; student_no unique | student_no, name, DOB, nationality, gender, passport no., email, phone, programme, faculty, level, enrolment and expected end dates, study status, active flag | FR-01 to FR-04, BR-01, BR-02 |
| **STAFF** | Office staff who use the system. | staff_id; staff_no unique | staff_no, name, role (admin, officer, coordinator, analyst), department, active flag | FR-32, FR-33 |
| **SERVICE_CATEGORY** | Types of service the office provides. | category_id; code unique | code, name, description, is_appointment_type, active flag | FR-07, BR-15 |
| **SERVICE_REQUEST** | A student's request for one service. Central transactional entity. | request_id; reference_no unique | reference_no, requested date, deadline date, status, note, created and completed timestamps | FR-08 to FR-11, FR-13, FR-14, FR-20 |
| **APPOINTMENT_SLOT** | A bookable time slot with capacity for a medical or permit appointment. | slot_id | slot date, start and end time, clinic name, capacity. *(booked count is derived, not stored)* | FR-15, FR-21 |
| **APPOINTMENT_BOOKING** | A booking of one request into one slot. | booking_id | status, booked time, cancelled time, cancel reason, outcome, outcome date | FR-16 to FR-19, FR-21 |
| **PERMIT_RECORD** | Metadata of a residence permit held by a student. | permit_id | permit type, reference no., issue date, expiry date | FR-22 to FR-24 |
| **INSURANCE_POLICY** | Insurance coverage period for a student. | policy_id | insurer name, policy no., coverage start, coverage end | FR-25 to FR-27 |
| **ACCOMMODATION_UNIT** | A room or bed unit that can be assigned. | unit_id | building, room no., bed count, unit type | FR-28, FR-31 |
| **ACCOMMODATION_ASSIGNMENT** | A student's occupancy period in a unit. Associative entity between STUDENT and ACCOMMODATION_UNIT. | assignment_id | check-in date, check-out date (may be open) | FR-29, FR-30 |
| **AUDIT_LOG** | Record of important business actions. Included per the Q-05 decision. | audit_id | action, entity name, entity id, time, details | FR-33, FR-35 (priority C) |

### 3.2 Supporting entities (5)

| Entity | Purpose | Primary key | Key attributes | Scope | Requirement source |
|---|---|---|---|---|---|
| **REQUEST_STATUS_HISTORY** | One row per status change of a request. | history_id | old status, new status, changed time, reason | Required (M) | FR-10, BR-05 |
| **TERM** | An academic term that defines the one-booking-per-term period. | term_id; name unique | name, start date, end date | Required (M) | A-04, FR-17, BR-07 |
| **STUDY_STATUS_HISTORY** | One row per change of a student's study status. | history_id | old status, new status, changed time, reason | **[OPTIONAL]** (FR-06, S) | FR-06 |
| **REQUIRED_ITEM** | A checklist item a service category requires (e.g., passport copy). | item_id | item name, active flag | **[OPTIONAL]** (FR-12, S) | FR-12, BR-08 |
| **REQUEST_CHECKLIST_ITEM** | Associative entity: whether a required item is received for a request. | (request_id, item_id) | received flag, received date | **[OPTIONAL]** (FR-12, S) | FR-12, BR-08 |

**Entity count:** 11 core + 5 supporting = **16 entities**. Three supporting entities are optional, so the model without optional scope has **13 entities**.

---

## 4. Relationships, cardinality and participation

Every relationship has one number, R01 to R38, and that number is used in the diagram, the tables, the decisions, and the summary. Read each relationship left to right. "Mandatory" means every instance of that side must take part.

### 4.1 Core business relationships (stored)

| # | Relationship | Cardinality | Participation | Explanation |
|---|---|---|---|---|
| R01 | STUDENT — SERVICE_REQUEST ("submits") | 1 : N | Request: mandatory. Student: optional | A request belongs to one student. |
| R02 | SERVICE_CATEGORY — SERVICE_REQUEST ("classifies") | 1 : N | Request: mandatory. Category: optional | Each request has one category (BR-03). |
| R03 | SERVICE_REQUEST — REQUEST_STATUS_HISTORY ("has history") | 1 : N | History: mandatory. Request: mandatory | Each request has at least one history row (the initial "Submitted" entry). |
| R04 | SERVICE_CATEGORY — APPOINTMENT_SLOT ("offers") | 1 : N | Slot: mandatory. Category: optional | Each slot belongs to one category. Only categories with `is_appointment_type` may have slots (CR-03). |
| R05 | SERVICE_REQUEST — APPOINTMENT_BOOKING ("is booked via") | 1 : N | Booking: mandatory. Request: optional | Each booking is made for one request (D-02). The booking's student is reached through this link (D-11). |
| R06 | APPOINTMENT_SLOT — APPOINTMENT_BOOKING ("holds") | 1 : N | Booking: mandatory. Slot: optional | Each booking uses one slot. Capacity rule BR-06. |
| R07 | STUDENT — PERMIT_RECORD ("holds") | 1 : N | Permit: mandatory. Student: optional | Each permit record belongs to one student. |
| R08 | SERVICE_REQUEST — PERMIT_RECORD ("may produce") **[OPTIONAL link]** | 1 : N | Permit: optional. Request: optional | A permit may link to the request that produced it. Where linked, the student must match (CR-01). D-03. |
| R09 | STUDENT — INSURANCE_POLICY ("covered by") | 1 : N | Policy: mandatory. Student: optional | Overlap rule in BR-10. |
| R10 | STUDENT — ACCOMMODATION_ASSIGNMENT ("is assigned") | 1 : N | Assignment: mandatory. Student: optional | Each assignment is for one student. |
| R11 | ACCOMMODATION_UNIT — ACCOMMODATION_ASSIGNMENT ("hosts") | 1 : N | Assignment: mandatory. Unit: optional | Each assignment is for one unit. Bed limits in BR-12. |

### 4.2 Derived relationship (not stored)

| # | Relationship | Cardinality | Participation | Explanation |
|---|---|---|---|---|
| R12 | TERM — APPOINTMENT_SLOT ("slot date falls in", **derived**) | 1 : N | Slot: optional. Term: optional | A slot's date falls within **at most one** term. A term covers zero or more slots. A slot outside all terms is allowed; BR-07 does not apply to it. Rules TR-01 and TR-02. D-06. |

### 4.3 Optional business relationships ([OPTIONAL] scope)

| # | Relationship | Cardinality | Participation | Explanation |
|---|---|---|---|---|
| R13 | STUDENT — STUDY_STATUS_HISTORY ("has") **[OPTIONAL]** | 1 : N | History: mandatory. Student: optional | FR-06. |
| R14 | SERVICE_CATEGORY — REQUIRED_ITEM ("defines") **[OPTIONAL]** | 1 : N | Item: mandatory. Category: optional | FR-12. |
| R15 | SERVICE_REQUEST — REQUEST_CHECKLIST_ITEM ("tracks") **[OPTIONAL]** | 1 : N | Checklist row: mandatory. Request: optional | FR-12. |
| R16 | REQUIRED_ITEM — REQUEST_CHECKLIST_ITEM ("is tracked as") **[OPTIONAL]** | 1 : N | Checklist row: mandatory. Item: optional | With R15, this is an M : N link between requests and items. |

### 4.4 Staff relationships: assignment, accountability, and audit

| # | Relationship | Cardinality | Record side | Staff side | Scope |
|---|---|---|---|---|---|
| R17 | STAFF — SERVICE_REQUEST ("creates") | 1 : N | **Mandatory** | Optional | Core |
| R18 | STAFF — SERVICE_REQUEST ("last edits") | 1 : N | **Mandatory** | Optional | Core |
| R19 | STAFF — SERVICE_REQUEST ("is assigned", FR-13) | 1 : N | Optional | Optional | Core (S priority, not optional scope) |
| R20 | STAFF — APPOINTMENT_SLOT ("creates") | 1 : N | **Mandatory** | Optional | Core |
| R21 | STAFF — APPOINTMENT_SLOT ("last edits") | 1 : N | **Mandatory** | Optional | Core |
| R22 | STAFF — APPOINTMENT_BOOKING ("creates") | 1 : N | **Mandatory** | Optional | Core |
| R23 | STAFF — APPOINTMENT_BOOKING ("last edits") | 1 : N | **Mandatory** | Optional | Core |
| R24 | STAFF — PERMIT_RECORD ("creates") | 1 : N | **Mandatory** | Optional | Core |
| R25 | STAFF — PERMIT_RECORD ("last edits") | 1 : N | **Mandatory** | Optional | Core |
| R26 | STAFF — INSURANCE_POLICY ("creates") | 1 : N | **Mandatory** | Optional | Core |
| R27 | STAFF — INSURANCE_POLICY ("last edits") | 1 : N | **Mandatory** | Optional | Core |
| R28 | STAFF — ACCOMMODATION_UNIT ("creates") | 1 : N | **Mandatory** | Optional | Core |
| R29 | STAFF — ACCOMMODATION_UNIT ("last edits") | 1 : N | **Mandatory** | Optional | Core |
| R30 | STAFF — ACCOMMODATION_ASSIGNMENT ("creates") | 1 : N | **Mandatory** | Optional | Core |
| R31 | STAFF — ACCOMMODATION_ASSIGNMENT ("last edits") | 1 : N | **Mandatory** | Optional | Core |
| R32 | STAFF — SERVICE_CATEGORY ("creates") | 1 : N | **Mandatory** | Optional | Core |
| R33 | STAFF — SERVICE_CATEGORY ("last edits") | 1 : N | **Mandatory** | Optional | Core |
| R34 | STAFF — STUDENT ("creates") | 1 : N | **Mandatory** | Optional | Core |
| R35 | STAFF — STUDENT ("last edits") | 1 : N | **Mandatory** | Optional | Core |
| R36 | STAFF — REQUEST_STATUS_HISTORY ("changes status") | 1 : N | **Mandatory** | Optional | Core |
| R37 | STAFF — STUDY_STATUS_HISTORY ("changes study status") **[OPTIONAL]** | 1 : N | **Mandatory** | Optional | Optional |
| R38 | STAFF — AUDIT_LOG ("performs") | 1 : N | **Mandatory** | Optional | Core |

**Totals for the relationships in Section 4:** 38 relationships (R01 to R38).
- Stored core business relationships: **11** (R01 to R11).
- Derived relationship: **1** (R12).
- Optional business relationships: **4** (R13 to R16).
- Staff relationships: **22** (R17 to R38), of which **1** is optional (R37).
- Optional relationships in total: **5** (R13, R14, R15, R16, R37). R08 is an optional link, but it is a core relationship, so it is counted in the 11.

### 4.5 Many-to-many relationships in this design
- Student and accommodation unit (R10, R11): resolved by ACCOMMODATION_ASSIGNMENT.
- Request and required item (R15, R16): resolved by REQUEST_CHECKLIST_ITEM. **[OPTIONAL]**
- Student and appointment slot: resolved through SERVICE_REQUEST and APPOINTMENT_BOOKING (R01, R05, R06, D-11).

---

## 5. Staff accountability (FR-33)

Every business record has three layers of accountability. They answer different questions, so they must not be merged.

| Layer | What it stores | Question it answers | Where it lives |
|---|---|---|---|
| **Creator** | The staff member who created the record. Set once, never changed. | Who first entered this record? | `created_by` link to STAFF |
| **Last editor** | The staff member who made the most recent change. Changes with each update. | Who last changed this record? | `last_updated_by` link to STAFF |
| **Audit history** | One row per important action (create, change, cancel), with actor, time, and detail. | What happened, in what order, and by whom? | AUDIT_LOG, plus REQUEST_STATUS_HISTORY for requests |

### 5.1 Mandatory and optional staff links

| Entity | Creator link | Last-editor link | Why |
|---|---|---|---|
| **SERVICE_REQUEST** | R17 (mandatory) | R18 (mandatory) | Every request has a creator and a last editor (FR-33). |
| **APPOINTMENT_SLOT** | R20 (mandatory) | R21 (mandatory) | Every slot is created and maintained by a coordinator or admin. |
| **APPOINTMENT_BOOKING** | R22 (mandatory) | R23 (mandatory) | Every booking and cancellation must be attributed. |
| **PERMIT_RECORD** | R24 (mandatory) | R25 (mandatory) | Permit data must be attributed for audit. |
| **INSURANCE_POLICY** | R26 (mandatory) | R27 (mandatory) | Insurance data must be attributed for audit. |
| **ACCOMMODATION_UNIT** | R28 (mandatory) | R29 (mandatory) | Unit data is maintained by admin staff and must be attributed. |
| **ACCOMMODATION_ASSIGNMENT** | R30 (mandatory) | R31 (mandatory) | Assignments and check-outs must be attributed. |
| **SERVICE_CATEGORY** | R32 (mandatory) | R33 (mandatory) | Category changes are maintained by admin staff and must be attributed. |
| **STUDENT** | R34 (mandatory) | R35 (mandatory) | Student records are created and corrected by officers and must be attributed. |
| **REQUEST_STATUS_HISTORY** | R36 (mandatory, creator of the row) | Not modelled | History rows are never edited, so only the creator applies. |
| **STUDY_STATUS_HISTORY** | R37 (mandatory, creator of the row) **[OPTIONAL]** | Not modelled | Same reason as above. |
| **AUDIT_LOG** | R38 (mandatory, actor of the row) | Not modelled | Audit rows are never edited. |

**Participation rules that apply to all accountability links:**
- On the **record side** (for example, a request), creator and last editor are **mandatory**. A record cannot exist without them.
- On the **staff side**, both links are **optional**. A staff member may have created nothing yet, and a staff member with no records still exists.
- At creation, **last editor equals creator**. The two links then diverge as the record is changed.
- The two links are **distinct**. They must never be merged into one link, because the creator is fixed and the last editor changes.
- R19 (assignment of a request to a responsible staff member) is different from accountability. It is optional on both sides, and it does not replace the creator or last-editor links.

---

## 6. Design decisions

| ID | Decision | Reason |
|---|---|---|
| D-01 | **Surrogate keys** (numeric IDs) on all entities. Natural identifiers (student_no, passport number, reference numbers) are unique alternate keys. | Identifiers may change or be reissued. Stable IDs keep foreign keys and history rows safe. |
| D-02 | **Every appointment booking is linked to a service request** (R05). | Medical and permit appointments both start as a request (UC-02, UC-04, UC-06). If walk-in bookings are wanted, this link becomes optional (CD-01). |
| D-03 | **Permit records may optionally link to the request that produced them** (R08). [OPTIONAL link] | Some permits are recorded without a request. CR-01 is enforced when a link exists. |
| D-04 | **Audit rows link to the staff member who performed the action** (R38). Failed MySQL logins are not stored (Q-05). | Keeps the audit entity consistent with the agreed decision. |
| D-05 | **Staff role is a single attribute** (admin, officer, coordinator, analyst). | Each staff member has one project role. MySQL database roles (NFR-S1) are a Stage 4 matter. |
| D-06 | **TERM is linked to slots by date, not by a stored key** (R12, derived). | Storing a term_id on slots or bookings would duplicate what the slot date already implies. Protected by TR-01 and TR-02. |
| D-07 | **`booked_count` is a derived value, not a conceptual attribute.** It is the number of active bookings on a slot, counted from APPOINTMENT_BOOKING. Whether a stored counter is used for locking performance is **deferred to Stage 4**. | Avoids storing the same fact twice. The decision waits for performance evidence. |
| D-08 | **Accommodation assignments and insurance policies are not linked to requests.** | The requirements do not require it. This keeps scope small. |
| D-09 | **Separate status history tables** for requests (R03) and students (R13). | Each history has a different parent and different attributes. Stage 3 will review this against one shared table (CD-04). |
| D-10 | **Study status is an attribute of STUDENT**, with optional history (R13). [OPTIONAL history] | The current status is easy to query. The history is optional (FR-06). |
| D-11 | **A booking's student is derived through its service request** (R05, then R01), not stored directly on the booking. | Avoids two sources for the same fact. BR-07 is checked through the request's student. |
| D-12 | **"Compatible" slot means the same service category.** A booking is allowed only when the slot's category equals the request's category, and that category is an appointment type. | Simple and testable. A compatibility table can be added later if categories need to share slots (CD-02). |
| D-13 | **Creator and last editor are separate links** (Section 5), with AUDIT_LOG as the full history. | Each answers a different question. Merging them would lose either the original author or the latest change. |
| D-14 | **Immutable history rows (REQUEST_STATUS_HISTORY, STUDY_STATUS_HISTORY, AUDIT_LOG) have a creator link only.** They have no last-editor link. | These rows are never updated. Modelling a last editor would imply an edit path that the design forbids. |

---

## 7. Constraints not shown in the diagram

### 7.1 Business rules (from Stage 1)

| Rule | Description | Relates to |
|---|---|---|
| BR-04 | Status changes must follow allowed transitions. | SERVICE_REQUEST |
| BR-06 | Active bookings on a slot cannot exceed its capacity; checked with locking. | APPOINTMENT_SLOT, APPOINTMENT_BOOKING |
| BR-07 | At most one active medical check-up booking per student per term. Student is reached through the request (D-11). | APPOINTMENT_BOOKING, SERVICE_REQUEST, TERM |
| BR-08 | Request cannot be Completed while required items are not received. **[OPTIONAL, if checklist is in scope]** | SERVICE_REQUEST, REQUEST_CHECKLIST_ITEM |
| BR-09 | Insurance end date after start date. | INSURANCE_POLICY |
| BR-10 | No overlapping active insurance periods per student. | INSURANCE_POLICY |
| BR-11 | Check-out date, if present, after check-in date. | ACCOMMODATION_ASSIGNMENT |
| BR-12 | Assignments cannot exceed unit bed count on any date. | ACCOMMODATION_ASSIGNMENT, ACCOMMODATION_UNIT |
| BR-13 | Permit expiry date after issue date. | PERMIT_RECORD |
| BR-14 | Inactive staff cannot be assigned new work. | STAFF |
| BR-15 | Categories used by requests cannot be deleted; only deactivated. | SERVICE_CATEGORY |
| BR-16 | No backdated new bookings. | APPOINTMENT_BOOKING |
| FR-24 (Q-04) | No overlapping active permit records of the same type per student. | PERMIT_RECORD |

### 7.2 Consistency rules

| Rule | Description | Relates to | Enforcement (Stage 4) |
|---|---|---|---|
| **CR-01** | When a permit record is linked to a service request (R08), the permit's student must be the same as the request's student. | PERMIT_RECORD, SERVICE_REQUEST | Composite key or trigger check |
| **CR-02** | A booking's student is always the student of its request (D-11). There is no separate student link on the booking. | APPOINTMENT_BOOKING, SERVICE_REQUEST | Structural: no second link; test by query |
| **CR-03** | A booking is allowed only when the slot's category equals the request's category, and that category has `is_appointment_type` set (D-12). | APPOINTMENT_BOOKING, APPOINTMENT_SLOT, SERVICE_REQUEST, SERVICE_CATEGORY | Check in booking procedure and/or trigger |

### 7.3 Term rules

| Rule | Description | Enforcement (Stage 4) |
|---|---|---|
| **TR-01** | Term date ranges must not overlap. Each term has start date on or before end date. | Check in term-creation procedure |
| **TR-02** | A slot date maps to **at most one** term (R12). A slot date outside all terms is allowed, and BR-07 is not checked for that slot. | Derived through date range; checked at booking by finding the term covering the slot date |

---

## 8. Coverage check: requirements to entities

| Module | Requirements | Entities that carry them |
|---|---|---|
| A. Student information | FR-01 to FR-06 | STUDENT, STUDY_STATUS_HISTORY **[OPTIONAL]** |
| B. Service categories and requests | FR-07 to FR-14 | SERVICE_CATEGORY, SERVICE_REQUEST, REQUEST_STATUS_HISTORY, REQUIRED_ITEM **[OPTIONAL]**, REQUEST_CHECKLIST_ITEM **[OPTIONAL]**, STAFF |
| C. Medical appointments | FR-15 to FR-19 | APPOINTMENT_SLOT, APPOINTMENT_BOOKING, TERM |
| D. Permit services | FR-20 to FR-24 | SERVICE_REQUEST, APPOINTMENT_SLOT, APPOINTMENT_BOOKING, PERMIT_RECORD |
| E. Insurance | FR-25 to FR-27 | INSURANCE_POLICY |
| F. Accommodation | FR-28 to FR-31 | ACCOMMODATION_UNIT, ACCOMMODATION_ASSIGNMENT |
| G. Staff and audit | FR-32 to FR-35 | STAFF, AUDIT_LOG, creator and last-editor links (R17 to R38) |
| Reporting | FR-36, FR-37 | Derived from the entities above. Views are designed in Stage 3. |

---

## 9. Items for your review

| ID | Question | Recommendation |
|---|---|---|
| CD-01 | Is every appointment booking linked to a service request (D-02, R05)? | Yes. Keeps bookings traceable. |
| CD-02 | Must a slot category always equal the request category (D-12, CR-03), or should categories be able to share slots? | Equality for now. A compatibility table can be added later. |
| CD-03 | Is a slot outside all defined terms allowed (TR-02, R12)? | Yes, and BR-07 does not apply to it. Confirm the admin will define terms covering the whole test period. |
| CD-04 | Separate or shared status history tables (D-09)? | Separate for now. Revisit in Stage 3. |
| CD-05 | Keep the checklist (R14 to R16) as optional scope, or remove it if time runs short? | Keep, marked optional. |
| CD-06 | Confirm that the creator and last-editor links for SERVICE_REQUEST, APPOINTMENT_SLOT, ACCOMMODATION_UNIT, SERVICE_CATEGORY, and STUDENT are mandatory on the record side (Section 5.1). | Yes. This is the FR-33 reading. |
| CD-07 | Confirm that immutable history rows (D-14) have a creator link only. | Yes. |
| CD-08 | Stored booked-count counter (D-07): decided in Stage 4 with measurements. | Confirm you accept this deferral. |

---

## 10. Summary of the conceptual model

- **Entities: 16** = **11 core** + **5 supporting**. Three supporting entities are optional, so the model without optional scope has **13 entities**.
- **Relationships: 38 in total (R01 to R38)**, numbered once each:
  - **11 stored core business relationships** (R01 to R11), including R08, which is an optional link.
  - **1 derived relationship** (R12, term to slot by date).
  - **4 optional business relationships** (R13 to R16, for study-status history and the checklist).
  - **22 staff relationships** (R17 to R38): assignment (R19), creator and last-editor links for nine business entities (R17, R18, R20 to R35), status-history changes (R36), optional study-status changes (R37), and audit actions (R38).
- **Optional relationships: 5** (R13, R14, R15, R16, R37).
- **Mandatory staff links:** creator and last-editor are mandatory on the record side for all nine business entities (Section 5.1). Staff-side participation is optional for every staff link.
- **Many-to-many relationships:** three, all resolved with associative entities or through the request.
- **Central entity:** SERVICE_REQUEST, linked to student, category, staff, status history, bookings, and permits.

---

## 11. Next step

Please review:
1. The ER diagram in Section 2, especially the numbering and the staff links.
2. The relationship numbering and totals in Section 4 and Section 10.
3. The mandatory and optional staff links in Section 5.1.
4. Decisions D-01 to D-14 and constraints CR-01 to CR-03 and TR-01 to TR-02.
5. Review items CD-01 to CD-08.

Once you approve, the project moves to **Stage 3: Logical Design**.
