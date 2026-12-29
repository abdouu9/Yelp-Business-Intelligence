/*
===============================================================================
DDL Script: Create silver Tables
===============================================================================
Purpose:
    Create the silver tables for the Yelp dataset.
    Drop existing tables before recreating them.
===============================================================================
*/

-- BUSINESS
IF OBJECT_ID('silver.business', 'U') IS NOT NULL
    DROP TABLE silver.business;
GO

CREATE TABLE silver.business (
    business_id NVARCHAR(22),
    name NVARCHAR(255),
    address NVARCHAR(500),
    city NVARCHAR(100),
    state NVARCHAR(10),
    postal_code NVARCHAR(20),
    latitude FLOAT,
    longitude FLOAT,
    stars FLOAT,
    review_count INT,
    is_open INT,
    price_range FLOAT,
    dwh_create_date DATETIME2 DEFAULT GETDATE()
);
GO

-- CHECKIN
IF OBJECT_ID('silver.checkin', 'U') IS NOT NULL
    DROP TABLE silver.checkin;
GO

CREATE TABLE silver.checkin (
    business_id NVARCHAR(22),
    [date] NVARCHAR(MAX),
    dwh_create_date DATETIME2 DEFAULT GETDATE()
);
GO

-- REVIEW
IF OBJECT_ID('silver.review', 'U') IS NOT NULL
    DROP TABLE silver.review;
GO

CREATE TABLE silver.review (
    review_id NVARCHAR(22),
    user_id NVARCHAR(22),
    business_id NVARCHAR(22),
    stars INT,
    useful INT,
    funny INT,
    cool INT,
    text NVARCHAR(MAX),
    [date] DATETIME2(0),
    dwh_create_date DATETIME2 DEFAULT GETDATE()
);
GO

-- TIP
IF OBJECT_ID('silver.tip', 'U') IS NOT NULL
    DROP TABLE silver.tip;
GO

CREATE TABLE silver.tip (
    
    user_id NVARCHAR(22),
    business_id NVARCHAR(22),
    text NVARCHAR(MAX),
    [date] DATETIME2(0),
    compliment_count INT,
    dwh_create_date DATETIME2 DEFAULT GETDATE()
);
GO

-- USER
IF OBJECT_ID('silver.user', 'U') IS NOT NULL
    DROP TABLE silver.[user];
GO

CREATE TABLE silver.[user] (
    user_id NVARCHAR(22),
    name NVARCHAR(255),
    review_count INT,
    yelping_since DATETIME2(0),
    useful INT,
    funny INT,
    cool INT,
    fans INT,
    average_stars FLOAT,
    compliment_hot INT,
    compliment_more INT,
    compliment_profile INT,
    compliment_cute INT,
    compliment_list INT,
    compliment_note INT,
    compliment_plain INT,
    compliment_cool INT,
    compliment_funny INT,
    compliment_writer INT,
    compliment_photos INT,
    dwh_create_date DATETIME2 DEFAULT GETDATE()
);
GO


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
