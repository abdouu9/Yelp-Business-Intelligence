/*
===============================================================================
Quality Checks
===============================================================================
Script Purpose:
    This script performs various quality checks for data consistency, accuracy, 
    and standardization across the 'silver' layer. It includes checks for:
    - Null or duplicate primary keys.
    - Unwanted spaces in string fields.
    - Data standardization and consistency.
    - Invalid date ranges and orders.
    - Data consistency between related fields.

Usage Notes:
    - Run these checks after data loading Silver Layer.
    - Investigate and resolve any discrepancies found during the checks.
===============================================================================
*/

-- ====================================================================
-- Checking 'bronze.business'
-- ====================================================================

-- Check for NULLs or Duplicates in Primary Key
-- Expectation: No Results
-- Check NULL primary keys
SELECT *
FROM bronze.business
WHERE business_id IS NULL;

-- Check duplicate primary keys
SELECT business_id, COUNT(*) AS number
FROM bronze.business
GROUP BY business_id
HAVING COUNT(*) > 1;

-- Check for Unwanted Spaces
-- Expectation: No Results
SELECT 
    business_id 
FROM bronze.business
WHERE business_id != TRIM(business_id);

SELECT 
    name 
FROM bronze.business
WHERE name != TRIM(name);

SELECT 
    address 
FROM bronze.business
WHERE address != TRIM(address);

SELECT 
    city 
FROM bronze.business
WHERE city != TRIM(city);

SELECT 
    postal_code 
FROM bronze.business
WHERE postal_code != TRIM(postal_code);

SELECT 
    categories 
FROM bronze.business
WHERE categories != TRIM(categories);


-- Check for NULLs or Negative Values in Cost
-- Expectation: No Results
SELECT 
    review_count 
FROM bronze.business
WHERE review_count < 0 OR review_count IS NULL;
-- Data Standardization & Consistency
SELECT DISTINCT 
    is_open 
FROM bronze.business; 

-- Data Standardization & Consistency
SELECT DISTINCT 
    state 
FROM bronze.business; 

-- Check invalid stars notes
SELECT * FROM bronze.business WHERE stars > 5 or stars < 1

SELECT *
FROM bronze.business
WHERE review_count = (SELECT MAX(review_count) FROM bronze.business)

-- ====================================================================
-- Checking 'bronze.user'
-- ====================================================================

-- Check for NULLs or Duplicates in Primary Key
-- Expectation: No Results
-- Check for NULLs or Duplicates in Primary Key
-- Expectation: No Results
-- Check NULL primary keys
SELECT *
FROM bronze.[user]
WHERE user_id IS NULL;

-- Check duplicate primary keys
SELECT user_id, COUNT(*) AS number
FROM bronze.[user]
GROUP BY user_id
HAVING COUNT(*) > 1;

-- Check for Unwanted Spaces
-- Expectation: No Results
SELECT 
    name 
FROM bronze.[user]
WHERE name != TRIM(name);

-- Check for NULLs or Negative Values 
-- Expectation: No Results
SELECT 
    review_count 
FROM bronze.[user]
WHERE review_count < 0 OR review_count IS NULL;

SELECT 
    useful 
FROM bronze.[user]
WHERE useful < 0 OR useful IS NULL;

SELECT 
    funny 
FROM bronze.[user]
WHERE funny < 0 OR funny IS NULL;

SELECT 
    cool 
FROM bronze.[user]
WHERE cool < 0 OR cool IS NULL;

-- Check invalid stars notes
SELECT average_stars FROM bronze.[user]
WHERE average_stars > 5 
OR average_stars < 1




-- CHECK DATES 

SELECT yelping_since
FROM bronze.[user]
WHERE TRY_CONVERT(DATE, yelping_since) IS NULL
   OR TRY_CONVERT(DATE, yelping_since) > CAST(GETDATE() AS DATE)
   OR TRY_CONVERT(DATE, yelping_since) < '20040901'
ORDER BY yelping_since;

-- Data Standardization & Consistency
SELECT DISTINCT 
    is_open 
FROM bronze.business; 

-- Data Standardization & Consistency
SELECT DISTINCT 
    state 
FROM bronze.business; 

-- Check invalid stars notes
SELECT * FROM bronze.business WHERE stars > 5 or stars < 1

SELECT *
FROM bronze.business
WHERE review_count = (SELECT MAX(review_count) FROM bronze.business)

-- ====================================================================
-- Checking 'bronze.review'
-- ====================================================================

--Checking dates integrity
SELECT [date]
FROM bronze.review
WHERE TRY_CONVERT(DATE, [date]) IS NULL
   OR TRY_CONVERT(DATE, [date]) > CAST(GETDATE() AS DATE)
   OR TRY_CONVERT(DATE, [date]) < '20050101'
