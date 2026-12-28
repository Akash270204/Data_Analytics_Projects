CREATE DATABASE PatientReadmissionDB;
USE PatientReadmissionDB;

SELECT COUNT(*) 
FROM dbo.diabetic_data_raw;

SELECT TOP 10 *
FROM dbo.diabetic_data_raw;

SELECT COLUMN_NAME, DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'diabetic_data_raw';

SELECT DISTINCT readmitted
FROM dbo.diabetic_data_raw;

SELECT DISTINCT age
FROM dbo.diabetic_data_raw;

SELECT DISTINCT payer_code
FROM dbo.diabetic_data_raw;

SELECT DISTINCT discharge_disposition_id
FROM dbo.diabetic_data_raw;

SELECT 
    COUNT(*) AS total_rows,
    COUNT(DISTINCT encounter_id) AS unique_encounters
FROM dbo.diabetic_data_raw;

SELECT 
    COUNT(*) AS total_rows,
    SUM(CASE WHEN race = '?' THEN 1 ELSE 0 END) AS missing_race
FROM dbo.diabetic_data_raw;

SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT encounter_id) AS unique_encounters,
    COUNT(*) - COUNT(DISTINCT encounter_id) AS duplicate_encounters
FROM dbo.diabetic_data_raw;

SELECT
    encounter_id,
    COUNT(*) AS duplicate_count
FROM dbo.diabetic_data_raw
GROUP BY encounter_id
HAVING COUNT(*) > 1;

SELECT
    COUNT(*) AS total_rows,

    SUM(CASE WHEN race = '?' OR race IS NULL
        THEN 1 ELSE 0 END) AS missing_race,

    SUM(CASE WHEN payer_code = '?' OR payer_code IS NULL
        THEN 1 ELSE 0 END) AS missing_payer,

    SUM(CASE WHEN medical_specialty = '?' OR medical_specialty IS NULL
        THEN 1 ELSE 0 END) AS missing_medical_specialty,

    SUM(CASE WHEN gender = '?' OR gender IS NULL
        THEN 1 ELSE 0 END) AS missing_gender,

    SUM(CASE WHEN diag_1 = '?' OR diag_1 IS NULL
        THEN 1 ELSE 0 END) AS missing_diag_1,

    SUM(CASE WHEN diag_2 = '?' OR diag_2 IS NULL
        THEN 1 ELSE 0 END) AS missing_diag_2,

    SUM(CASE WHEN diag_3 = '?' OR diag_3 IS NULL
        THEN 1 ELSE 0 END) AS missing_diag_3

FROM dbo.diabetic_data_raw;

SELECT
    readmitted,
    COUNT(*) AS total_patients
FROM dbo.diabetic_data_raw
GROUP BY readmitted
ORDER BY readmitted;

SELECT
    age,
    COUNT(*) AS total_records
FROM dbo.diabetic_data_raw
GROUP BY age
ORDER BY age;

SELECT 
    COLUMN_NAME,
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'diabetic_data_raw'
AND COLUMN_NAME IN (
    'time_in_hospital',
    'num_lab_procedures',
    'number_inpatient',
    'number_emergency',
    'number_outpatient'
);

SELECT
    MIN(time_in_hospital) AS min_hospital_days,
    MAX(time_in_hospital) AS max_hospital_days,

    MIN(num_lab_procedures) AS min_lab_procedures,
    MAX(num_lab_procedures) AS max_lab_procedures,

    MIN(number_inpatient) AS min_inpatient,
    MAX(number_inpatient) AS max_inpatient,

    MIN(CAST(number_emergency AS INT)) AS min_emergency,
    MAX(CAST(number_emergency AS INT)) AS max_emergency,

    MIN(number_outpatient) AS min_outpatient,
    MAX(number_outpatient) AS max_outpatient

FROM dbo.diabetic_data_raw;

IF OBJECT_ID(
    'dbo.patient_readmission_analysis',
    'U'
) IS NOT NULL
BEGIN
    DROP TABLE dbo.patient_readmission_analysis;
