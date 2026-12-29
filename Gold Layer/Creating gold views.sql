/*
===============================================================================
DDL Script: Create Gold Views
===============================================================================
Script Purpose:
    This script creates views for the Gold layer in the data warehouse. 
    The Gold layer represents the final dimension and fact tables (Star Schema)

    Each view performs transformations and combines data from the Silver layer 
    to produce a clean, enriched, and business-ready dataset.

Usage:
    - These views can be queried directly for analytics and reporting.
===============================================================================
*/

IF NOT EXISTS (
    SELECT 1
    FROM sys.schemas
    WHERE name = 'gold'
)
    EXEC('CREATE SCHEMA gold');
GO
/*
===============================================================================
Create Dimension: gold.dim_date
===============================================================================
*/

IF OBJECT_ID('gold.dim_date', 'U') IS NOT NULL
    DROP TABLE gold.dim_date;
GO

CREATE TABLE gold.dim_date (
    date_key INT PRIMARY KEY,
    full_date DATE NOT NULL,
    day_number INT,
    day_name NVARCHAR(20),
    month_number INT,
    month_name NVARCHAR(20),
    quarter_number INT,
    year_number INT,
    is_weekend BIT
);
GO

DECLARE @StartDate DATE;
DECLARE @EndDate DATE;

-- Find the earliest date
SELECT @StartDate = MIN(event_date)
FROM (
    SELECT CAST([date] AS DATE) AS event_date
    FROM silver.review
    WHERE [date] IS NOT NULL

    UNION ALL

    SELECT CAST([date] AS DATE)
    FROM silver.tip
    WHERE [date] IS NOT NULL

    UNION ALL

    SELECT CAST(yelping_since AS DATE)
    FROM silver.[user]
    WHERE yelping_since IS NOT NULL
) AS dates;

-- Include check-in dates
DECLARE @CheckinMin DATE;

SELECT @CheckinMin = MIN(TRY_CONVERT(DATETIME2(0),
    LTRIM(RTRIM(value)), 126))
FROM silver.checkin
CROSS APPLY STRING_SPLIT([date], ',')
WHERE TRY_CONVERT(DATETIME2(0),
    LTRIM(RTRIM(value)), 126) IS NOT NULL;

IF @CheckinMin IS NOT NULL
   AND (@StartDate IS NULL OR @CheckinMin < @StartDate)
    SET @StartDate = @CheckinMin;


-- Find the latest date
SELECT @EndDate = MAX(event_date)
FROM (
    SELECT CAST([date] AS DATE) AS event_date
    FROM silver.review
    WHERE [date] IS NOT NULL

    UNION ALL

    SELECT CAST([date] AS DATE)
    FROM silver.tip
    WHERE [date] IS NOT NULL

    UNION ALL

    SELECT CAST(yelping_since AS DATE)
    FROM silver.[user]
    WHERE yelping_since IS NOT NULL
) AS dates;

DECLARE @CheckinMax DATE;

SELECT @CheckinMax = MAX(TRY_CONVERT(DATETIME2(0),
    LTRIM(RTRIM(value)), 126))
FROM silver.checkin
CROSS APPLY STRING_SPLIT([date], ',')
WHERE TRY_CONVERT(DATETIME2(0),
    LTRIM(RTRIM(value)), 126) IS NOT NULL;

IF @CheckinMax IS NOT NULL
   AND (@EndDate IS NULL OR @CheckinMax > @EndDate)
    SET @EndDate = @CheckinMax;


-- Generate continuous calendar
IF @StartDate IS NOT NULL AND @EndDate IS NOT NULL
BEGIN
    ;WITH calendar AS (
        SELECT @StartDate AS full_date   

        UNION ALL

        SELECT DATEADD(DAY, 1, full_date)
        FROM calendar
        WHERE full_date < @EndDate
    )
    INSERT INTO gold.dim_date (
        date_key,
        full_date,
        day_number,
        day_name,
        month_number,
        month_name,
        quarter_number,
        year_number,
        is_weekend
    )
    SELECT
        YEAR(full_date) * 10000
            + MONTH(full_date) * 100
            + DAY(full_date),

        full_date,
        DAY(full_date),
        DATENAME(WEEKDAY, full_date),
        MONTH(full_date),
        DATENAME(MONTH, full_date),
        DATEPART(QUARTER, full_date),
        YEAR(full_date),

        CASE
            WHEN DATEDIFF(DAY, '19000101', full_date) % 7 IN (5, 6)
                THEN 1
            ELSE 0
        END

    FROM calendar
    OPTION (MAXRECURSION 0);
END;
GO
/*
===============================================================================
Create Dimension: gold.dim_business
===============================================================================
*/
IF OBJECT_ID('gold.dim_business', 'V') IS NOT NULL
    DROP VIEW gold.dim_business;
GO
CREATE OR ALTER VIEW gold.dim_business AS

