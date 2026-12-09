-- Rideau Canal Skateway: 5-minute aggregations per location.
--
-- Input alias
--   [iothub-input]   IoT Hub, consumer group $Default, JSON UTF-8
-- Output aliases
--   [cosmos-output]  Cosmos DB RideauCanalDB / SensorAggregations (document id column: id)
--   [blob-output]    Blob container historical-data, path aggregations/{date}/{time}, JSON line separated

-- Step 1: aggregate every location's readings in fixed 5-minute windows.
WITH Aggregations AS (
    SELECT
        location,
        System.Timestamp() AS windowEnd,
        ROUND(AVG(iceThicknessCm), 2)       AS avgIceThicknessCm,
        ROUND(MIN(iceThicknessCm), 2)       AS minIceThicknessCm,
        ROUND(MAX(iceThicknessCm), 2)       AS maxIceThicknessCm,
        ROUND(AVG(surfaceTemperatureC), 2)  AS avgSurfaceTemperatureC,
        ROUND(MIN(surfaceTemperatureC), 2)  AS minSurfaceTemperatureC,
        ROUND(MAX(surfaceTemperatureC), 2)  AS maxSurfaceTemperatureC,
        ROUND(MAX(snowAccumulationCm), 2)   AS maxSnowAccumulationCm,
        ROUND(AVG(externalTemperatureC), 2) AS avgExternalTemperatureC,
        COUNT(*)                            AS readingCount
    FROM [iothub-input]
    GROUP BY location, TumblingWindow(minute, 5)
),

-- Step 2: add the document id and the safety status from the window averages.
--   Safe:    ice >= 30 cm AND surface temp <= -2 C
--   Caution: ice >= 25 cm AND surface temp <=  0 C
--   Unsafe:  everything else
Results AS (
    SELECT
        CONCAT(location, '-', CAST(windowEnd AS nvarchar(max))) AS id,
        location,
        windowEnd,
        avgIceThicknessCm,
        minIceThicknessCm,
        maxIceThicknessCm,
        avgSurfaceTemperatureC,
        minSurfaceTemperatureC,
        maxSurfaceTemperatureC,
        maxSnowAccumulationCm,
        avgExternalTemperatureC,
        readingCount,
        CASE
            WHEN avgIceThicknessCm >= 30 AND avgSurfaceTemperatureC <= -2 THEN 'Safe'
            WHEN avgIceThicknessCm >= 25 AND avgSurfaceTemperatureC <= 0 THEN 'Caution'
            ELSE 'Unsafe'
        END AS safetyStatus
    FROM Aggregations
)

-- Step 3a: latest results for the dashboard.
SELECT * INTO [cosmos-output] FROM Results

-- Step 3b: the same results archived as history.
SELECT * INTO [blob-output] FROM Results