END;

SELECT *
INTO dbo.patient_readmission_analysis
FROM dbo.diabetic_data_raw;

SELECT COUNT(*) AS raw_records
FROM dbo.diabetic_data_raw;

SELECT COUNT(*) AS analysis_records
FROM dbo.patient_readmission_analysis;

ALTER TABLE dbo.patient_readmission_analysis
ADD readmitted_30_days BIT NULL;

UPDATE dbo.patient_readmission_analysis
SET readmitted_30_days =
    CASE
        WHEN readmitted = '<30' THEN 1
        WHEN readmitted IN ('>30', 'NO') THEN 0
        ELSE NULL
    END;

SELECT
    readmitted,
    readmitted_30_days,
    COUNT(*) AS total_records
FROM dbo.patient_readmission_analysis
GROUP BY
    readmitted,
    readmitted_30_days
ORDER BY readmitted;

SELECT
    COUNT(*) AS total_encounters,

    SUM(CAST(readmitted_30_days AS INT))
        AS readmitted_within_30_days,

    CAST(
        100.0 * SUM(CAST(readmitted_30_days AS INT))
        / NULLIF(COUNT(readmitted_30_days), 0)
        AS DECIMAL(10,2)
    ) AS readmission_rate_percentage

FROM dbo.patient_readmission_analysis;

ALTER TABLE dbo.patient_readmission_analysis
ADD age_group VARCHAR(20) NULL;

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



SELECT
    age_group,
    COUNT(*) AS total_patients,

    SUM(CAST(readmitted_30_days AS INT))
        AS readmitted_patients,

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


ALTER TABLE dbo.patient_readmission_analysis
ADD previous_admission_group VARCHAR(50) NULL;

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

SELECT
    previous_admission_group,
    COUNT(*) AS total_encounters,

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

ALTER TABLE dbo.patient_readmission_analysis
ADD diagnosis_group VARCHAR(30) NULL;

UPDATE dbo.patient_readmission_analysis
SET diagnosis_group =
    CASE
        WHEN diag_1 IS NULL
             OR LTRIM(RTRIM(diag_1)) IN ('', '?')
            THEN 'Unknown'

        WHEN TRY_CONVERT(
            DECIMAL(6,2),
            LTRIM(RTRIM(diag_1))
        ) IS NULL
            THEN 'Other'

        WHEN TRY_CONVERT(
            DECIMAL(6,2),
            LTRIM(RTRIM(diag_1))
        ) BETWEEN 390 AND 459
          OR TRY_CONVERT(
            DECIMAL(6,2),
            LTRIM(RTRIM(diag_1))
        ) BETWEEN 785 AND 785.99
            THEN 'Circulatory'

        WHEN TRY_CONVERT(
            DECIMAL(6,2),
            LTRIM(RTRIM(diag_1))
        ) BETWEEN 460 AND 519
          OR TRY_CONVERT(
            DECIMAL(6,2),
            LTRIM(RTRIM(diag_1))
        ) BETWEEN 786 AND 786.99
            THEN 'Respiratory'

        WHEN TRY_CONVERT(
            DECIMAL(6,2),
            LTRIM(RTRIM(diag_1))
        ) BETWEEN 520 AND 579
          OR TRY_CONVERT(
            DECIMAL(6,2),
            LTRIM(RTRIM(diag_1))
        ) BETWEEN 787 AND 787.99
            THEN 'Digestive'

        WHEN TRY_CONVERT(
            DECIMAL(6,2),
            LTRIM(RTRIM(diag_1))
        ) BETWEEN 250 AND 250.99
            THEN 'Diabetes'

        WHEN TRY_CONVERT(
            DECIMAL(6,2),
            LTRIM(RTRIM(diag_1))
        ) BETWEEN 580 AND 629
          OR TRY_CONVERT(
            DECIMAL(6,2),
            LTRIM(RTRIM(diag_1))
        ) BETWEEN 788 AND 788.99
            THEN 'Genitourinary'

        WHEN TRY_CONVERT(
            DECIMAL(6,2),
            LTRIM(RTRIM(diag_1))
        ) BETWEEN 140 AND 239
            THEN 'Neoplasms'

        WHEN TRY_CONVERT(
            DECIMAL(6,2),
            LTRIM(RTRIM(diag_1))
        ) BETWEEN 710 AND 739
            THEN 'Musculoskeletal'

        WHEN TRY_CONVERT(
            DECIMAL(6,2),
            LTRIM(RTRIM(diag_1))
        ) BETWEEN 800 AND 999
            THEN 'Injury'

        ELSE 'Other'
    END;

