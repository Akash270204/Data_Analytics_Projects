/* ============================================================
   PATIENT READMISSION ANALYSIS
   SQL SERVER PROJECT
   Workflow:
   01. Database Setup
   02. Raw Data Validation
   03. Create Analysis Table
   04. Create 30-Day Readmission Flag
   05. Create Business Categories
   06. Create Final Power BI Table
   07. Final Validation

   IMPORTANT:
   - Keep dbo.diabetic_data_raw unchanged.
   - number_emergency must be imported as a numeric type, not BIT.
   - If the raw table was already imported with BIT, re-import the CSV
     with number_emergency mapped to TINYINT/INT before continuing.
   ============================================================ */


/* ============================================================
   01. DATABASE SETUP
   ============================================================ */

CREATE DATABASE PatientReadmissionDB;
GO

USE PatientReadmissionDB;
GO


/* ============================================================
   02. RAW DATA VALIDATION
   Purpose: Confirm that the raw CSV was imported correctly.
   ============================================================ */

/* 02.1 Check total records */
SELECT COUNT(*) AS total_records
FROM dbo.diabetic_data_raw;


/* 02.2 Preview the raw data */
SELECT TOP 10 *
FROM dbo.diabetic_data_raw;


/* 02.3 Check column names and data types */
SELECT
    COLUMN_NAME,
    DATA_TYPE,
    CHARACTER_MAXIMUM_LENGTH,
    IS_NULLABLE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dbo'
  AND TABLE_NAME = 'diabetic_data_raw'
ORDER BY ORDINAL_POSITION;


/* 02.4 Check whether encounter_id is unique */
SELECT
    COUNT(*) AS total_rows,
    COUNT(encounter_id) AS non_null_encounters,
    COUNT(DISTINCT encounter_id) AS unique_encounters,
    COUNT(*) - COUNT(DISTINCT encounter_id) AS duplicate_encounters
FROM dbo.diabetic_data_raw;


/* 02.5 Show duplicate encounter IDs, if any */
SELECT
    encounter_id,
    COUNT(*) AS duplicate_count
FROM dbo.diabetic_data_raw
GROUP BY encounter_id
HAVING COUNT(*) > 1;


/* 02.6 Check missing/unknown values in important columns */
SELECT
    COUNT(*) AS total_records,

    SUM(CASE WHEN race IS NULL OR LTRIM(RTRIM(race)) IN ('', '?')
             THEN 1 ELSE 0 END) AS missing_race,

    SUM(CASE WHEN payer_code IS NULL OR LTRIM(RTRIM(payer_code)) IN ('', '?')
             THEN 1 ELSE 0 END) AS missing_payer,

    SUM(CASE WHEN medical_specialty IS NULL OR LTRIM(RTRIM(medical_specialty)) IN ('', '?')
             THEN 1 ELSE 0 END) AS missing_medical_specialty,

    SUM(CASE WHEN gender IS NULL OR LTRIM(RTRIM(gender)) IN ('', '?')
             THEN 1 ELSE 0 END) AS missing_gender,

    SUM(CASE WHEN diag_1 IS NULL OR LTRIM(RTRIM(diag_1)) IN ('', '?')
             THEN 1 ELSE 0 END) AS missing_diag_1,

    SUM(CASE WHEN diag_2 IS NULL OR LTRIM(RTRIM(diag_2)) IN ('', '?')
             THEN 1 ELSE 0 END) AS missing_diag_2,

    SUM(CASE WHEN diag_3 IS NULL OR LTRIM(RTRIM(diag_3)) IN ('', '?')
             THEN 1 ELSE 0 END) AS missing_diag_3
FROM dbo.diabetic_data_raw;


/* 02.7 Understand the readmission target */
SELECT
    readmitted,
    COUNT(*) AS total_records
FROM dbo.diabetic_data_raw
GROUP BY readmitted
ORDER BY readmitted;


/* 02.8 Understand age categories */
SELECT
    age,
    COUNT(*) AS total_records