ORDER BY [date];



SELECT *
FROM bronze.review
WHERE review_id IS NULL;

-- Check duplicate primary keys
SELECT review_id, COUNT(*) AS number
FROM bronze.review
GROUP BY review_id
HAVING COUNT(*) > 1;
-- Unregistered users who made reviews
SELECT DISTINCT r.* 
FROM bronze.review r
LEFT JOIN bronze.[user] u ON r.user_id = u.user_id
WHERE u.user_id IS NULL
ORDER BY date;

-- Check invalid stars notes
SELECT * FROM bronze.review WHERE stars > 5 or stars < 1

--Checking whitespaces
SELECT text 
FROM bronze.review 
WHERE LEFT(text, 1) = ' ' 
   OR RIGHT(text, 1) = ' ';

-- ====================================================================
-- Checking 'bronze.tip'
-- ====================================================================
SELECT [date]
FROM bronze.tip
WHERE TRY_CONVERT(DATETIME2, [date]) IS NULL
   OR TRY_CONVERT(DATETIME2, [date]) > SYSDATETIME();

-- Check for NULLs or Negative Values 
SELECT 
    compliment_count 
FROM bronze.tip
WHERE compliment_count < 0 OR compliment_count IS NULL;

-- ====================================================================
-- Checking 'bronze.checkin'
-- ====================================================================

--Checking id integrity

SELECT DISTINCT c.business_id 
FROM bronze.checkin c
LEFT JOIN bronze.business b ON c.business_id = b.business_id
WHERE b.business_id IS NULL

--Checking dates integrity

SELECT business_id, [date]
FROM bronze.checkin
WHERE [date] IS NULL 
   OR TRIM([date]) = ''
   OR REGEXP_LIKE([date], '[^0-9:, -]');
   -- Alternative without regex: OR [date] LIKE '%[^0-9:, -]%'



--Hours table (Derived from business table)

IF OBJECT_ID('silver.hours', 'U') IS NOT NULL
    DROP TABLE silver.hours;
GO

CREATE TABLE silver.hours (
    business_id NVARCHAR(22),
    [day] nvarchar(50),
    opening_time TIME(0),
    closing_time TIME(0),
);
GO

--Cataegories table (Derived from business table)

IF OBJECT_ID('silver.categories', 'U') IS NOT NULL
    DROP TABLE silver.categories;
GO

CREATE TABLE silver.categories (
    business_id NVARCHAR(22),
    category nvarchar(50),
);
GO

--Checking for duplicated in categories,hours,checkin and tip tables 

--Checkin Table
SELECT business_id, COUNT(*) AS number
FROM bronze.checkin
GROUP BY business_id
HAVING COUNT(*) > 1;

--Tip Table
SELECT user_id,business_id,text,date,compliment_count,COUNT(*) as number
FROM bronze.tip group by user_id,business_id,text,date,compliment_count
HAVING COUNT(*)>1

--Hours table
;WITH hours_table as (
                SELECT DISTINCT
                    b.business_id,
                    h.[key] AS [day],

                    TRY_CONVERT(
                        TIME(0),
                        LEFT(
                            h.value,
                            CHARINDEX('-', h.value) - 1
                        )
                    ) AS opening_time,

                    TRY_CONVERT(
                        TIME(0),
                        SUBSTRING(
                            h.value,
                            CHARINDEX('-', h.value) + 1,
                            LEN(h.value)
                        )
                    ) AS closing_time

                FROM bronze.business b

                CROSS APPLY OPENJSON
                (
                    CASE
                        WHEN ISJSON(b.hours) = 1 THEN b.hours
                        ELSE N'{}'
                    END
                ) h

                WHERE h.value IS NOT NULL
                  AND CHARINDEX('-', h.value) > 1
            )
   
SELECT business_id,[day], COUNT(*) AS number
FROM hours_table
GROUP BY business_id,[day]
HAVING COUNT(*) > 1; 

--Categories Table
;WITH categories_tables as 
            (
                SELECT business_id,
                TRIM(REPLACE(c.value,'"',''))AS category
                FROM bronze.business b
                CROSS APPLY STRING_SPLIT(b.categories,',') c
                WHERE NULLIF(TRIM(REPLACE(c.value,'"','')),'') IS NOT NULL

            )

    SELECT business_id,category,COUNT(*) FROM categories_tables
    GROUP BY business_id,category
    HAVING COUNT(*)>1



;WITH ranks as (
SELECT *,ROW_NUMBER() OVER(PARTITION BY user_id,business_id,text,date,compliment_count ORDER BY user_id,business_id,text,date,compliment_count  )AS rn 
FROM bronze.tip
)

SELECT user_id,business_id,text,date,compliment_count FROM ranks WHERE rn = 1 


