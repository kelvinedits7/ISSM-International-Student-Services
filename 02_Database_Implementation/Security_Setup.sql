-- ============================================================
-- INTERNATIONAL STUDENT SERVICES MANAGEMENT SYSTEM
-- SECURITY CONFIGURATION
-- Database: issm_submission
-- MySQL Server: 8.0
--
-- IMPORTANT:
-- The four roles must already exist.
-- This script does not create accounts or passwords.
-- Run after importing ISSM_Database.sql.
-- ============================================================

USE issm_submission;

-- ============================================================
-- 1. ADMIN ROLE
-- ============================================================

GRANT EXECUTE ON PROCEDURE issm_submission.sp_assign_request TO 'role_admin'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.sp_book_appointment TO 'role_admin'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.sp_cancel_booking TO 'role_admin'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.sp_change_request_status TO 'role_admin'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.sp_create_category TO 'role_admin'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.sp_create_slot TO 'role_admin'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.sp_open_request TO 'role_admin'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.sp_record_outcome TO 'role_admin'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.sp_set_category_active TO 'role_admin'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.sp_update_student TO 'role_admin'@'%';

-- ============================================================
-- 2. OFFICER ROLE
-- ============================================================

GRANT EXECUTE ON PROCEDURE issm_submission.sp_assign_request TO 'role_officer'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.sp_book_appointment TO 'role_officer'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.sp_cancel_booking TO 'role_officer'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.sp_change_request_status TO 'role_officer'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.sp_open_request TO 'role_officer'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.sp_record_outcome TO 'role_officer'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.sp_update_student TO 'role_officer'@'%';

-- ============================================================
-- 3. COORDINATOR ROLE
-- Restricted column-level access to service_request
-- ============================================================

GRANT SELECT (
    assigned_staff_id,
    category_id,
    reference_no,
    request_id,
    requested_date,
    status,
    student_id
)
ON issm_submission.service_request
TO 'role_coordinator'@'%';

GRANT EXECUTE ON PROCEDURE issm_submission.sp_assign_request TO 'role_coordinator'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.sp_cancel_booking TO 'role_coordinator'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.sp_create_slot TO 'role_coordinator'@'%';

-- ============================================================
-- 4. ANALYST ROLE
-- Read-only access to approved masked and reporting views
-- ============================================================

GRANT SELECT ON issm_submission.v_overdue_requests TO 'role_analyst'@'%';
GRANT SELECT ON issm_submission.v_possible_duplicate_requests TO 'role_analyst'@'%';
GRANT SELECT ON issm_submission.v_request_masked TO 'role_analyst'@'%';
GRANT SELECT ON issm_submission.v_request_summary_by_category TO 'role_analyst'@'%';
GRANT SELECT ON issm_submission.v_slot_utilization TO 'role_analyst'@'%';
GRANT SELECT ON issm_submission.v_student_masked TO 'role_analyst'@'%';

GRANT EXECUTE ON PROCEDURE issm_submission.rpt_accommodation_occupancy TO 'role_analyst'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.rpt_officer_workload TO 'role_analyst'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.rpt_permits_expiring TO 'role_analyst'@'%';
GRANT EXECUTE ON PROCEDURE issm_submission.rpt_students_without_insurance TO 'role_analyst'@'%';

-- ============================================================
-- END OF SECURITY CONFIGURATION
-- ============================================================