FROM dbo.diabetic_data_raw
GROUP BY age
ORDER BY age;


/* 02.9 Check important numeric columns and their data types */
SELECT
    COLUMN_NAME,
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dbo'
  AND TABLE_NAME = 'diabetic_data_raw'
  AND COLUMN_NAME IN (
      'time_in_hospital',
      'num_lab_procedures',
      'number_inpatient',
      'number_emergency',
      'number_outpatient'
  )
ORDER BY ORDINAL_POSITION;


/* 02.10 Check numeric ranges */
SELECT
    MIN(time_in_hospital) AS min_hospital_days,
    MAX(time_in_hospital) AS max_hospital_days,

    MIN(num_lab_procedures) AS min_lab_procedures,
    MAX(num_lab_procedures) AS max_lab_procedures,

    MIN(number_inpatient) AS min_inpatient,
    MAX(number_inpatient) AS max_inpatient,

    MIN(number_emergency) AS min_emergency,
    MAX(number_emergency) AS max_emergency,

    MIN(number_outpatient) AS min_outpatient,
    MAX(number_outpatient) AS max_outpatient
FROM dbo.diabetic_data_raw;


/* ============================================================
   03. CREATE ANALYSIS TABLE
   Purpose: Make a working copy while preserving the raw table.
   ============================================================ */

IF OBJECT_ID('dbo.patient_readmission_analysis', 'U') IS NOT NULL
    DROP TABLE dbo.patient_readmission_analysis;
GO

SELECT *
INTO dbo.patient_readmission_analysis
FROM dbo.diabetic_data_raw;
GO


/* 03.1 Confirm raw and analysis tables have the same row count */
SELECT 'Raw Table' AS table_name, COUNT(*) AS total_records
FROM dbo.diabetic_data_raw

UNION ALL

SELECT 'Analysis Table', COUNT(*)
FROM dbo.patient_readmission_analysis;


/* ============================================================
   04. CREATE 30-DAY READMISSION FLAG
   Purpose: Convert readmitted into a business-friendly 0/1 flag.
   <30 = readmitted within 30 days
   >30 / NO = not readmitted within 30 days
   ============================================================ */

ALTER TABLE dbo.patient_readmission_analysis
ADD readmitted_30_days BIT NULL;
GO

UPDATE dbo.patient_readmission_analysis
SET readmitted_30_days =
    CASE
        WHEN readmitted = '<30' THEN 1
        WHEN readmitted IN ('>30', 'NO') THEN 0
        ELSE NULL
    END;


/* 04.1 Validate the 30-day flag */
SELECT
    readmitted,
    readmitted_30_days,
    COUNT(*) AS total_records
FROM dbo.patient_readmission_analysis
GROUP BY readmitted, readmitted_30_days
ORDER BY readmitted;


/* 04.2 Calculate overall 30-day readmission rate */
SELECT
    COUNT(*) AS total_encounters,
    SUM(CAST(readmitted_30_days AS INT)) AS readmitted_within_30_days,
    CAST(
        100.0 * SUM(CAST(readmitted_30_days AS INT))
        / NULLIF(COUNT(readmitted_30_days), 0)
        AS DECIMAL(10,2)
    ) AS readmission_rate_percentage
FROM dbo.patient_readmission_analysis;


/* ============================================================
   05. CREATE BUSINESS CATEGORIES
   ============================================================ */

/* 05.1 Create age groups */
ALTER TABLE dbo.patient_readmission_analysis
ADD age_group VARCHAR(20) NULL;
GO

UPDATE dbo.patient_readmission_analysis
SET age_group =
    CASE
        WHEN age IN ('[0-10)', '[10-20)', '[20-30)')
            THEN 'Under 30'
        WHEN age IN ('[30-40)', '[40-50)')
            THEN '30-49'
        WHEN age IN ('[50-60)', '[60-70)')
            THEN '50-69'
        WHEN age IN ('[70-80)', '[80-90)', '[90-100)')
            THEN '70+'
        ELSE 'Unknown'
    END;


