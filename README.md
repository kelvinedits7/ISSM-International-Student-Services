# International Student Services Management System (ISSM)

**Database Systems Course Project**

The International Student Services Management System (ISSM) is a relational database project designed to support the management of services provided to international students at a university.

The project focuses on database analysis, design, implementation, security, testing, and performance optimization using MySQL.

## Project Members

| Name | Student ID |
|---|---|
| DAKEY KELVIN KOJO | 202453083012 |
| IBRAHIM LANTEY MILLS | 202453083013 |

## Project Objectives

- Design a structured relational database for international student services.
- Implement database tables, relationships, views, stored procedures, and triggers.
- Maintain data integrity through primary keys, foreign keys, and constraints.
- Apply database security and access-control mechanisms.
- Test database functionality, reliability, and concurrency.
- Analyze and optimize database performance.

## Repository Structure

```text
ISSM-International-Student-Services/
│
├── Database_Design/
│   ├── Requirement Analysis
│   ├── Conceptual Design
│   ├── Logical Design
│   ├── Physical Design
│   └── ER Diagrams
│
├── 02_Database_Implementation/
│   ├── ISSM_Database.sql
│   ├── Security_Setup.sql
│   └── README.md
│
├── 03_Testing_and_Validation/
│   ├── Performance/
│   ├── Security/
│   ├── Installation/
│   └── Concurrency/
│
└── README.md
```

## Database Technologies

- **Database Management System:** MySQL
- **Version:** MySQL 8.0.46
- **Database:** ISSM
- **Database Design Tool:** MySQL Workbench

## Database Components

The implemented database includes:

- 16 tables
- 6 views
- 23 stored procedures
- 22 triggers
- 47 foreign-key constraints

The database contains sample data for testing and demonstration purposes.

## Testing and Validation

The project includes testing and supporting evidence covering:

1. **Performance Testing:** Query execution analysis and database optimization.
2. **Security Testing:** Database permissions and access-control verification.
3. **Installation Testing:** Database setup and validation.
4. **Concurrency Testing:** Appointment booking and concurrent transaction handling.

## Database Installation

1. Install MySQL Server 8.0.46 or a compatible MySQL 8.0 environment.
2. Open MySQL Workbench and connect to your MySQL server.
3. Open `ISSM_Database.sql` from the `02_Database_Implementation` folder.
4. Execute the SQL script to create and populate the database.
5. Review `Security_Setup.sql` for the database permission configuration.

Refer to the testing and validation folder for additional supporting evidence.

## Project Repository

GitHub: https://github.com/kelvinedits7/ISSM-International-Student-Services

---

**Course:** Database Systems  
**Project:** International Student Services Management System (ISSM)
