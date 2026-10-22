
 CREATE DATABASE SwiftRouteLogistics;
USE SwiftRouteLogistics;
GO

SET NOCOUNT ON;
GO

/*==============================================================
  1. STAGING TABLES - import raw fields as text first
==============================================================*/
CREATE TABLE dbo.Orders_Stage (
    [Order ID] NVARCHAR(50),
    [Actual Delivery Date] NVARCHAR(50),
    [Delay Reason] NVARCHAR(255),
    [Driver ID] NVARCHAR(50),
    [Driver Name] NVARCHAR(255),
    [Hub Name] NVARCHAR(255),
    [Is Delayed] NVARCHAR(20),
    [Is On Time] NVARCHAR(20),
    [Order Date] NVARCHAR(50),
    [Order Status] NVARCHAR(100),
    [Vehicle Name] NVARCHAR(100),
    [Vehicle Type] NVARCHAR(100),
    [Customer Satisfaction Score] NVARCHAR(50),
    [Delivery Time Hours] NVARCHAR(50),
    [Hub Processing Time Hours] NVARCHAR(50)
);

CREATE TABLE dbo.Drivers_Stage (
    DriverID NVARCHAR(50),
    DriverName NVARCHAR(255),
    [Employment Type] NVARCHAR(100),
    [Hire Date] NVARCHAR(50),
    [Experience Years] NVARCHAR(50),
    [Performance Rating] NVARCHAR(50)
);

CREATE TABLE dbo.Hubs_Stage (
    [Hub ID] NVARCHAR(50),
    HubName NVARCHAR(255),
    [Hub Capacity] NVARCHAR(50)
);

CREATE TABLE dbo.Vehicles_Stage (
    [Purchase Date] NVARCHAR(50),
    [Vehicle ID] NVARCHAR(50),
    [Vehicle Model] NVARCHAR(255),
    [Vehicle Status] NVARCHAR(100),
    Breakdown NVARCHAR(50),
    [Maintenance count Alert] NVARCHAR(50),
    [Vehicle Code] NVARCHAR(100)
);
GO

/*==============================================================
  2. IMPORT FILES
  IMPORTANT: replace C:\\SwiftRoute\\... with real absolute paths.
  Files are tab-separated UTF-16, so use DATAFILETYPE='widechar'.
==============================================================*/
BULK INSERT dbo.Orders_Stage
FROM 'C:\Users\KRISHNA\Desktop\powerbi\Project Powerbi\Logistics Analysis\Orders.csv'
WITH (
    DATAFILETYPE = 'widechar',
    FIELDTERMINATOR = '0x0900',
    ROWTERMINATOR = '0x0a00',
    FIRSTROW = 2,
    TABLOCK
);
GO

BULK INSERT dbo.Drivers_Stage
FROM 'C:\Users\KRISHNA\Desktop\powerbi\Project Powerbi\Logistics Analysis\Drivers.csv'
WITH (
    DATAFILETYPE = 'widechar',
    FIELDTERMINATOR = '0x0900',
    ROWTERMINATOR = '0x0a00',
    FIRSTROW = 2,
    TABLOCK
);
GO

BULK INSERT dbo.Hubs_Stage
FROM 'C:\Users\KRISHNA\Desktop\powerbi\Project Powerbi\Logistics Analysis\Hubs.csv'
WITH (
    DATAFILETYPE = 'widechar',
    FIELDTERMINATOR = '0x0900',
    ROWTERMINATOR = '0x0a00',
    FIRSTROW = 2,
    TABLOCK
);
GO

BULK INSERT dbo.Vehicles_Stage
FROM 'C:\Users\KRISHNA\Desktop\powerbi\Project Powerbi\Logistics Analysis\Vehicles.csv'
WITH (
    DATAFILETYPE = 'widechar',
    FIELDTERMINATOR = '0x0900',
    ROWTERMINATOR = '0x0a00',
    FIRSTROW = 2,
    TABLOCK
);
GO

/*==============================================================
  3. CREATE CLEAN, TYPED TABLES
==============================================================*/

DROP TABLE IF EXISTS dbo.Drivers;

CREATE TABLE dbo.Drivers (
    DriverID INT NOT NULL,
    DriverName NVARCHAR(255),
    [Employment Type] NVARCHAR(100),
    [Hire Date] DATE,
    [Experience Years] INT,
    [Performance Rating] DECIMAL(4,2)
);