/* 05.2 Analyze readmission by age group */
SELECT
    age_group,
    COUNT(*) AS total_encounters,
    SUM(CAST(readmitted_30_days AS INT)) AS readmitted_patients,
    CAST(
        100.0 * SUM(CAST(readmitted_30_days AS INT))
        / NULLIF(COUNT(readmitted_30_days), 0)
        AS DECIMAL(10,2)
    ) AS readmission_rate
FROM dbo.patient_readmission_analysis
GROUP BY age_group
ORDER BY
    CASE age_group
        WHEN 'Under 30' THEN 1
        WHEN '30-49' THEN 2
        WHEN '50-69' THEN 3
        WHEN '70+' THEN 4
        ELSE 5
    END;


/* 05.3 Create previous-admission groups */
ALTER TABLE dbo.patient_readmission_analysis
ADD previous_admission_group VARCHAR(50) NULL;
GO

UPDATE dbo.patient_readmission_analysis
SET previous_admission_group =
    CASE
        WHEN number_inpatient = 0
            THEN 'No Previous Admission'
        WHEN number_inpatient = 1
            THEN '1 Previous Admission'
        WHEN number_inpatient BETWEEN 2 AND 3
            THEN '2-3 Previous Admissions'
        WHEN number_inpatient >= 4
            THEN '4+ Previous Admissions'
        ELSE 'Unknown'
    END;


/* 05.4 Analyze readmission by previous-admission group */
SELECT
    previous_admission_group,
    COUNT(*) AS total_encounters,
    SUM(CAST(readmitted_30_days AS INT)) AS readmitted_patients,
    CAST(
        100.0 * SUM(CAST(readmitted_30_days AS INT))
        / NULLIF(COUNT(readmitted_30_days), 0)
        AS DECIMAL(10,2)
    ) AS readmission_rate
FROM dbo.patient_readmission_analysis
GROUP BY previous_admission_group
ORDER BY
    CASE previous_admission_group
        WHEN 'No Previous Admission' THEN 1
        WHEN '1 Previous Admission' THEN 2
        WHEN '2-3 Previous Admissions' THEN 3
        WHEN '4+ Previous Admissions' THEN 4
        ELSE 5
    END;


/* 05.5 Create primary diagnosis groups
   Based on the first diagnosis (diag_1).
   Non-numeric/unknown values are grouped as Unknown/Other.
*/
ALTER TABLE dbo.patient_readmission_analysis
ADD diagnosis_group VARCHAR(30) NULL;
GO

UPDATE dbo.patient_readmission_analysis
SET diagnosis_group =
    CASE
        WHEN diag_1 IS NULL
             OR LTRIM(RTRIM(diag_1)) IN ('', '?')
            THEN 'Unknown'

        WHEN TRY_CONVERT(DECIMAL(6,2), LTRIM(RTRIM(diag_1))) IS NULL
            THEN 'Other'

        WHEN TRY_CONVERT(DECIMAL(6,2), LTRIM(RTRIM(diag_1))) BETWEEN 390 AND 459
          OR TRY_CONVERT(DECIMAL(6,2), LTRIM(RTRIM(diag_1))) BETWEEN 785 AND 785.99
            THEN 'Circulatory'

        WHEN TRY_CONVERT(DECIMAL(6,2), LTRIM(RTRIM(diag_1))) BETWEEN 460 AND 519
          OR TRY_CONVERT(DECIMAL(6,2), LTRIM(RTRIM(diag_1))) BETWEEN 786 AND 786.99
            THEN 'Respiratory'

        WHEN TRY_CONVERT(DECIMAL(6,2), LTRIM(RTRIM(diag_1))) BETWEEN 520 AND 579
          OR TRY_CONVERT(DECIMAL(6,2), LTRIM(RTRIM(diag_1))) BETWEEN 787 AND 787.99
            THEN 'Digestive'

        WHEN TRY_CONVERT(DECIMAL(6,2), LTRIM(RTRIM(diag_1))) BETWEEN 250 AND 250.99
            THEN 'Diabetes'

        WHEN TRY_CONVERT(DECIMAL(6,2), LTRIM(RTRIM(diag_1))) BETWEEN 580 AND 629
          OR TRY_CONVERT(DECIMAL(6,2), LTRIM(RTRIM(diag_1))) BETWEEN 788 AND 788.99
            THEN 'Genitourinary'

        WHEN TRY_CONVERT(DECIMAL(6,2), LTRIM(RTRIM(diag_1))) BETWEEN 140 AND 239
            THEN 'Neoplasms'

        WHEN TRY_CONVERT(DECIMAL(6,2), LTRIM(RTRIM(diag_1))) BETWEEN 710 AND 739
            THEN 'Musculoskeletal'

        WHEN TRY_CONVERT(DECIMAL(6,2), LTRIM(RTRIM(diag_1))) BETWEEN 800 AND 999
            THEN 'Injury'

        ELSE 'Other'
    END;


