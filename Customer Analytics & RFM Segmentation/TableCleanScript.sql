--CREATE DATABASE EcommerceCustomerAnalytics;
USE EcommerceCustomerAnalytics;

select * FROM dbo.[Year 2009-2010];
select * FROM dbo.[Year 2010-2011];


SELECT COUNT(*) AS Rows_2009_2010 FROM dbo.[Year 2009-2010];
SELECT COUNT(*) AS Rows_2010_2011 FROM dbo.[Year 2010-2011];
----raw
--SELECT '2009-2010' AS tbl, COUNT(*) AS total_rows,
--       MIN(COALESCE(TRY_CONVERT(datetime2,InvoiceDate,120), TRY_CONVERT(datetime2,InvoiceDate,105))) AS first_date,
--       MAX(COALESCE(TRY_CONVERT(datetime2,InvoiceDate,120), TRY_CONVERT(datetime2,InvoiceDate,105))) AS last_date
--FROM dbo.[Year 2009-2010]
--UNION ALL
--SELECT '2010-2011', COUNT(*),
--       MIN(COALESCE(TRY_CONVERT(datetime2,InvoiceDate,120), TRY_CONVERT(datetime2,InvoiceDate,105))),
--       MAX(COALESCE(TRY_CONVERT(datetime2,InvoiceDate,120), TRY_CONVERT(datetime2,InvoiceDate,105)))
--FROM dbo.[Year 2010-2011];

--DROP TABLE IF EXISTS dbo.RetailCombined;
--DROP TABLE IF EXISTS dbo.RetailCleaned;


-- COMBINE BOTH YEAR AND CONVERT TYPES SAFLY
SELECT 
	Invoice, StockCode, Description, Quantity,
	COALESCE(
		TRY_CONVERT(datetime2,InvoiceDate, 120),
		TRY_CONVERT(datetime2,InvoiceDate, 105)
	) AS InvoiceDate,
	TRY_CONVERT(decimal(10,2), Price) AS Price,
	Customer_ID, Country, '2009-2010' AS SourceSheet
INTO dbo.RetailCombined
FROM dbo.[Year 2009-2010]

UNION ALL

SELECT 
	Invoice, StockCode, Description, Quantity,
	COALESCE(
		TRY_CONVERT(datetime2,InvoiceDate, 120),
		TRY_CONVERT(datetime2,InvoiceDate, 105)
	) AS InvoiceDate,
	TRY_CONVERT(decimal(10,2), Price) AS Price,
	Customer_ID, Country, '2010-2011' AS SourceSheet
FROM dbo.[Year 2010-2011]

--COMBINE BOTH YEAR AND CONVERT TYPES SAFLY
SELECT COUNT(*) AS Total_Rows FROM dbo.RetailCombined;
SELECT COUNT(*) AS Failed_Dates FROM dbo.RetailCombined WHERE InvoiceDate IS NULL;
SELECT COUNT(*) AS Failed_Prices FROM dbo.RetailCombined WHERE Price IS NULL;

-- DATA EXPLORATION

--Check 1- MISSING CUSTOMER ID
SELECT COUNT(*) AS missing_customerID
FROM dbo.RetailCombined
WHERE Customer_ID IS NULL;

--CHECK 2- NEGATIVE OR ZERO QUANTITY
SELECT COUNT(*) AS Negative_Description
FROM dbo.RetailCombined 
WHERE Quantity <=0;

-- CHECK 3- MISSING DESCRIPTION
SELECT COUNT(*) AS Missing_Description
FROM dbo.RetailCombined 
WHERE Description IS NULL;

--CHECK 4- EXACT DUPLICATE ROWS
SELECT Invoice, StockCode, Description, Quantity, InvoiceDate, Price, Customer_ID, Country,
		Count(*) AS ExactDupeCount
FROM dbo.RetailCombined
GROUP BY Invoice, StockCode, Description, Quantity, InvoiceDate, Price, Customer_ID, Country
HAVING COUNT(*) > 1;

-- DUPLICATE AND PRODUCE THE FINAL CLEANED TABLE
WITH Deduped AS (
    SELECT *,
        ROW_NUMBER() OVER (
            PARTITION BY Invoice, StockCode, Description, Quantity,
                         InvoiceDate, Price, Customer_ID, Country
            ORDER BY (SELECT NULL)
        ) AS RowNum
    FROM dbo.RetailCombined
)
SELECT Invoice, StockCode, Description, Quantity, InvoiceDate,
       Price, Customer_ID, Country, SourceSheet
INTO dbo.RetailCleaned
FROM Deduped
WHERE RowNum = 1;

SELECT * FROM dbo.RetailCleaned;

SELECT *
INTO dbo.RetailCustomers
FROM dbo.RetailCleaned
WHERE Customer_ID IS NOT NULL;


SELECT * FROM dbo.RetailCustomers;

-- Check the result
SELECT COUNT(*) AS total_rows,
       COUNT(Customer_ID) AS rows_with_customer
FROM dbo.RetailCustomers;

SELECT MIN(InvoiceDate) AS first_date,
       MAX(InvoiceDate) AS last_date,
       COUNT(*) AS total_rows
FROM dbo.RetailCustomers;

SELECT * FROM dbo.RetailCleaned;