SELECT
    diagnosis_group,
    COUNT(*) AS total_encounters,

    CAST(
        100.0 * SUM(CAST(readmitted_30_days AS INT))
        / NULLIF(COUNT(readmitted_30_days), 0)
        AS DECIMAL(10,2)
    ) AS readmission_rate

FROM dbo.patient_readmission_analysis
GROUP BY diagnosis_group
ORDER BY total_encounters DESC;

ALTER TABLE dbo.patient_readmission_analysis
ADD discharge_type VARCHAR(40) NULL;

UPDATE dbo.patient_readmission_analysis
SET discharge_type =
    CASE
        WHEN discharge_disposition_id IN (1, 6, 8, 13)
            THEN 'Home'

        WHEN discharge_disposition_id IN
            (2, 9, 10, 15, 16, 17)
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

SELECT
    discharge_type,
    COUNT(*) AS total_encounters,

    CAST(
        100.0 * SUM(CAST(readmitted_30_days AS INT))
        / NULLIF(COUNT(readmitted_30_days), 0)
        AS DECIMAL(10,2)
    ) AS readmission_rate

FROM dbo.patient_readmission_analysis
GROUP BY discharge_type
ORDER BY total_encounters DESC;


ALTER TABLE dbo.patient_readmission_analysis
ADD insurance_type VARCHAR(30) NULL;


UPDATE dbo.patient_readmission_analysis
SET insurance_type =
    CASE
        WHEN payer_code = 'MC'
            THEN 'Medicare'

        WHEN payer_code = 'MD'
            THEN 'Medicaid'

        WHEN payer_code = 'SP'
            THEN 'Self Pay'

        WHEN payer_code IS NULL
             OR LTRIM(RTRIM(payer_code)) IN ('', '?')
            THEN 'Other/Unknown'

        ELSE 'Other/Unknown'
    END;

SELECT
    payer_code,
    COUNT(*) AS total_records
FROM dbo.patient_readmission_analysis
GROUP BY payer_code
ORDER BY total_records DESC;

SELECT
    insurance_type,
    COUNT(*) AS total_encounters,

    CAST(
        100.0 * SUM(CAST(readmitted_30_days AS INT))
        / NULLIF(COUNT(readmitted_30_days), 0)
        AS DECIMAL(10,2)
    ) AS readmission_rate

FROM dbo.patient_readmission_analysis
GROUP BY insurance_type
ORDER BY total_encounters DESC;


IF OBJECT_ID(
    'dbo.patient_readmission_final',
    'U'
) IS NOT NULL
BEGIN
    DROP TABLE dbo.patient_readmission_final;
END;

SELECT
    encounter_id,
    patient_nbr,

    -- Patient information
    age_group,
    gender,
    race,

    -- Diagnosis information
    diagnosis_group,

    -- Insurance information
    insurance_type,

    -- Previous admission information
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

ALTER TABLE dbo.patient_readmission_final
ADD
    risk_score DECIMAL(5,2) NULL,
    risk_segment VARCHAR(20) NULL;

SELECT *
FROM dbo.patient_readmission_final;

SELECT
    COUNT(*) AS total_final_records,
    COUNT(DISTINCT encounter_id) AS unique_encounters
FROM dbo.patient_readmission_final;

SELECT
    readmitted_30_days,
    COUNT(*) AS total_records
FROM dbo.patient_readmission_final
GROUP BY readmitted_30_days;