INSERT INTO dbo.Drivers
SELECT
    TRY_CONVERT(INT, DriverID),
    NULLIF(LTRIM(RTRIM(DriverName)), ''),
    NULLIF(LTRIM(RTRIM([Employment Type])), ''),
    TRY_CONVERT(DATE, [Hire Date], 105),
    TRY_CONVERT(INT, [Experience Years]),
    TRY_CONVERT(
        INT,
        REPLACE(
            REPLACE([Performance Rating], NCHAR(13), ''),
            NCHAR(10), ''
        ))
FROM dbo.Drivers_Stage
WHERE TRY_CONVERT(INT, DriverID) IS NOT NULL;

DROP TABLE IF EXISTS dbo.Hubs;

CREATE TABLE dbo.Hubs (
    [Hub ID] INT NOT NULL PRIMARY KEY,
    HubName NVARCHAR(255),
    [Hub Capacity] INT
);

INSERT INTO dbo.Hubs
SELECT
    TRY_CONVERT(INT, [Hub ID]),
    NULLIF(LTRIM(RTRIM(HubName)), ''),
    TRY_CONVERT(
        INT,
        REPLACE(
            REPLACE([Hub Capacity], NCHAR(13), ''),
            NCHAR(10), ''
        ))
FROM dbo.Hubs_Stage
WHERE TRY_CONVERT(INT, [Hub ID]) IS NOT NULL;

DROP TABLE IF EXISTS dbo.Vehicles;

CREATE TABLE dbo.Vehicles (
    [Vehicle ID] INT NOT NULL PRIMARY KEY,
    [Purchase Date] DATE,
    [Vehicle Model] NVARCHAR(255),
    [Vehicle Status] NVARCHAR(100),
    Breakdown INT,
    [Maintenance count Alert] INT,
    [Vehicle Code] NVARCHAR(100)
);

INSERT INTO dbo.Vehicles
SELECT
    TRY_CONVERT(INT, [Vehicle ID]),
    TRY_CONVERT(DATE, [Purchase Date], 105),
    NULLIF(LTRIM(RTRIM([Vehicle Model])), ''),
    NULLIF(LTRIM(RTRIM([Vehicle Status])), ''),
    TRY_CONVERT(INT, Breakdown),
    TRY_CONVERT(INT, [Maintenance count Alert]),
    NULLIF(LTRIM(RTRIM([Vehicle Code])), '')
FROM dbo.Vehicles_Stage
WHERE TRY_CONVERT(INT, [Vehicle ID]) IS NOT NULL;


DROP TABLE IF EXISTS dbo.Orders;

CREATE TABLE dbo.Orders (
    [Order ID] INT NOT NULL PRIMARY KEY,
    [Actual Delivery Date] DATE,
    [Delay Reason] NVARCHAR(255),
    [Driver ID] INT,
    [Driver Name] NVARCHAR(255),
    [Hub Name] NVARCHAR(255),
    [Is Delayed] BIT,
    [Is On Time] BIT,
    [Order Date] DATE,
    [Order Status] NVARCHAR(100),
    [Vehicle Name] NVARCHAR(100),
    [Vehicle Type] NVARCHAR(100),
    [Customer Satisfaction Score] DECIMAL(5,2),
    [Delivery Time Hours] DECIMAL(10,2),
    [Hub Processing Time Hours] DECIMAL(10,2)
);

INSERT INTO dbo.Orders
SELECT
    TRY_CONVERT(INT, [Order ID]),
    TRY_CONVERT(DATE, [Actual Delivery Date], 105),
    NULLIF(LTRIM(RTRIM([Delay Reason])),''),
    TRY_CONVERT(INT, [Driver ID]),
    NULLIF(LTRIM(RTRIM([Driver Name])), ''),
    NULLIF(LTRIM(RTRIM([Hub Name])), ''),
    CASE WHEN LOWER(LTRIM(RTRIM([Is Delayed]))) IN ('true','1','yes') THEN 1
         WHEN LOWER(LTRIM(RTRIM([Is Delayed]))) IN ('false','0','no') THEN 0 END,
    CASE WHEN LOWER(LTRIM(RTRIM([Is On Time]))) IN ('true','1','yes') THEN 1
         WHEN LOWER(LTRIM(RTRIM([Is On Time]))) IN ('false','0','no') THEN 0 END,
    TRY_CONVERT(DATE, [Order Date], 105),
    NULLIF(LTRIM(RTRIM([Order Status])), ''),
    NULLIF(LTRIM(RTRIM([Vehicle Name])), ''),
    NULLIF(LTRIM(RTRIM([Vehicle Type])), ''),
    TRY_CONVERT(DECIMAL(5,2), [Customer Satisfaction Score]),
    TRY_CONVERT(DECIMAL(10,2), [Delivery Time Hours]),
    TRY_CONVERT(
        DECIMAL(10,2),
        REPLACE(
            REPLACE([Hub Processing Time Hours], NCHAR(13), ''),
            NCHAR(10), ''
        ))