/* 05.6 Analyze readmission by diagnosis group */
SELECT
    diagnosis_group,
    COUNT(*) AS total_encounters,
    SUM(CAST(readmitted_30_days AS INT)) AS readmitted_patients,
    CAST(
        100.0 * SUM(CAST(readmitted_30_days AS INT))
        / NULLIF(COUNT(readmitted_30_days), 0)
        AS DECIMAL(10,2)
    ) AS readmission_rate
FROM dbo.patient_readmission_analysis
GROUP BY diagnosis_group
ORDER BY readmission_rate DESC;


/* 05.7 Create discharge-type groups */
ALTER TABLE dbo.patient_readmission_analysis
ADD discharge_type VARCHAR(40) NULL;
GO

UPDATE dbo.patient_readmission_analysis
SET discharge_type =
    CASE
        WHEN discharge_disposition_id IN (1, 6, 8, 13)
            THEN 'Home'

        WHEN discharge_disposition_id IN (2, 9, 10, 15, 16, 17)
            THEN 'Transfer'

        WHEN discharge_disposition_id IN
             (3, 4, 5, 14, 22, 23, 24, 27, 28, 29, 30)
            THEN 'Skilled Nursing / Facility'

        WHEN discharge_disposition_id IN (7, 12)
            THEN 'Other'

        WHEN discharge_disposition_id IN (11, 19, 20, 21)
            THEN 'Expired'

        WHEN discharge_disposition_id IN (18, 25, 26)
             OR discharge_disposition_id IS NULL
            THEN 'Unknown'

        ELSE 'Unknown'
    END;


/* 05.8 Analyze readmission by discharge type */
SELECT
    discharge_type,
    COUNT(*) AS total_encounters,
    SUM(CAST(readmitted_30_days AS INT)) AS readmitted_patients,
    CAST(
        100.0 * SUM(CAST(readmitted_30_days AS INT))
        / NULLIF(COUNT(readmitted_30_days), 0)
        AS DECIMAL(10,2)
    ) AS readmission_rate
FROM dbo.patient_readmission_analysis
GROUP BY discharge_type
ORDER BY readmission_rate DESC;


/* 05.9 Create insurance-type groups */
ALTER TABLE dbo.patient_readmission_analysis
ADD insurance_type VARCHAR(30) NULL;
GO

UPDATE dbo.patient_readmission_analysis
SET insurance_type =
    CASE
        WHEN payer_code = 'MC' THEN 'Medicare'
        WHEN payer_code = 'MD' THEN 'Medicaid'
        WHEN payer_code = 'SP' THEN 'Self Pay'
        WHEN payer_code IS NULL
             OR LTRIM(RTRIM(payer_code)) IN ('', '?')
            THEN 'Other/Unknown'
        ELSE 'Other/Unknown'
    END;


/* 05.10 Analyze readmission by insurance type */
SELECT
    insurance_type,
    COUNT(*) AS total_encounters,
    SUM(CAST(readmitted_30_days AS INT)) AS readmitted_patients,
    CAST(
        100.0 * SUM(CAST(readmitted_30_days AS INT))
        / NULLIF(COUNT(readmitted_30_days), 0)
        AS DECIMAL(10,2)
    ) AS readmission_rate
