INTERNATIONAL STUDENT SERVICES MANAGEMENT SYSTEM (ISSM)
FINAL SUBMISSION PACKAGE

CONTENTS
01_Master_Database.sql             Master database SQL source.
02_Installer_issm_db.sql           Corrected installer for the issm_db schema.
03_Seed_599_Students.sql           Additional student test data; optional test-data script.
04_Generate_1200_Service_Requests.sql  Service-request test-data generator; optional.
05_Operational_Data_Seed.sql      Operational test data; optional.
06_Integrity_Validation.sql       Integrity validation queries.
07_Run_All_Tests.sql              Consolidated SQL test suite.
08_Automated_Test_Runner.ps1      PowerShell validation runner.
09_Validation_Report.txt          Captured automated test results.

IMPORTANT
- The validation report records 32 tests passed, 0 requiring review.
- The installer contains password placeholders. Replace them locally with strong passwords before running it. Do not include real passwords in a submitted copy.
- Optional seed scripts are test-data scripts, not safe to rerun on an already-populated database. Do not execute them against your completed database unless you intentionally reset and prepare a separate test schema.
- The PowerShell runner and SQL test suite validate data; they do not replace the project report or screenshots required by your lecturer.
- This package build performs static file checks only; it does not execute SQL or modify any MySQL database.