SELECT
    ROW_NUMBER() OVER (
        ORDER BY business_id
    ) AS business_key,

    business_id,
    name,
    address,
    city,
    state,
    postal_code,
    latitude,
    longitude,
    stars,
    review_count,
    is_open,
    price_range

FROM silver.business;
GO
/*
===============================================================================
Create Dimension: gold.dim_user
===============================================================================
*/
IF OBJECT_ID('gold.dim_user', 'V') IS NOT NULL
    DROP VIEW gold.dim_user;
GO

CREATE OR ALTER VIEW gold.dim_user AS

SELECT
    ROW_NUMBER() OVER (
        ORDER BY user_id
    ) AS user_key,

    user_id,
    name,
    yelping_since,
    review_count,
    average_stars,
    fans,

    useful,
    funny,
    cool,

    compliment_hot,
    compliment_more,
    compliment_profile,
    compliment_cute,
    compliment_list,
    compliment_note,
    compliment_plain,
    compliment_cool,
    compliment_funny,
    compliment_writer,
    compliment_photos

FROM silver.[user];
GO

/*
===============================================================================
Create Dimension: gold.dim_category
===============================================================================
*/
IF OBJECT_ID('gold.dim_category', 'V') IS NOT NULL
    DROP VIEW gold.dim_category;
GO
CREATE OR ALTER VIEW gold.dim_category AS

SELECT
    ROW_NUMBER() OVER (
        ORDER BY category
    ) AS category_key,

    category

FROM (
    SELECT DISTINCT
        TRIM(category) AS category
    FROM silver.categories
    WHERE category IS NOT NULL
      AND TRIM(category) <> ''
) AS categories;
GO
/*
===============================================================================
Create Bridge: gold.bridge_business_category
===============================================================================
*/
IF OBJECT_ID('gold.bridge_business_category', 'V') IS NOT NULL
    DROP VIEW gold.bridge_business_category;
GO
CREATE OR ALTER VIEW gold.bridge_business_category AS

SELECT DISTINCT
    b.business_key,
    c.category_key

FROM silver.categories sc

INNER JOIN gold.dim_business b
    ON sc.business_id = b.business_id

INNER JOIN gold.dim_category c
    ON TRIM(sc.category) = c.category;
GO

/*
===============================================================================
Create Fact: gold.fact_review
===============================================================================
*/
IF OBJECT_ID('gold.fact_review', 'V') IS NOT NULL
    DROP VIEW gold.fact_review;
GO
CREATE OR ALTER VIEW gold.fact_review AS

SELECT
    ROW_NUMBER() OVER (
        ORDER BY r.review_id
    ) AS review_key,

    r.review_id,

    b.business_key,
    u.user_key,

    d.date_key AS review_date_key,

    r.stars,
    r.useful,
    r.funny,
    r.cool,

    1 AS review_count

FROM silver.review r

LEFT JOIN gold.dim_business b
    ON r.business_id = b.business_id

LEFT JOIN gold.dim_user u
    ON r.user_id = u.user_id

LEFT JOIN gold.dim_date d
    ON CAST(r.[date] AS DATE) = d.full_date;
GO


/*
===============================================================================
Create Fact: gold.fact_tip
===============================================================================
*/
IF OBJECT_ID('gold.fact_tip', 'V') IS NOT NULL
    DROP VIEW gold.fact_tip;
GO
CREATE OR ALTER VIEW gold.fact_tip AS

SELECT
    ROW_NUMBER() OVER (
        ORDER BY t.[date], t.business_id, t.user_id
    ) AS tip_key,

    b.business_key,
    u.user_key,

    d.date_key AS tip_date_key,

    t.compliment_count,

    1 AS tip_count

FROM silver.tip t

LEFT JOIN gold.dim_business b
    ON t.business_id = b.business_id

LEFT JOIN gold.dim_user u
    ON t.user_id = u.user_id

LEFT JOIN gold.dim_date d
    ON CAST(t.[date] AS DATE) = d.full_date;
GO

/*
===============================================================================
Create Fact: gold.fact_checkin
===============================================================================
*/
IF OBJECT_ID('gold.fact_checkin', 'V') IS NOT NULL
    DROP VIEW gold.fact_checkin;
GO
CREATE OR ALTER VIEW gold.fact_checkin AS

SELECT
    ROW_NUMBER() OVER (
        ORDER BY c.business_id, ci.checkin_datetime
    ) AS checkin_key,

    b.business_key,

    d.date_key AS checkin_date_key,

    ci.checkin_datetime,

    1 AS checkin_count

FROM silver.checkin c

CROSS APPLY STRING_SPLIT(c.[date], ',') s

CROSS APPLY (
    SELECT TRY_CONVERT(
        DATETIME2(0),
        TRIM(s.value),
        126
    ) AS checkin_datetime
) ci

LEFT JOIN gold.dim_business b
    ON c.business_id = b.business_id

LEFT JOIN gold.dim_date d
    ON CAST(ci.checkin_datetime AS DATE) = d.full_date

WHERE ci.checkin_datetime IS NOT NULL;
GO