FROM dbo.Orders_Stage
WHERE TRY_CONVERT(INT, [Order ID]) IS NOT NULL;
GO

Select * from dbo.Orders;

/*==============================================================
  4. VALIDATE IMPORT AND CLEANING
==============================================================*/

SELECT 'Orders' AS TableName, COUNT_BIG(*) AS TotalRows FROM dbo.Orders
UNION ALL SELECT 'Drivers', COUNT_BIG(*) FROM dbo.Drivers
UNION ALL SELECT 'Hubs', COUNT_BIG(*) FROM dbo.Hubs
UNION ALL SELECT 'Vehicles', COUNT_BIG(*) FROM dbo.Vehicles;

-- Check rows with unparsed dates / values in staging before discarding or fixing them.

SELECT TOP (50) * FROM dbo.Orders_Stage
WHERE (NULLIF([Order Date], '') IS NOT NULL AND TRY_CONVERT(DATE, [Order Date], 105) IS NULL)
   OR (NULLIF([Actual Delivery Date], '') IS NOT NULL AND TRY_CONVERT(DATE, [Actual Delivery Date], 105) IS NULL);
GO

/*==============================================================
  5. BUSINESS REQUIREMENT QUERIES
==============================================================*/

-- 5.1 Overview KPIs by month: total orders, previous month, MoM change,
-- on-time rate, CSAT percentage, and average delivery duration.
-- CSAT percentage assumes ratings are on a 1-to-5 scale.

WITH Monthly AS (
    SELECT
        DATEFROMPARTS(YEAR([Order Date]), MONTH([Order Date]), 1) AS MonthStart,
        COUNT(*) AS TotalOrders,
        AVG(CASE WHEN [Is On Time] = 1 THEN 100.0
                 WHEN [Is On Time] = 0 THEN 0.0 END) AS OnTimeRatePct,
        AVG([Customer Satisfaction Score]) * 20.0 AS CSATPct,
        AVG([Delivery Time Hours]) AS AvgDeliveryHours
    FROM dbo.Orders
    WHERE [Order Date] IS NOT NULL
    GROUP BY DATEFROMPARTS(YEAR([Order Date]), MONTH([Order Date]), 1)
), WithPrevious AS (
    SELECT *,
        LAG(TotalOrders) OVER (ORDER BY MonthStart) AS PreviousMonthOrders,
        LAG(OnTimeRatePct) OVER (ORDER BY MonthStart) AS PreviousMonthOnTimeRatePct,
        LAG(CSATPct) OVER (ORDER BY MonthStart) AS PreviousMonthCSATPct,
        LAG(AvgDeliveryHours) OVER (ORDER BY MonthStart) AS PreviousMonthAvgDeliveryHours
    FROM Monthly
)
SELECT *,
    (TotalOrders - PreviousMonthOrders) * 100.0 / NULLIF(PreviousMonthOrders, 0) AS OrdersMoMChangePct,
    OnTimeRatePct - PreviousMonthOnTimeRatePct AS OnTimeRateMoMChangePercentagePoints,
    CSATPct - PreviousMonthCSATPct AS CSATMoMChangePercentagePoints,
    (AvgDeliveryHours - PreviousMonthAvgDeliveryHours) * 100.0
        / NULLIF(PreviousMonthAvgDeliveryHours, 0) AS DeliveryHoursMoMChangePct
FROM WithPrevious
ORDER BY MonthStart;

-- 5.2 Total hubs
SELECT COUNT(*) AS TotalHubs FROM dbo.Hubs;

-- 5.3 Orders processed versus hub 
SELECT
    H.HubName,
    COUNT(O.[Order ID]) AS OrdersProcessed
FROM dbo.Hubs AS H
LEFT JOIN dbo.Orders AS O ON O.[Hub Name] = H.HubName
GROUP BY H.HubName
ORDER BY OrdersProcessed DESC;

-- 5.4 Hub performance ranking: on-time rate 