SELECT
    SUM(CASE WHEN encounter_id IS NULL
        THEN 1 ELSE 0 END) AS missing_encounter_id,

    SUM(CASE WHEN age_group IS NULL
        THEN 1 ELSE 0 END) AS missing_age_group,

    SUM(CASE WHEN diagnosis_group IS NULL
        THEN 1 ELSE 0 END) AS missing_diagnosis_group,

    SUM(CASE WHEN insurance_type IS NULL
        THEN 1 ELSE 0 END) AS missing_insurance_type,

    SUM(CASE WHEN discharge_type IS NULL
        THEN 1 ELSE 0 END) AS missing_discharge_type,

    SUM(CASE WHEN readmitted_30_days IS NULL
        THEN 1 ELSE 0 END) AS missing_readmission_flag

FROM dbo.patient_readmission_final;

SELECT 'Raw Table' AS table_name,
       COUNT(*) AS total_records
FROM dbo.diabetic_data_raw

UNION ALL

SELECT 'Analysis Table',
       COUNT(*)
FROM dbo.patient_readmission_analysis

UNION ALL

SELECT 'Final Table',
       COUNT(*)
FROM dbo.patient_readmission_final;


SELECT COUNT(*) AS raw_total_records
FROM dbo.diabetic_data_raw;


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

EXEC sp_help 'dbo.patient_readmission_final';


SELECT
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dbo'
  AND TABLE_NAME = 'diabetic_data_raw'
  AND COLUMN_NAME = 'number_emergency';

ALTER TABLE dbo.patient_readmission_analysis
ALTER COLUMN number_emergency TINYINT NULL;

ALTER TABLE dbo.patient_readmission_final
ALTER COLUMN number_emergency TINYINT NULL;

SELECT
    gender,
    LEN(gender) AS character_length,
    COUNT(*) AS total_records
FROM dbo.patient_readmission_analysis
GROUP BY gender
ORDER BY character_length DESC;

ALTER TABLE dbo.patient_readmission_analysis
ALTER COLUMN gender VARCHAR(20) NULL;

ALTER TABLE dbo.patient_readmission_final
ALTER COLUMN gender VARCHAR(20) NULL;

ALTER TABLE dbo.patient_readmission_analysis
ALTER COLUMN race VARCHAR(30) NULL;

ALTER TABLE dbo.patient_readmission_analysis
ALTER COLUMN readmitted VARCHAR(3) NULL;

ALTER TABLE dbo.patient_readmission_final
ALTER COLUMN race VARCHAR(30) NULL;

ALTER TABLE dbo.patient_readmission_final
ALTER COLUMN readmitted VARCHAR(3) NULL;

SELECT
    TABLE_NAME,
    COLUMN_NAME,
    DATA_TYPE,
    CHARACTER_MAXIMUM_LENGTH
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dbo'
AND TABLE_NAME IN (
    'patient_readmission_analysis',
    'patient_readmission_final'
)
AND COLUMN_NAME IN (
    'gender',
    'race',
    'readmitted'
)
ORDER BY TABLE_NAME, COLUMN_NAME;


SELECT
    COUNT(*) AS total_records,

    SUM(CASE WHEN encounter_id IS NULL
        THEN 1 ELSE 0 END) AS missing_encounter_id,

    SUM(CASE WHEN patient_nbr IS NULL
        THEN 1 ELSE 0 END) AS missing_patient_nbr,

    SUM(CASE WHEN age_group IS NULL
        THEN 1 ELSE 0 END) AS missing_age_group,

    SUM(CASE WHEN gender IS NULL
        THEN 1 ELSE 0 END) AS missing_gender,

    SUM(CASE WHEN diagnosis_group IS NULL
        THEN 1 ELSE 0 END) AS missing_diagnosis,

    SUM(CASE WHEN readmitted_30_days IS NULL
        THEN 1 ELSE 0 END) AS missing_readmission_flag

FROM dbo.patient_readmission_final;


SELECT age_group, COUNT(*) AS total
FROM dbo.patient_readmission_final
GROUP BY age_group;

