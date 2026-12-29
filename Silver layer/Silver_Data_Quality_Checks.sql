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
-- Checking 'silver.business'
-- ====================================================================

-- Check for NULLs or Duplicates in Primary Key
-- Expectation: No Results
-- Check NULL primary keys
SELECT *
FROM silver.business
WHERE business_id IS NULL;

-- Check duplicate primary keys
SELECT business_id, COUNT(*) AS number
FROM silver.business
GROUP BY business_id
HAVING COUNT(*) > 1;

-- Check for Unwanted Spaces
-- Expectation: No Results
SELECT 
    business_id 
FROM silver.business
WHERE business_id != TRIM(business_id);

SELECT 
    name 
FROM silver.business
WHERE name != TRIM(name);

SELECT 
    address 
FROM silver.business
WHERE address != TRIM(address);


SELECT 
    address 
FROM silver.business
WHERE address != TRIM(address);

SELECT 
    city 
FROM silver.business
WHERE city != TRIM(city);

SELECT 
    postal_code 
FROM silver.business
WHERE postal_code != TRIM(postal_code);


-- Check for NULLs or Negative Values in Cost
-- Expectation: No Results
SELECT 
    review_count 
FROM silver.business
WHERE review_count < 0 OR review_count IS NULL;
-- Data Standardization & Consistency
SELECT DISTINCT 
    is_open 
FROM silver.business; 

-- Data Standardization & Consistency
SELECT DISTINCT 
    state 
FROM silver.business; 

-- Check invalid stars notes
SELECT * FROM silver.business WHERE stars > 5 or stars < 1

SELECT *
FROM silver.business
WHERE review_count = (SELECT MAX(review_count) FROM silver.business)

-- ====================================================================
-- Checking 'silver.user'
-- ====================================================================

-- Check for NULLs or Duplicates in Primary Key
-- Expectation: No Results
-- Check for NULLs or Duplicates in Primary Key
-- Expectation: No Results
-- Check NULL primary keys
SELECT *
FROM silver.[user]
WHERE user_id IS NULL;

-- Check duplicate primary keys
SELECT user_id, COUNT(*) AS number
FROM silver.[user]
GROUP BY user_id
HAVING COUNT(*) > 1;

-- Check for Unwanted Spaces
-- Expectation: No Results
SELECT 
    name 
FROM silver.[user]
WHERE name != TRIM(name);

-- Check for NULLs or Negative Values 
-- Expectation: No Results
SELECT 
    review_count 
FROM silver.[user]
WHERE review_count < 0 OR review_count IS NULL;

SELECT 
    useful 
FROM silver.[user]
WHERE useful < 0 OR useful IS NULL;

SELECT 
    funny 
FROM silver.[user]
WHERE funny < 0 OR funny IS NULL;

SELECT 
    cool 
FROM silver.[user]
WHERE cool < 0 OR cool IS NULL;

-- Check invalid stars notes
SELECT average_stars FROM silver.[user]
WHERE average_stars > 5 
OR average_stars < 1




-- CHECK DATES 

SELECT yelping_since
FROM silver.[user]
WHERE TRY_CONVERT(DATE, yelping_since) IS NULL
   OR TRY_CONVERT(DATE, yelping_since) > CAST(GETDATE() AS DATE)
   OR TRY_CONVERT(DATE, yelping_since) < '20040901'
ORDER BY yelping_since;

-- Data Standardization & Consistency
SELECT DISTINCT 
    is_open 
FROM silver.business; 

-- Data Standardization & Consistency
SELECT DISTINCT 
    state 
FROM silver.business; 

-- Check invalid stars notes
SELECT * FROM silver.business WHERE stars > 5 or stars < 1

SELECT *
FROM silver.business
WHERE review_count = (SELECT MAX(review_count) FROM silver.business)

-- ====================================================================
-- Checking 'silver.review'
-- ====================================================================

--Checking dates integrity
SELECT [date]
FROM silver.review
WHERE TRY_CONVERT(DATE, [date]) IS NULL
   OR TRY_CONVERT(DATE, [date]) > CAST(GETDATE() AS DATE)
   OR TRY_CONVERT(DATE, [date]) < '20050101'
ORDER BY [date];



SELECT *
FROM silver.review
WHERE review_id IS NULL;

-- Check duplicate primary keys
SELECT review_id, COUNT(*) AS number
FROM silver.review
GROUP BY review_id
HAVING COUNT(*) > 1;
-- Unregistered users who made reviews
SELECT DISTINCT r.* 
FROM silver.review r
LEFT JOIN silver.[user] u ON r.user_id = u.user_id
WHERE u.user_id IS NULL
ORDER BY date;

-- Check invalid stars notes
SELECT * FROM silver.review WHERE stars > 5 or stars < 1

--Checking whitespaces
SELECT text 
FROM silver.review 
WHERE LEFT(text, 1) = ' ' 
   OR RIGHT(text, 1) = ' ';

-- ====================================================================
-- Checking 'silver.tip'
-- ====================================================================
SELECT [date]
FROM silver.tip
WHERE TRY_CONVERT(DATETIME2, [date]) IS NULL
   OR TRY_CONVERT(DATETIME2, [date]) > SYSDATETIME();

-- Check for NULLs or Negative Values 
SELECT 
    compliment_count 
FROM silver.tip
WHERE compliment_count < 0 OR compliment_count IS NULL;

-- ====================================================================
-- Checking 'silver.checkin'
-- ====================================================================

--Checking id integrity

SELECT DISTINCT c.business_id 
FROM silver.checkin c
LEFT JOIN silver.business b ON c.business_id = b.business_id
WHERE b.business_id IS NULL

--Checking dates integrity

SELECT business_id, [date]
FROM silver.checkin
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
FROM silver.checkin
GROUP BY business_id
HAVING COUNT(*) > 1;

--Tip Table
SELECT user_id,business_id,text,date,compliment_count,COUNT(*) as number
FROM silver.tip group by user_id,business_id,text,date,compliment_count
HAVING COUNT(*)>1

--Category table
SELECT business_id,category,COUNT(*) FROM silver.categories
GROUP BY business_id,category
HAVING COUNT(*)>1


