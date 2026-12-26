SELECT 
    c.session_id,
    c.client_net_address,
    s.program_name,
    s.client_interface_name,
    c.protocol_type,
    c.protocol_version
FROM sys.dm_exec_connections AS c
JOIN sys.dm_exec_sessions AS s 
    ON c.session_id = s.session_id
WHERE c.session_id = @@SPID;


select * from bronze.checkin

SELECT *
FROM bronze.checkin;

SELECT
    COLUMN_NAME,
    DATA_TYPE,
    CHARACTER_MAXIMUM_LENGTH
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'bronze'
  AND TABLE_NAME = 'business';



SELECT
    COLUMN_NAME,
    DATA_TYPE,
    CHARACTER_MAXIMUM_LENGTH
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'bronze'
AND TABLE_NAME = 'business';





select top 1000 * from bronze.checkin

select top 1000 * from silver.categories

select top 1000 * from silver.review

select top 1000 * from silver.[user]

select top 1000 * from bronze.review


select * from bronze.business where state like 'XMS' or state like 'AB'

SELECT  count(*) from silver.business

SELECT  count(*) from silver.review

-- Check Bronze
SELECT
    COUNT(*) AS total_rows,
    COUNT(review_count) AS non_null_review_count,
    SUM(CASE WHEN review_count IS NULL THEN 1 ELSE 0 END) AS null_count
FROM bronze.[user];

-- Check Silver
SELECT
    COUNT(*) AS total_rows,
    COUNT(review_count) AS non_null_review_count,
    SUM(CASE WHEN review_count IS NULL THEN 1 ELSE 0 END) AS null_count
FROM silver.[user];

SELECT TOP 20
    b.business_id,
    c.value AS category
FROM bronze.business b
CROSS APPLY OPENJSON(b.categories) c;


        TRUNCATE TABLE silver.categories;
        TRUNCATE TABLE silver.hours;
        TRUNCATE TABLE silver.checkin;
        TRUNCATE TABLE silver.tip;
        TRUNCATE TABLE silver.[user];
        TRUNCATE TABLE silver.business;
        TRUNCATE TABLE silver.review;