WITH HubPerformance AS (
    SELECT
        [Hub Name],
        COUNT(*) AS TotalOrders,
        AVG(CASE WHEN [Is On Time] = 1 THEN 100.0
                 WHEN [Is On Time] = 0 THEN 0.0 END) AS OnTimeRatePct
    FROM dbo.Orders
    GROUP BY [Hub Name]
)
SELECT *, RANK() OVER (ORDER BY OnTimeRatePct DESC) AS HubRank
FROM HubPerformance
ORDER BY HubRank;

-- 5.5 Total drivers 
SELECT COUNT(*) AS TotalDrivers FROM dbo.Drivers;

-- 5.6 Driver experience versus performance rating 
SELECT DriverID, DriverName, [Experience Years], [Performance Rating]
FROM dbo.Drivers
ORDER BY [Experience Years], [Performance Rating] DESC;

-- 5.7 Drivers with the most delayed orders

SELECT [Driver ID], [Driver Name], COUNT(*) AS TotalDelays
FROM dbo.Orders
WHERE [Is Delayed] = 1
GROUP BY [Driver ID], [Driver Name]
ORDER BY TotalDelays DESC;

-- 5.8 Driver profile with monthly deliveries: 

DECLARE @MonthStart DATE = '2024-06-01';
DECLARE @NextMonth DATE = DATEADD(MONTH, 1, @MonthStart);
SELECT
    D.DriverID, D.DriverName, D.[Hire Date], D.[Experience Years], D.[Performance Rating],
    COUNT(O.[Order ID]) AS MonthlyDeliveries
FROM dbo.Drivers AS D
LEFT JOIN dbo.Orders AS O
    ON O.[Driver ID] = D.DriverID
   AND O.[Order Date] >= @MonthStart
   AND O.[Order Date] < @NextMonth
GROUP BY D.DriverID, D.DriverName, D.[Hire Date], D.[Experience Years], D.[Performance Rating]
ORDER BY MonthlyDeliveries DESC;

-- 5.9 Monthly orders trend

SELECT
    YEAR([Order Date]) AS OrderYear,
    MONTH([Order Date]) AS OrderMonth,
    COUNT(*) AS TotalOrders
FROM dbo.Orders
WHERE [Order Date] IS NOT NULL
GROUP BY YEAR([Order Date]), MONTH([Order Date])
ORDER BY OrderYear, OrderMonth;

-- 5.10 Total vehicles and vehicle status breakdown
SELECT COUNT(*) AS TotalVehicles FROM dbo.Vehicles;

SELECT [Vehicle Status], COUNT(*) AS VehicleCount
FROM dbo.Vehicles
GROUP BY [Vehicle Status]
ORDER BY VehicleCount DESC;

-- 5.11 Total orders by vehicle model (join vehicle code to Orders.Vehicle Name)

SELECT
    V.[Vehicle Model],
    COUNT(O.[Order ID]) AS TotalOrders
FROM dbo.Vehicles AS V
LEFT JOIN dbo.Orders AS O ON O.[Vehicle Name] = V.[Vehicle Code]
GROUP BY V.[Vehicle Model]
ORDER BY TotalOrders DESC;

-- 5.12 Vehicle age versus breakdown count

SELECT
    [Vehicle ID], [Vehicle Code], [Vehicle Model],
    DATEDIFF(YEAR, [Purchase Date], CAST(GETDATE() AS DATE))
      - CASE WHEN DATEADD(YEAR, DATEDIFF(YEAR, [Purchase Date], CAST(GETDATE() AS DATE)), [Purchase Date]) > CAST(GETDATE() AS DATE)
             THEN 1 ELSE 0 END AS VehicleAgeYears,
    Breakdown AS BreakdownCount
FROM dbo.Vehicles
ORDER BY VehicleAgeYears DESC;

-- 5.13 Breakdown by vehicle code
SELECT [Vehicle Code], [Vehicle Model], Breakdown AS BreakdownCount
FROM dbo.Vehicles
ORDER BY Breakdown DESC;

-- 6.15 Breakdown by vehicle model

SELECT
    [Vehicle Model],
    SUM(Breakdown) AS TotalBreakdowns,
    COUNT(*) AS TotalVehicles,
    AVG(CAST(Breakdown AS DECIMAL(10,2))) AS AvgBreakdownsPerVehicle
FROM dbo.Vehicles
GROUP BY [Vehicle Model]
ORDER BY TotalBreakdowns DESC;

-- 6.16 Orders by vehicle type
SELECT [Vehicle Type], COUNT(*) AS TotalOrders
FROM dbo.Orders
GROUP BY [Vehicle Type]
ORDER BY TotalOrders DESC;

