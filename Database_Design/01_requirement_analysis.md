# 01 Requirement Analysis: International Student Services Management System (ISSM)

**Project stage:** 1 of 6 (Requirement Analysis)
**Status:** Revision 2. Scope and Section 12 decisions recorded from owner review. Awaiting final approval. Stage 2 (Conceptual Design) must not begin until approved.
**Date:** 2026-12-02

**Revision 2 changes:** (1) Scope wording corrected to seven modules (A–G) organized around five service areas. (2) Section 12 decisions recorded. (3) FR-35 changed to an audit table for business actions. (4) BR-16 enforcement specified. (5) Performance wording clarified as a benchmark goal, not a guarantee. No requirements were added or removed.

---

## How to read this document

- **[ASSUMPTION]** marks a reasonable working assumption made for this student project. It is not a statement of official university policy. Each assumption should be confirmed or changed during review.
- **[QUESTION Qn]** marks a decision that belongs to the course team or the project owner. The analyst has not decided it silently. Section 12 collects all open questions.
- The system is a **standalone database project**. It is related to the ChinaMate mobile app domain, but there is no integration with the app in scope.

---

## 0. Recommended scope (summary for the presentation)

The recommended scope has **seven functional/supporting modules (A–G)**, organized around five main service areas (student information, service requests, medical and permit appointments, insurance and accommodation, and staff roles and reporting). The modules were chosen to exercise the core database skills the course asks for:

| Module | Included? | Why |
|---|---|---|
| A. International student information | Yes (core) | Central entity; needed by every other module. |
| B. Service categories and service requests with status workflow | Yes (core) | Gives the main transactional workflow and state-based constraints. |
| C. Medical check-up appointments | Yes | Appointment booking with capacity limits and conflict rules. |
| D. Residence permit services and appointments | Yes | Time-sensitive deadlines, status history, and a reporting use case. |
| E. Insurance records | Yes (simple) | Validity periods and overlap rules; a small, bounded table set. |
| F. Accommodation records | Yes (simple) | Occupancy and date-range constraints; shows double-booking prevention. |
| G. Administrative staff and roles | Yes (supporting) | Needed for role-based security and "who did what" auditing. |
| Payments, invoices, fee collection | **No** | Financial processing is complex and adds little to the database learning goals. |
| Live integration with ChinaMate app | **No** | Separate system; out of course scope. |
| Document upload and OCR | **No** | Storage and image handling are not database skills. Only document metadata is stored. |
| Email/SMS notifications | **No** | Requires external services. Notifications can be simulated with a log table. |

**Why this scope is suitable:**
- It has roughly 10–14 core tables, which is enough for meaningful normalization, multiple foreign keys, lookup tables, and many-to-many relationships.
- It supports the required skills: constraints (CHECK, UNIQUE, FOREIGN KEY), transactions (booking with capacity check, status change with history), SQL queries (joins, aggregation, subqueries, views), indexing (search by student and by date), security (MySQL users and roles), and performance analysis (before/after indexing with `EXPLAIN` and large generated data).
- Every module is something a student can explain in a presentation without needing knowledge of Chinese administrative law.
- Modules C–F are "appointment or record" modules that share one pattern. This keeps the design consistent and the scope manageable.

---

## 1. Project background and problem statement

### 1.1 Background
Universities that host international students must keep track of each student's identity, study status, and the administrative services they need during their studies. Typical services include medical check-ups, residence permit processing, health insurance coverage, and accommodation. Many offices still handle these through separate spreadsheets, email threads, and paper forms.

### 1.2 Problem statement
The international student office has no single, reliable record that links:
- each student's personal and study information,
- the services they have requested,
- the appointments booked for those services,
- their insurance and accommodation records, and
- the staff member responsible for each action.

As a result, the office can:
- double-book appointment slots or exceed capacity,
- miss deadlines (for example, an expired insurance period or an upcoming permit appointment) because dates are not tracked,
- be unable to answer simple questions such as "How many students have an open medical check-up request this month?" without manual counting, and
- have no reliable history of status changes or who made them.

### 1.3 Proposed solution
A relational database system (ISSM) that stores these records in a normalized MySQL database, enforces business rules with constraints and transactions, provides controlled access by role, and supports standard reports for office staff.

---

## 2. Project objectives