FROM dbo.patient_readmission_analysis
GROUP BY insurance_type
ORDER BY readmission_rate DESC;


/* ============================================================
   06. CREATE FINAL POWER BI TABLE
   Purpose: Create a clean, business-ready table for Power BI.
   ============================================================ */

IF OBJECT_ID('dbo.patient_readmission_final', 'U') IS NOT NULL
    DROP TABLE dbo.patient_readmission_final;
GO

SELECT
    encounter_id,
    patient_nbr,

    -- Patient information
    age_group,
    gender,
    race,

    -- Diagnosis
    diagnosis_group,

    -- Insurance
    insurance_type,

    -- Previous healthcare utilization
    previous_admission_group,
    number_inpatient,
    number_emergency,
    number_outpatient,

    -- Hospital information
    discharge_type,
    time_in_hospital,

    -- Readmission target
    readmitted,
    readmitted_30_days

INTO dbo.patient_readmission_final
FROM dbo.patient_readmission_analysis;
GO


/* ============================================================
   07. FINAL DATA VALIDATION
   ============================================================ */

/* 07.1 Check final row count and unique encounters */
SELECT
    COUNT(*) AS total_final_records,
    COUNT(DISTINCT encounter_id) AS unique_encounters
FROM dbo.patient_readmission_final;


/* 07.2 Check duplicate encounter IDs */
SELECT
    encounter_id,
    COUNT(*) AS duplicate_count
FROM dbo.patient_readmission_final
GROUP BY encounter_id
HAVING COUNT(*) > 1;


/* 07.3 Check missing values in important final fields */
SELECT
    COUNT(*) AS total_records,

    SUM(CASE WHEN encounter_id IS NULL THEN 1 ELSE 0 END)
        AS missing_encounter_id,

    SUM(CASE WHEN patient_nbr IS NULL THEN 1 ELSE 0 END)
        AS missing_patient_nbr,

    SUM(CASE WHEN age_group IS NULL THEN 1 ELSE 0 END)
        AS missing_age_group,

    SUM(CASE WHEN gender IS NULL THEN 1 ELSE 0 END)
        AS missing_gender,

    SUM(CASE WHEN diagnosis_group IS NULL THEN 1 ELSE 0 END)
        AS missing_diagnosis_group,

    SUM(CASE WHEN insurance_type IS NULL THEN 1 ELSE 0 END)
        AS missing_insurance_type,

    SUM(CASE WHEN discharge_type IS NULL THEN 1 ELSE 0 END)
        AS missing_discharge_type,

    SUM(CASE WHEN readmitted_30_days IS NULL THEN 1 ELSE 0 END)
        AS missing_readmission_flag

FROM dbo.patient_readmission_final;


/* 07.4 Validate readmission flag */
SELECT
    readmitted,
    readmitted_30_days,
    COUNT(*) AS total_records
FROM dbo.patient_readmission_final
GROUP BY readmitted, readmitted_30_days
ORDER BY readmitted;


/* 07.5 Final overall 30-day readmission KPI */
SELECT
    COUNT(*) AS total_encounters,
    SUM(CAST(readmitted_30_days AS INT))
        AS readmitted_within_30_days,
    CAST(
        100.0 * SUM(CAST(readmitted_30_days AS INT))
        / NULLIF(COUNT(readmitted_30_days), 0)
        AS DECIMAL(10,2)
    ) AS readmission_rate
FROM dbo.patient_readmission_final;


/* 07.6 Final table structure */
SELECT
    COLUMN_NAME,
    DATA_TYPE,
    CHARACTER_MAXIMUM_LENGTH,
    IS_NULLABLE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dbo'
  AND TABLE_NAME = 'patient_readmission_final'
ORDER BY ORDINAL_POSITION;


/* 07.7 Final preview - this is the table to connect to Power BI */
SELECT TOP 20 *
FROM dbo.patient_readmission_final
ORDER BY encounter_id;
