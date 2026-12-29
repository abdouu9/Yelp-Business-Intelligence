
/*
===============================================================================
Stored Procedure: Load Silver Layer (Bronze -> Silver)
===============================================================================
Script Purpose:
    Incrementally loads and transforms data from the Bronze layer into the
    Silver layer using batch processing.

Actions Performed:
    - Processes records in configurable batches.
    - Inserts only records not already present in Silver.
    - Transforms business attributes, hours and categories.
    - Commits each batch independently.
    - Tracks inserted rows and execution duration.
    - Handles errors and rolls back the failed batch.

Loading Strategy:
    Incremental Insert (Append-only)

Usage:
    EXEC silver.load_silver;
===============================================================================
*/

CREATE OR ALTER PROCEDURE silver.load_silver
AS
BEGIN

    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @start_time DATETIME,
        @end_time DATETIME,
        @batch_start_time DATETIME,
        @batch_end_time DATETIME,
        @BatchSize INT,
        @RowsInserted INT,
        @TotalInserted BIGINT,
        @FromRow BIGINT ;


    BEGIN TRY

        -- Creating Indexes
        
        IF NOT EXISTS (SELECT 1 FROM sys.indexes
                        WHERE name = 'IX_Silver_Business_Key'
                            AND object_id = OBJECT_ID('silver.business'))
            CREATE INDEX IX_Silver_Business_Key ON silver.business (business_id);

        IF NOT EXISTS (SELECT 1 FROM sys.indexes
                        WHERE name = 'IX_Silver_User_ID'
                            AND object_id = OBJECT_ID('silver.[user]'))
            CREATE INDEX IX_Silver_User_ID ON silver.[user] (user_id);

        IF NOT EXISTS (SELECT 1 FROM sys.indexes
                        WHERE name = 'IX_Silver_Review_ID'
                            AND object_id = OBJECT_ID('silver.review'))
            CREATE INDEX IX_Silver_Review_ID ON silver.review (review_id);

        IF NOT EXISTS (SELECT 1 FROM sys.indexes
                        WHERE name = 'IX_Silver_Checkin_Key'
                            AND object_id = OBJECT_ID('silver.checkin'))
            CREATE INDEX IX_Silver_Checkin_Key ON silver.checkin (business_id);

        IF NOT EXISTS (SELECT 1 FROM sys.indexes
                        WHERE name = 'IX_Silver_Hours_Key'
                            AND object_id = OBJECT_ID('silver.hours'))
            CREATE INDEX IX_Silver_Hours_Key ON silver.hours (business_id, [day]);

        IF NOT EXISTS (SELECT 1 FROM sys.indexes
                        WHERE name = 'IX_Silver_Categories_Key'
                            AND object_id = OBJECT_ID('silver.categories'))
            CREATE INDEX IX_Silver_Categories_Key ON silver.categories (business_id, category);


        SET @batch_start_time = GETDATE();

        PRINT '================================================';
        PRINT 'Starting Incremental Silver Layer Loading';
        PRINT '================================================';


        /*
        =========================================================================
        1. LOAD SILVER.BUSINESS
        =========================================================================
        */
        SET @start_time = GETDATE();
        SET @BatchSize = 5000;
        SET @RowsInserted = 1;
        SET @TotalInserted = 0;
        SET @FromRow = 1;   

        PRINT '>> Loading silver.business';

       
        SELECT
            ROW_NUMBER() OVER (ORDER BY b.business_id) AS rn,
            b.business_id,
            TRIM(b.name) AS name,
            CASE
                WHEN b.address IS NULL OR b.address NOT LIKE '%[A-Za-z]%' THEN 'n/a'
                ELSE b.address
            END AS address,
            b.city, b.state, b.postal_code,
            b.latitude, b.longitude, b.stars, b.review_count, b.is_open,
            TRY_CAST(JSON_VALUE(
                CASE WHEN ISJSON(b.attributes) = 1 THEN b.attributes ELSE N'{}' END,
                '$.RestaurantsPriceRange2') AS FLOAT) AS price_range
        INTO #business
        FROM bronze.business b
        WHERE NOT EXISTS
            (SELECT 1 FROM silver.business s WHERE s.business_id = b.business_id);

        CREATE UNIQUE CLUSTERED INDEX ix_tmp_business ON #business (rn);

        -- Step 2: insert in batches
        WHILE @RowsInserted > 0
        BEGIN
            BEGIN TRANSACTION;

            INSERT INTO silver.business
                (business_id, name, address, city, state, postal_code,
                 latitude, longitude, stars, review_count, is_open, price_range)
            SELECT
                business_id, name, address, city, state, postal_code,
                latitude, longitude, stars, review_count, is_open, price_range
            FROM #business
            WHERE rn >= @FromRow AND rn < @FromRow + @BatchSize;

            SET @RowsInserted = @@ROWCOUNT;

            COMMIT TRANSACTION;

            SET @TotalInserted += @RowsInserted;
            SET @FromRow += @BatchSize;

            IF @RowsInserted > 0
                PRINT 'Business batch inserted: ' + CAST(@RowsInserted AS NVARCHAR(20));
        END;

        DROP TABLE #business;

        SET @end_time = GETDATE();

        PRINT 'Business total inserted: ' + CAST(@TotalInserted AS NVARCHAR(20));
        PRINT 'Business load duration: '
            + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20)) + ' seconds';
        PRINT '------------------------------------------------';


        /*
        =========================================================================
        2. LOAD SILVER.USER
        =========================================================================
        */

        SET @start_time = GETDATE();
        SET @BatchSize = 5000;
        SET @RowsInserted = 1;
        SET @TotalInserted = 0;
        SET @FromRow = 1;   -- already declared in the business section

        PRINT '>> Loading silver.user';

        -- Step 1: find new rows once
        SELECT
            ROW_NUMBER() OVER (ORDER BY u.user_id) AS rn,
            u.user_id,
            TRIM(u.name) AS name,
            u.review_count,
            u.yelping_since ,
            u.useful, u.funny, u.cool, u.fans, u.average_stars,
            u.compliment_hot, u.compliment_more, u.compliment_profile,
            u.compliment_cute, u.compliment_list, u.compliment_note,
            u.compliment_plain, u.compliment_cool, u.compliment_funny,
            u.compliment_writer, u.compliment_photos
        INTO #user
        FROM bronze.[user] u
        WHERE NOT EXISTS
            (SELECT 1 FROM silver.[user] s WHERE s.user_id = u.user_id);

        CREATE UNIQUE CLUSTERED INDEX ix_tmp_user ON #user (rn);

        -- Step 2: insert in batches
        WHILE @RowsInserted > 0
        BEGIN
            BEGIN TRANSACTION;

            INSERT INTO silver.[user]
                (user_id, name, review_count, yelping_since, useful, funny, cool,
                 fans, average_stars, compliment_hot, compliment_more,
                 compliment_profile, compliment_cute, compliment_list,
                 compliment_note, compliment_plain, compliment_cool,
                 compliment_funny, compliment_writer, compliment_photos)
            SELECT
                user_id, name, review_count, yelping_since, useful, funny, cool,
                fans, average_stars, compliment_hot, compliment_more,
                compliment_profile, compliment_cute, compliment_list,
                compliment_note, compliment_plain, compliment_cool,
                compliment_funny, compliment_writer, compliment_photos
            FROM #user
            WHERE rn >= @FromRow AND rn < @FromRow + @BatchSize;

            SET @RowsInserted = @@ROWCOUNT;

            COMMIT TRANSACTION;

            SET @TotalInserted += @RowsInserted;
            SET @FromRow += @RowsInserted;

            IF @RowsInserted > 0
                PRINT 'User batch inserted: ' + CAST(@RowsInserted AS NVARCHAR(20));
        END;

        DROP TABLE #user;

        SET @end_time = GETDATE();

        PRINT 'User total inserted: ' + CAST(@TotalInserted AS NVARCHAR(20));
        PRINT 'User load duration: '
            + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20)) + ' seconds';
        PRINT '------------------------------------------------';

        /*
        =========================================================================
        3. LOAD SILVER.REVIEW
        =========================================================================
        */

        SET @start_time = GETDATE();
        SET @BatchSize = 10000;
        SET @RowsInserted = 1;
        SET @TotalInserted = 0;
        SET @FromRow = 1;
        PRINT '>> Loading silver.review';

        -- Step 1: find new rows ONCE
    SELECT
        ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS rn,
        b.review_id, b.user_id, b.business_id, b.stars,
        b.useful, b.funny, b.cool, b.text, b.[date]
    INTO #review
    FROM bronze.review b
    WHERE NOT EXISTS
        (SELECT 1 FROM silver.review s WHERE s.review_id = b.review_id);

    CREATE UNIQUE CLUSTERED INDEX ix_tmp_review ON #review (rn);

    -- Step 2: same loop as before, reading from the temp table
       
    SET @RowsInserted = 1;

    WHILE @RowsInserted > 0
    BEGIN
        BEGIN TRANSACTION;

        INSERT INTO silver.review
            (review_id, user_id, business_id, stars, useful, funny, cool, text, [date])
        SELECT review_id, user_id, business_id, stars, useful, funny, cool, text, [date]
        FROM #review
        WHERE rn >= @FromRow AND rn < @FromRow + @BatchSize;

        SET @RowsInserted = @@ROWCOUNT;
        COMMIT TRANSACTION;

        SET @TotalInserted += @RowsInserted;
        SET @FromRow += @BatchSize;
    END;

    DROP TABLE #review;

        SET @end_time = GETDATE();

        PRINT 'Review total inserted: '
            + CAST(@TotalInserted AS NVARCHAR(20));

        PRINT 'Review load duration: '
            + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20))
            + ' seconds';

        PRINT '------------------------------------------------';


        /*
        =========================================================================
        4. LOAD SILVER.TIP
        =========================================================================
        No dedicated tip_id exists in the source.
        A composite comparison is used to identify existing tips.
        =========================================================================
                    */
            SET @start_time = GETDATE();
            SET @BatchSize = 10000;
            SET @RowsInserted = 1;
            SET @TotalInserted = 0;
            SET @FromRow = 1;

            PRINT '>> Loading silver.tip';

            -- Step 1: find distinct new rows once, then number them
            SELECT
                ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS rn,
                n.user_id, n.business_id, n.text, n.[date], n.compliment_count
            INTO #tip
            FROM
            (
                SELECT user_id, business_id, text, [date], compliment_count
                FROM bronze.tip
                EXCEPT
                SELECT user_id, business_id, text, [date], compliment_count
                FROM silver.tip
            ) n;

            CREATE UNIQUE CLUSTERED INDEX ix_tmp_tip ON #tip (rn);

            -- Step 2: insert in batches
            WHILE @RowsInserted > 0
            BEGIN
                BEGIN TRANSACTION;

                INSERT INTO silver.tip
                    (user_id, business_id, text, [date], compliment_count)
                SELECT user_id, business_id, text, [date], compliment_count
                FROM #tip
                WHERE rn >= @FromRow AND rn < @FromRow + @BatchSize;

                SET @RowsInserted = @@ROWCOUNT;

                COMMIT TRANSACTION;

                SET @TotalInserted += @RowsInserted;
                SET @FromRow += @BatchSize;

                IF @RowsInserted > 0
                    PRINT 'Tip batch inserted: ' + CAST(@RowsInserted AS NVARCHAR(20));
            END;

            DROP TABLE #tip;

            SET @end_time = GETDATE();

            PRINT 'Tip total inserted: ' + CAST(@TotalInserted AS NVARCHAR(20));
            PRINT 'Tip load duration: '
                + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20)) + ' seconds';
            PRINT '------------------------------------------------';
        /*
        =========================================================================
        5. LOAD SILVER.CHECKIN
        =========================================================================
        Assumes one check-in record per business_id in Bronze.
        =========================================================================
        */
        SET @start_time = GETDATE();
        SET @BatchSize = 5000;
        SET @RowsInserted = 1;
        SET @TotalInserted = 0;
        SET @FromRow = 1;

        PRINT '>> Loading silver.checkin';

        -- Step 1: find new rows once
        SELECT
            ROW_NUMBER() OVER (ORDER BY b.business_id) AS rn,
            b.business_id,
            b.[date]
        INTO #checkin
        FROM bronze.checkin b
        WHERE NOT EXISTS
            (SELECT 1 FROM silver.checkin s WHERE s.business_id = b.business_id);

        CREATE UNIQUE CLUSTERED INDEX ix_tmp_checkin ON #checkin (rn);

        -- Step 2: insert in batches
        WHILE @RowsInserted > 0
        BEGIN
            BEGIN TRANSACTION;

            INSERT INTO silver.checkin (business_id, [date])
            SELECT business_id, [date]
            FROM #checkin
            WHERE rn >= @FromRow AND rn < @FromRow + @BatchSize;

            SET @RowsInserted = @@ROWCOUNT;

            COMMIT TRANSACTION;

            SET @TotalInserted += @RowsInserted;
            SET @FromRow += @BatchSize;

            IF @RowsInserted > 0
                PRINT 'Checkin batch inserted: ' + CAST(@RowsInserted AS NVARCHAR(20));
        END;

        DROP TABLE #checkin;

        SET @end_time = GETDATE();

        PRINT 'Checkin total inserted: ' + CAST(@TotalInserted AS NVARCHAR(20));
        PRINT 'Checkin load duration: '
            + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20)) + ' seconds';
        PRINT '------------------------------------------------';


        /*
        =========================================================================
        6. LOAD SILVER.HOURS
        =========================================================================
        Extracts opening and closing times from the business JSON object.
        Uses business_id + day to identify existing records.
        =========================================================================
        */
        SET @start_time = GETDATE();
        SET @BatchSize = 10000;
        SET @RowsInserted = 1;
        SET @TotalInserted = 0;
        SET @FromRow = 1;

        PRINT '>> Loading silver.hours';

        -- Step 1: parse the JSON once and keep only new rows
        ;WITH SourceRows AS
        (
            SELECT DISTINCT
                b.business_id,
                h.[key] COLLATE DATABASE_DEFAULT AS [day],
                TRY_CONVERT(TIME(0),
                    LEFT(h.value, CHARINDEX('-', h.value) - 1)) AS opening_time,
                TRY_CONVERT(TIME(0),
                    SUBSTRING(h.value, CHARINDEX('-', h.value) + 1, LEN(h.value))) AS closing_time
            FROM bronze.business b
            CROSS APPLY OPENJSON(
                CASE WHEN ISJSON(b.hours) = 1 THEN b.hours ELSE N'{}' END) h
            WHERE CHARINDEX('-', h.value) > 1
        )
        SELECT
            ROW_NUMBER() OVER (ORDER BY c.business_id, c.[day]) AS rn,
            c.business_id, c.[day], c.opening_time, c.closing_time
        INTO #hours
        FROM SourceRows c
        WHERE NOT EXISTS
            (SELECT 1 FROM silver.hours s
             WHERE s.business_id = c.business_id AND s.[day] = c.[day]);

        CREATE UNIQUE CLUSTERED INDEX ix_tmp_hours ON #hours (rn);

        -- Step 2: insert in batches
        WHILE @RowsInserted > 0
        BEGIN
            BEGIN TRANSACTION;

            INSERT INTO silver.hours (business_id, [day], opening_time, closing_time)
            SELECT business_id, [day], opening_time, closing_time
            FROM #hours
            WHERE rn >= @FromRow AND rn < @FromRow + @BatchSize;

            SET @RowsInserted = @@ROWCOUNT;

            COMMIT TRANSACTION;

            SET @TotalInserted += @RowsInserted;
            SET @FromRow += @BatchSize;

            IF @RowsInserted > 0
                PRINT 'Hours batch inserted: ' + CAST(@RowsInserted AS NVARCHAR(20));
        END;

        DROP TABLE #hours;

        SET @end_time = GETDATE();

        PRINT 'Hours total inserted: ' + CAST(@TotalInserted AS NVARCHAR(20));
        PRINT 'Hours load duration: '
            + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20)) + ' seconds';
        PRINT '------------------------------------------------';

        /*
        =========================================================================
        7. LOAD SILVER.CATEGORIES
        =========================================================================
        Extracts individual categories from the business JSON array.
        Uses business_id + category to identify existing records.
        =========================================================================
        */

        SET @start_time = GETDATE();
        SET @BatchSize = 10000;
        SET @RowsInserted = 1;
        SET @TotalInserted = 0;
        SET @FromRow = 1;

        PRINT '>> Loading silver.categories';

        -- Step 1: split once, remove duplicates, keep only new rows
        ;WITH SourceRows AS
        (
            SELECT DISTINCT
                b.business_id,
                TRIM(REPLACE(c.value, '"', '')) AS category
            FROM bronze.business b
            CROSS APPLY STRING_SPLIT(b.categories, ',') c
            WHERE NULLIF(TRIM(REPLACE(c.value, '"', '')), '') IS NOT NULL
        )
        SELECT
            ROW_NUMBER() OVER (ORDER BY r.business_id, r.category) AS rn,
            r.business_id,
            r.category
        INTO #categories
        FROM SourceRows r
        WHERE NOT EXISTS
            (SELECT 1 FROM silver.categories s
             WHERE s.business_id = r.business_id AND s.category = r.category);

        CREATE UNIQUE CLUSTERED INDEX ix_tmp_categories ON #categories (rn);

        -- Step 2: insert in batches
        WHILE @RowsInserted > 0
        BEGIN
            BEGIN TRANSACTION;

            INSERT INTO silver.categories (business_id, category)
            SELECT business_id, category
            FROM #categories
            WHERE rn >= @FromRow AND rn < @FromRow + @BatchSize;

            SET @RowsInserted = @@ROWCOUNT;

            COMMIT TRANSACTION;

            SET @TotalInserted += @RowsInserted;
            SET @FromRow += @BatchSize;

            IF @RowsInserted > 0
                PRINT 'Categories batch inserted: ' + CAST(@RowsInserted AS NVARCHAR(20));
        END;

        DROP TABLE #categories;

        SET @end_time = GETDATE();

        PRINT 'Categories total inserted: ' + CAST(@TotalInserted AS NVARCHAR(20));
        PRINT 'Categories load duration: '
            + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20)) + ' seconds';
        PRINT '------------------------------------------------';


        /*
        =========================================================================
        8. FINAL EXECUTION SUMMARY
        =========================================================================
        */

        SET @batch_end_time = GETDATE();

        PRINT '================================================';
        PRINT 'Incremental Silver Layer Loading Completed';
        PRINT 'Total execution duration: '
            + CAST(
                DATEDIFF(
                    SECOND,
                    @batch_start_time,
                    @batch_end_time
                ) AS NVARCHAR(20)
            )
            + ' seconds';
        PRINT '================================================';

    END TRY

    BEGIN CATCH

        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        PRINT '================================================';
        PRINT 'ERROR OCCURRED DURING SILVER LAYER LOADING';
        PRINT 'Error Message: ' + ERROR_MESSAGE();
        PRINT 'Error Number: '
            + CAST(ERROR_NUMBER() AS NVARCHAR(20));
        PRINT 'Error State: '
            + CAST(ERROR_STATE() AS NVARCHAR(20));
        PRINT 'Error Line: '
            + CAST(ERROR_LINE() AS NVARCHAR(20));
        PRINT '================================================';

        THROW;

    END CATCH

END;
GO


-- Execute the stored procedure
EXEC silver.load_silver;
GO