| ID | Objective | Measurable form |
|---|---|---|
| OBJ-01 | Maintain a single, consistent record of each international student. | Each student record is unique; no duplicate passport/student number. |
| OBJ-02 | Track service requests from submission to completion. | Every request has a status and a full status history. |
| OBJ-03 | Schedule appointments without exceeding capacity. | Zero overbooked slots in tests, including concurrent booking tests. |
| OBJ-04 | Record insurance and accommodation periods and detect conflicts. | No overlapping active insurance or accommodation periods per student (per agreed rule). |
| OBJ-05 | Provide reports for office management. | At least 8 named queries and 2 views. |
| OBJ-06 | Control access by role and log important changes. | At least 3 roles with different privileges; audit log for status changes. |
| OBJ-07 | Demonstrate performance tuning on a realistic data volume. | Benchmark with at least 50,000 students and 200,000 requests (see NFR-P1). |

---

## 3. System users and their responsibilities

| User / Role | Description | Main responsibilities |
|---|---|---|
| **Office Administrator (admin)** | Senior staff of the international student office. | Manage staff accounts, service categories, and capacity settings; full read/write on all modules. |
| **Service Officer (officer)** | Staff who process student requests day to day. | Register students; create and update service requests; change request status; book appointments; record insurance and accommodation. |
| **Appointment Coordinator (coordinator)** | Staff responsible for scheduling clinic and permit appointment slots. | Create and manage appointment slots and capacity; confirm or cancel bookings. |
| **Reporting Analyst (analyst)** | Staff or supervisor who reads reports. | Read-only access to reports and views. Cannot change data. |
| **International Student (student)** | The person being served. | **Not a direct user of ISSM in this project.** Students are data subjects only. [ASSUMPTION A-01] |
| **External Medical Provider / Police Station** | External organizations. | **Not users.** Results and approvals are recorded by staff. [ASSUMPTION A-02] |

[ASSUMPTION A-01] In this course project, students do not log in. Self-service access would require the ChinaMate app integration, which is out of scope. [Decision Q-01: no student view; staff-only system.]

---

## 4. Functional requirements

Requirements are grouped by module. Each has an ID, a priority (**M** = must, **S** = should, **C** = could), and the role(s) involved.

### 4.1 Module A: International student information

| ID | Priority | Requirement | Role |
|---|---|---|---|
| FR-01 | M | The system shall store a personal profile for each international student, including name, date of birth, nationality, gender, passport number, contact email, and phone. | officer, admin |
| FR-02 | M | The system shall store study information for each student: student number, university-assigned programme, faculty or department, study level (e.g., undergraduate, master, PhD), enrolment date, and expected end date. | officer, admin |
| FR-03 | M | The system shall allow an officer to register a new student and search existing students by student number, name, nationality, or programme. | officer |
| FR-04 | M | The system shall prevent duplicate student records with the same passport number and nationality. | system (constraint) |
| FR-05 | S | The system shall allow a student record to be marked as "inactive" (e.g., graduated or withdrawn) without deleting it. Inactive students must keep their history. | officer, admin |
| FR-06 | S | The system shall record the current study status of each student (e.g., active, on leave, graduated, withdrawn) and keep a history of changes. | officer |

### 4.2 Module B: Service categories and service requests

| ID | Priority | Requirement | Role |
|---|---|---|---|
| FR-07 | M | The system shall maintain a list of **service categories** (e.g., Medical Check-up, Residence Permit Application, Residence Permit Extension, Insurance Enrolment, Accommodation Application). Each category has a code, name, description, and an active flag. | admin |
| FR-08 | M | An officer shall be able to open a **service request** for a student, choosing one service category, with a requested date and an optional note. | officer |
| FR-09 | M | Each service request shall have a status from a defined set: **Submitted → In Progress → Completed**, plus **Cancelled** and **Rejected** as terminal exits. [ASSUMPTION A-03: these generic statuses are for the project only, not official procedures.] | officer |
| FR-10 | M | Every status change shall be recorded in a **status history** table with the old status, new status, the staff member, the date and time, and a reason. | system |
| FR-11 | M | A service request shall not be marked "Completed" if it has an unfinished required step (see BR-08). | system |
| FR-12 | S | The system shall allow each service category to define a list of **required checklist items** (e.g., "passport copy", "photo"), and a request shall record whether each item has been received. [Decision Q-03: include if time allows; priority S.] | officer |
| FR-13 | S | The system shall allow an officer to assign a request to a responsible staff member. | officer, coordinator |
| FR-14 | C | The system shall display an overdue list: open requests whose requested date has passed. | officer, analyst |