SELECT diagnosis_group, COUNT(*) AS total
FROM dbo.patient_readmission_final
GROUP BY diagnosis_group
ORDER BY total DESC;

SELECT insurance_type, COUNT(*) AS total
FROM dbo.patient_readmission_final
GROUP BY insurance_type
ORDER BY total DESC;

SELECT
    readmitted,
    readmitted_30_days,
    COUNT(*) AS total
FROM dbo.patient_readmission_final
GROUP BY readmitted, readmitted_30_days
ORDER BY readmitted;

SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT encounter_id) AS unique_encounters
FROM dbo.patient_readmission_final;

SELECT
    number_emergency,
    COUNT(*) AS total_records
FROM dbo.diabetic_data_raw
GROUP BY number_emergency
ORDER BY number_emergency;

SELECT
    COUNT(*) AS total_rows,
    COUNT(encounter_id) AS non_null_encounters,
    COUNT(DISTINCT encounter_id) AS unique_encounters
FROM dbo.diabetic_data_raw;

SELECT
    encounter_id,
    COUNT(*) AS duplicate_count
FROM dbo.patient_readmission_final
GROUP BY encounter_id
HAVING COUNT(*) > 1;


SELECT
    number_emergency,
    COUNT(*) AS total_records
FROM dbo.diabetic_data_raw
GROUP BY number_emergency;

SELECT
    COUNT(*) AS total_rows,
    COUNT(encounter_id) AS non_null_ids,
    COUNT(DISTINCT encounter_id) AS unique_ids
FROM dbo.patient_readmission_final;

--ALTER TABLE dbo.patient_readmission_final
--ALTER COLUMN encounter_id INT NOT NULL;

--ALTER TABLE dbo.patient_readmission_final
--ADD CONSTRAINT PK_patient_readmission_final
--PRIMARY KEY (encounter_id);

SELECT
    COUNT(*) AS total_records,
    COUNT(encounter_id) AS non_null_encounters,
    SUM(
        CASE WHEN encounter_id IS NULL
        THEN 1 ELSE 0 END
    ) AS null_encounters
FROM dbo.patient_readmission_final;

SELECT *
FROM dbo.patient_readmission_final
WHERE encounter_id IS NULL;

SELECT
    encounter_id,
    COUNT(*) AS duplicate_count
FROM dbo.patient_readmission_final
GROUP BY encounter_id
HAVING COUNT(*) > 1;

ALTER TABLE dbo.patient_readmission_final
ALTER COLUMN encounter_id INT NOT NULL;

ALTER TABLE dbo.patient_readmission_final
ADD CONSTRAINT PK_patient_readmission_final
PRIMARY KEY (encounter_id);

EXEC sp_help 'dbo.patient_readmission_final';


SELECT
    TABLE_NAME,
    COLUMN_NAME,
    DATA_TYPE,
    CHARACTER_MAXIMUM_LENGTH,
    IS_NULLABLE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dbo'
AND TABLE_NAME IN (
    'diabetic_data_raw',
    'patient_readmission_analysis',
    'patient_readmission_final'
)
AND COLUMN_NAME IN (
    'encounter_id',
    'number_emergency',
    'number_inpatient',
    'number_outpatient',
    'readmitted',
    'readmitted_30_days'
)
ORDER BY COLUMN_NAME, TABLE_NAME;


ALTER TABLE dbo.diabetic_data_raw
ALTER COLUMN number_emergency TINYINT NULL;

ALTER TABLE dbo.patient_readmission_analysis
ALTER COLUMN number_emergency TINYINT NULL;

ALTER TABLE dbo.patient_readmission_final
ALTER COLUMN number_emergency TINYINT NULL;

SELECT
    TABLE_NAME,
    COLUMN_NAME,
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE COLUMN_NAME = 'number_emergency'
AND TABLE_NAME IN (
    'diabetic_data_raw',
    'patient_readmission_analysis',
    'patient_readmission_final'
);

SELECT * FROM dbo.patient_readmission_final;
