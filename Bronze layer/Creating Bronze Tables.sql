/*
===============================================================================
DDL Script: Create Bronze Tables
===============================================================================
Purpose:
    Create the Bronze tables for the Yelp dataset.
    Drop existing tables before recreating them.
===============================================================================
*/

-- BUSINESS
IF OBJECT_ID('bronze.business', 'U') IS NOT NULL
    DROP TABLE bronze.business;
GO

CREATE TABLE bronze.business (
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
    attributes NVARCHAR(MAX),
    categories NVARCHAR(MAX),
    hours NVARCHAR(MAX)
);
GO

-- CHECKIN
IF OBJECT_ID('bronze.checkin', 'U') IS NOT NULL
    DROP TABLE bronze.checkin;
GO

CREATE TABLE bronze.checkin (
    business_id NVARCHAR(22),
    [date] NVARCHAR(MAX)
);
GO

-- REVIEW
IF OBJECT_ID('bronze.review', 'U') IS NOT NULL
    DROP TABLE bronze.review;
GO

CREATE TABLE bronze.review (
    review_id NVARCHAR(22),
    user_id NVARCHAR(22),
    business_id NVARCHAR(22),
    stars INT,
    useful INT,
    funny INT,
    cool INT,
    text NVARCHAR(MAX),
    [date] NVARCHAR(50)
);
GO

-- TIP
IF OBJECT_ID('bronze.tip', 'U') IS NOT NULL
    DROP TABLE bronze.tip;
GO

CREATE TABLE bronze.tip (
    user_id NVARCHAR(22),
    business_id NVARCHAR(22),
    text NVARCHAR(MAX),
    [date] NVARCHAR(50),
    compliment_count INT
);
GO

-- USER
IF OBJECT_ID('bronze.user', 'U') IS NOT NULL
    DROP TABLE bronze.[user];
GO

CREATE TABLE bronze.[user] (
    user_id NVARCHAR(22),
    name NVARCHAR(255),
    review_count INT,
    yelping_since NVARCHAR(50),
    useful INT,
    funny INT,
    cool INT,
    elite NVARCHAR(MAX),
    friends NVARCHAR(MAX),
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
    compliment_photos INT
);
GO