### 4.3 Module C: Medical check-up appointments

| ID | Priority | Requirement | Role |
|---|---|---|---|
| FR-15 | M | The coordinator shall create **appointment slots** for medical check-ups, each with a date, start time, end time, an external clinic name (as text), and a capacity (number of students). | coordinator |
| FR-16 | M | A student may be booked into a slot only if the slot has remaining capacity. Booking must be atomic (see NFR-R2). | officer |
| FR-17 | M | A student may hold only one **active** (non-cancelled) medical check-up booking per academic term. [ASSUMPTION A-04: "term" is a simple date range set by the admin.] | system |
| FR-18 | M | Bookings can be cancelled; cancelling releases the capacity of the slot. | officer |
| FR-19 | S | The system shall record the outcome of a check-up as "Attended", "No-show", or "Result received", with a date. The check-up result itself (medical data) is **not** stored. | officer |

### 4.4 Module D: Residence permit services and appointments

| ID | Priority | Requirement | Role |
|---|---|---|---|
| FR-20 | M | The system shall record each **residence permit service** request (application, extension, or change) as a service request of the permit category, with a reference number and a "deadline" date entered by the officer. | officer |
| FR-21 | M | The system shall record **permit appointments** as bookings against permit appointment slots, using the same capacity rules as FR-15 and FR-16. | coordinator, officer |
| FR-22 | M | The system shall store the **permit document metadata**: document type, issue date, expiry date, and the officer who recorded it. The scanned file is not stored. | officer |
| FR-23 | S | The system shall list permits expiring within a given number of days (default 60). | officer, analyst |
| FR-24 | S | A student shall not have two overlapping active permit records of the same type. [Decision Q-04: overlapping active permits of the same type are rejected.] | system |

### 4.5 Module E: Insurance records

| ID | Priority | Requirement | Role |
|---|---|---|---|
| FR-25 | M | The system shall record insurance policies for students: insurer name, policy number, coverage start date, and coverage end date. | officer |
| FR-26 | M | A student shall not have two overlapping active insurance coverage periods. | system |
| FR-27 | S | The system shall list students whose insurance expires within a given number of days, or who have no active coverage. | officer, analyst |

### 4.6 Module F: Accommodation records

| ID | Priority | Requirement | Role |
|---|---|---|---|
| FR-28 | M | The system shall maintain a list of **accommodation units** (building, room number, bed count, type). | admin |
| FR-29 | M | The system shall record an **accommodation assignment** for a student: unit, check-in date, and check-out date (may be open). | officer |
| FR-30 | M | An assignment shall be allowed only if the unit has free beds on all days of the assignment. | system |
| FR-31 | S | The system shall list current occupancy per building and the number of free beds on a given date. | analyst, officer |

### 4.7 Module G: Staff and roles

| ID | Priority | Requirement | Role |
|---|---|---|---|
| FR-32 | M | The system shall store staff records: staff number, name, role, department, and active flag. | admin |
| FR-33 | M | Every create, update, or status change shall record the staff member who performed it. | system |
| FR-34 | M | Each staff role shall map to a MySQL database role with restricted privileges (see NFR-S1). | admin |
| FR-35 | C | The system shall keep an **audit table** that records important business actions (e.g., status changes, booking creation and cancellation, accommodation assignment, staff role changes), including the staff member, timestamp, and action. The audit table does **not** automatically capture every failed MySQL login; failed logins are covered, if at all, by MySQL's own server logs and are out of scope for this table. [Decision Q-05] | admin |

### 4.8 Reporting (cross-module)

| ID | Priority | Requirement | Role |
|---|---|---|---|
| FR-36 | M | The system shall provide at least 8 reports (see Section 8, Use Case UC-08), for example: open requests by category, appointment utilization by slot, students without active insurance, and accommodation occupancy. | analyst, admin |
| FR-37 | M | The system shall provide at least 2 database views that simplify the reports for analysts. | system |

---

## 5. Non-functional requirements

### 5.1 Data integrity and robustness
| ID | Requirement |
|---|---|
| NFR-R1 | All primary keys, foreign keys, and required fields shall be enforced in the database, not only in the application. |
| NFR-R2 | Appointment booking and accommodation assignment shall run inside a transaction that checks capacity and writes the booking in one unit. Concurrent bookings must not exceed capacity. |
| NFR-R3 | Status changes and their history records shall be written in the same transaction. |
| NFR-R4 | Deletion of students, service requests, or units with history shall be prevented or converted to "inactive" flags (soft delete). |
| NFR-R5 | Invalid dates (end before start, future dates where not allowed) shall be rejected by CHECK constraints or triggers. |

### 5.2 Security
| ID | Requirement |
|---|---|
| NFR-S1 | Access shall be controlled through MySQL users and roles (admin, officer, coordinator, analyst) with least-privilege grants. |
| NFR-S2 | Analysts shall have read-only access to reports and views and no access to base tables containing personal data beyond what reports need. |
| NFR-S3 | Passport numbers and contact details shall be masked in reports where full values are not needed. [ASSUMPTION A-05: masking is implemented with views.] |
| NFR-S4 | Application code (if any) shall use parameterized queries; no SQL shall be built by string concatenation with user input. |
| NFR-S5 | Personal data shall be handled according to the minimal-collection principle: only fields listed in FR-01 to FR-02 and FR-22 are stored. No medical results, no photos of passports. |

### 5.3 Performance
| ID | Requirement |
|---|---|
| NFR-P1 | The database shall be loaded with a generated test dataset of at least 50,000 students, 200,000 service requests, and 100,000 appointment bookings. |
| NFR-P2 | Common searches (student by number, requests by student, bookings by date) shall be benchmarked against a target of under 200 ms after indexing. The target is a benchmark goal, not an absolute guarantee. The actual results are reported for the test machine used by the team, and performance depends on that hardware and MySQL configuration. [ASSUMPTION A-06] |
| NFR-P3 | Indexing decisions shall be justified with `EXPLAIN` output before and after changes. |

### 5.4 Usability (for staff)
| ID | Requirement |
|---|---|
| NFR-U1 | Staff shall be able to use the system from MySQL Workbench or from a simple interface, if one is built. [QUESTION Q-06: Is a front-end application required, or is MySQL Workbench with stored procedures and views enough?] |
| NFR-U2 | Error messages from constraints and procedures shall be understandable (custom SIGNAL messages). |

### 5.5 Maintainability and documentation
| ID | Requirement |
|---|---|
| NFR-M1 | The database schema and scripts shall be versioned in the project folder with clear file names (stage-based). |
| NFR-M2 | Each table, constraint, and procedure shall be documented in the final report. |

### 5.6 Compatibility
| ID | Requirement |
|---|---|
| NFR-C1 | The system shall run on MySQL 8.0 or later with InnoDB as the default storage engine. |
| NFR-C2 | Character set shall be utf8mb4 so that Chinese and other non-Latin names are stored correctly. |

---

## 6. Business rules

Each rule has an ID so it can be traced to constraints, procedures, or tests in later stages.

| ID | Business rule | Enforcement (for later stages) |
|---|---|---|
| BR-01 | A student number is unique across the system. | UNIQUE key |
| BR-02 | A passport number plus nationality identifies a person; duplicates are rejected. | UNIQUE key |
| BR-03 | A service request must belong to exactly one student and one service category. | NOT NULL foreign keys |
| BR-04 | A status can change only along allowed transitions (e.g., Submitted → In Progress; In Progress → Completed; Submitted → Cancelled). | Trigger or procedure check |
| BR-05 | Every status change creates one history record. | Procedure in one transaction |
| BR-06 | An appointment booking cannot exceed the slot capacity. | Procedure with row lock (SELECT ... FOR UPDATE) |
| BR-07 | A student has at most one active medical check-up booking per term. | Procedure check and/or trigger |
| BR-08 | A request cannot move to Completed while required checklist items (if FR-12 is in scope) are not received. | Procedure check |
| BR-09 | An insurance coverage end date must be after its start date. | CHECK constraint |
| BR-10 | A student must not have overlapping active insurance coverage periods. | Trigger or exclusion-style check in procedure |
| BR-11 | An accommodation assignment check-out date, if present, must be after the check-in date. | CHECK constraint |
| BR-12 | Accommodation assignments cannot exceed unit bed count on any date. | Procedure check |
| BR-13 | A permit expiry date must be after its issue date. | CHECK constraint |
| BR-14 | Staff who are inactive cannot be assigned new requests or bookings. | Procedure check |
| BR-15 | Service categories used by existing requests cannot be deleted; they can only be deactivated. | Foreign key RESTRICT and an active flag |
| BR-16 | Dates in the future are allowed for requested dates and appointments; the system does not allow backdating of new bookings. [ASSUMPTION A-07] | Enforced by the booking stored procedure (and a trigger as backup where practical). CHECK constraints alone cannot compare against the current date reliably. |

---

## 7. Main data requirements

This section lists the **data** the system must hold, without designing tables. Entity names are provisional and will be refined in Stage 2.

| Data group | Main data items | Source / owner | Volume estimate (test) |
|---|---|---|---|
| Student | student number, name, DOB, nationality, gender, passport number, email, phone, programme, faculty, level, enrolment date, expected end date, status | officer | 50,000 |
| Study status history | student, old status, new status, date, staff | officer | ~100,000 |
| Service category | code, name, description, active flag | admin | ~10 |
| Service request | student, category, requested date, status, responsible staff, note, reference number, deadline | officer | 200,000 |
| Status history | request, old status, new status, date/time, staff, reason | system | ~600,000 |
| Checklist item (if in scope) | request, item name, received flag, date | officer | ~500,000 |
| Appointment slot | service type, date, start/end time, clinic name, capacity | coordinator | ~3,000 |
| Booking | slot, student, status, booking date, outcome | officer | 100,000 |
| Permit record | student, permit type, reference, issue date, expiry date, recorded by | officer | ~20,000 |
| Insurance policy | student, insurer, policy number, start date, end date | officer | ~50,000 |
| Accommodation unit | building, room, bed count, unit type | admin | ~500 |
| Accommodation assignment | unit, student, check-in, check-out | officer | ~30,000 |
| Staff | staff number, name, role, department, active flag | admin | ~50 |
| Audit / login log | staff, time, event, result | system | optional |

---

## 8. Important use cases and basic workflows

### UC-01: Register a new international student (FR-01 to FR-04)
- **Actor:** Service Officer
- **Precondition:** Officer is logged in with officer role.
- **Basic flow:**
  1. Officer enters the student's personal and study information.
  2. System checks that the passport number and nationality are not already registered.
  3. System creates the student record with status "active".
  4. System records the officer who created it.
- **Alternative flow:** If a duplicate is found, the system shows the existing student number and does not create a new record.

### UC-02: Open a service request (FR-07 to FR-10)
- **Actor:** Service Officer
- **Basic flow:**
  1. Officer searches for the student.
  2. Officer selects an active service category.
  3. Officer enters the requested date and note.
  4. System creates the request with status "Submitted" and writes the first status history row.
- **Alternative flow:** Inactive categories are not shown for selection.

### UC-03: Change request status (FR-09, FR-10, FR-11, BR-04, BR-05)
- **Actor:** Service Officer
- **Basic flow:**
  1. Officer opens an open request.
  2. Officer selects the new status and enters a reason.
  3. System checks the transition is allowed (BR-04).
  4. System updates the status and inserts a history row in one transaction.
- **Alternative flow:** If the transition is not allowed, the system rejects it with a clear message and nothing is changed.

### UC-04: Book a medical check-up appointment (FR-15 to FR-18, BR-06, BR-07)
- **Actor:** Service Officer (booking), Appointment Coordinator (slots)
- **Basic flow:**
  1. Coordinator has already created slots with capacity.
  2. Officer selects a student and a slot with free capacity.
  3. System locks the slot row, checks the student has no other active booking this term, checks capacity.
  4. System creates the booking and increases the used count, all in one transaction.
- **Alternative flow 1:** Slot is full → booking refused; the officer is offered another slot.
- **Alternative flow 2:** Student already has an active booking this term → refused.
- **Alternative flow 3:** Two officers book the last seat at the same time → only one succeeds (test case TC-07).

### UC-05: Cancel an appointment booking (FR-18)
- **Actor:** Service Officer
- **Basic flow:** Officer selects the booking, enters a reason; system marks it cancelled and releases capacity in one transaction.

### UC-06: Record residence permit application and appointment (FR-20 to FR-22)
- **Actor:** Service Officer, Appointment Coordinator
- **Basic flow:**
  1. Officer opens a permit-category service request (UC-02).
  2. Coordinator creates or officer selects a permit appointment slot.
  3. Officer books the student (same rules as UC-04).
  4. When the permit is issued, officer records document metadata (type, issue date, expiry date).

### UC-07: Record insurance coverage (FR-25, FR-26, BR-09, BR-10)
- **Actor:** Service Officer
- **Basic flow:** Officer enters insurer, policy number, start and end dates. System rejects the record if it overlaps another active coverage period for the same student.

### UC-08: Generate office reports (FR-36, FR-37)
- **Actor:** Reporting Analyst
- **Basic flow:** Analyst runs a stored report or queries a view. Typical reports:
  1. Open service requests by category and status.
  2. Overdue requests (requested date passed, not completed).
  3. Appointment utilization by slot and clinic.
  4. Students with no active insurance on a given date.
  5. Permits expiring within 60 days.
  6. Accommodation occupancy by building on a given date.
  7. Officer workload (requests handled per staff member per month).
  8. Students with more than one request in the same category in the same term (possible duplicates).

### UC-09: Assign accommodation (FR-29, FR-30, BR-12)
- **Actor:** Service Officer
- **Basic flow:** Officer selects a student and a unit, enters check-in and optional check-out. System checks free beds for every date in the period, then writes the assignment in one transaction.
- **Alternative flow:** No free beds on one date → assignment refused with the first conflicting date shown.

---

## 9. Project scope

### 9.1 Included
- Modules A to G as listed in Section 4 (priority M items mandatory; S items planned; C items optional).
- A MySQL 8.x database with tables, constraints, indexes, views, stored procedures, triggers, and roles.
- Generated test data at the volumes in NFR-P1.
- Test scripts and performance measurements (before and after indexing).
- A demonstration using MySQL Workbench.
- The course report with the specific application case described in Section 8 (UC-04 and UC-08 as the main case study). [ASSUMPTION A-08]

### 9.2 Excluded
- Payments, fees, invoices, and bank integration.
- Integration with the ChinaMate mobile app or any other external system.
- Real or official data from any university. All data is synthetic.
- Scanned document storage, OCR, and image processing.
- Email, SMS, or push notifications (may be simulated with log tables).
- Electronic signatures and official approval workflows.
- Chinese government or university procedure compliance. The statuses and steps are simplified for the project.
- Multi-campus or multi-university support.
- Public web access for students.
- High-availability, replication, and backup automation (may be described in the report only).

---

## 10. Assumptions and limitations

### 10.1 Assumptions
| ID | Assumption |
|---|---|
| A-01 | Students do not log in to ISSM; they are data subjects only. |
| A-02 | External clinics and government offices are not system users; their results and decisions are entered by staff as text or dates. |
| A-03 | Request statuses (Submitted, In Progress, Completed, Cancelled, Rejected) are generic project statuses, not official procedure names. |
| A-04 | An academic "term" is a date range defined by the admin, not a university calendar pulled from an official source. |
| A-05 | Data masking is implemented through views and user privileges, not through application-level encryption. |
| A-06 | Performance results are measured on the team's own test machine with MySQL 8.x. Results are reported as measured, and the report documents the hardware and configuration. |
| A-07 | Bookings and new requests are created for present or future dates only. |
| A-08 | The course report's specific application case uses only the ISSM database and its own generated data. |
| A-09 | All personal data is fictional. No real passport numbers or real names are used. |
| A-10 | Currency, fees, and payment amounts are not stored. |

### 10.2 Limitations
- Medical and permit decisions are not made by the system; it only records them.
- Business rules are simplified and may differ from real university policies.
- The test environment is a single MySQL server; concurrency tests are simulated with two or more sessions.
- Only one language (English) is used in the interface and documentation; Chinese names are stored in utf8mb4 but not translated.
- The scope may be reduced if time is short (see priority levels in Section 4).

---

## 11. Acceptance criteria

The system is considered complete for this course project when all of the following are true.

| ID | Criterion | How it is checked |
|---|---|---|
| AC-01 | All M-priority functional requirements (FR-01 to FR-04, FR-07 to FR-10, FR-15 to FR-18, FR-20 to FR-22, FR-25, FR-26, FR-29, FR-30, FR-32 to FR-34, FR-36, FR-37) are implemented. | Checklist in the final report, with a test case for each. |
| AC-02 | At least 70% of S-priority requirements are implemented, and the rest are documented as future work. | Checklist. |
| AC-03 | All 16 business rules (BR-01 to BR-16) are enforced by at least one constraint, trigger, or procedure, and each has a test. | Test script with pass/fail output. |
| AC-04 | Concurrent booking test shows zero overbooking across at least 20 simultaneous attempts on a slot with limited capacity. | Two or more MySQL sessions; result recorded. |
| AC-05 | Database loaded with the test volumes in NFR-P1. | Row count report. |
| AC-06 | At least 8 reports (UC-08) and 2 views exist and return correct results on test data. | Query results compared with expected values. |
| AC-07 | Three or more MySQL roles exist with least-privilege grants; a test shows an analyst cannot update a student record. | Login test under each role. |
| AC-08 | Performance report shows `EXPLAIN` plans and timing before and after indexing for at least 5 queries. | Performance section in the report. |
| AC-09 | The electronic database file (MySQL dump or script set) can be restored on a clean MySQL 8.x server without errors. | Restore test on a clean server. |
| AC-10 | Requirement traceability: every FR and BR appears in the design, implementation, and test documents. | Traceability table in the final report. |

---

## 12. Open questions for the project owner

Please decide these before Stage 2. The analyst recommendation is shown for each.

| ID | Question | Options | Recommendation |
|---|---|---|---|
| Q-01 | Should a read-only student view be added? | — | **DECIDED: No.** Staff-only system; no student login. |
| Q-02 | Is the list of request statuses acceptable? | — | **DECIDED: Accepted** (Submitted, In Progress, Completed, Cancelled, Rejected). |
| Q-03 | Should the required-checklist feature (FR-12, BR-08) be included? | — | **DECIDED: Include if time allows.** Not a core implementation blocker; remains priority S. |
| Q-04 | For permits (FR-24), should overlapping records be rejected or only flagged? | — | **DECIDED: Reject** overlapping active permit records of the same type. FR-24 remains priority S. |
| Q-05 | Is MySQL's own logging enough for audit (FR-35)? | — | **DECIDED: Add an audit table** for important business actions. It does not automatically capture every failed MySQL login. |
| Q-06 | Is a front-end application required? | — | **DECIDED: No.** MySQL Workbench only, with procedures and views. |
| Q-07 | Which language should be used for the demo or test data generator? | — | **DECIDED: SQL for all database logic.** Python may be used only as a test-data generator if needed. |
| Q-08 | What is the official course deadline for each stage, and is the project individual or group? | — | **OPEN.** Project administration item; not yet confirmed. |
| Q-09 | Is the 200 ms target (NFR-P2) acceptable? | — | **DECIDED: Yes, as a benchmark goal.** Actual results are reported for the team's own machine, not guaranteed. |
| Q-10 | Does the course require a specific MySQL version? | — | **DECIDED: MySQL 8.0 or later** unless the lecturer specifies otherwise. |

**Additional technical decisions:**
- No-backdated-booking rule (BR-16) is enforced by a stored procedure or trigger.
- Synthetic test-data volumes (NFR-P1) are kept. Performance results depend on the test machine and must be documented as such.
- No requirements were silently added or removed in this revision.

---

## 13. Summary of the most important decisions

1. **Seven functional/supporting modules (A–G)** in five service areas, with payments, app integration, and document storage excluded. This keeps the project manageable while covering all required database skills.
2. **Service requests with a clear status history** are the central transactional workflow. This supports constraints, transactions, and audit.
3. **Capacity-based booking** for medical and permit appointments is the main concurrency case. It will be demonstrated with a test.
4. **Insurance and accommodation** are small modules that add date-range constraints and overlap rules.
5. **Four roles** (admin, officer, coordinator, analyst) implement least-privilege security.
6. **All data is synthetic** and no official procedures are claimed.

---

## 14. Next step

Please review this document, answer the open questions in Section 12 (or accept the recommendations), and confirm the scope in Section 0. Once approved, the project moves to **Stage 2: Conceptual Design**, which will produce the ER model based on these requirements.
