# Rideau Canal Skateway - Real-Time Ice Monitoring System

**CST8916 - Remote Data and Real-time Applications | Final Project | Fall 2026**

## 1. Project Title and Description

This project is a real-time monitoring system for the Rideau Canal Skateway in Ottawa. It uses simulated IoT sensors at three locations to collect ice and weather data and send it to Azure IoT Hub.

Azure Stream Analytics processes the data every 5 minutes and determines the safety status of each location. The processed data is stored in Azure Cosmos DB and Azure Blob Storage. A web dashboard hosted on Azure App Service displays the latest ice conditions, safety statuses, and historical trends.

---

## 2. Student Information

- **Name:** Randa Omer

- **Student ID:** 041079985

- **Course:** CST8916 - Remote Data and Real-time Applications, Fall 2026

| Repository | Link |
|---|---|
| Main documentation (this repository) | https://github.com/RandaOmer92/rideau-canal-monitoring |
| Sensor simulation | https://github.com/RandaOmer92/rideau-canal-sensor-simulation |
| Web dashboard | https://github.com/RandaOmer92/rideau-canal-dashboard |

---

## 3. Scenario Overview

### Problem Statement

The Rideau Canal Skateway is one of Ottawa's most popular winter attractions. Ice conditions can change depending on the weather and can vary from one location to another along the canal.

The purpose of this project is to help the National Capital Commission (NCC) monitor ice conditions in real time and support skater safety.

### System Objectives

1. Simulate IoT sensors at three locations: **Dow's Lake**, **Fifth Avenue**, and **NAC**.
2. Collect ice thickness, surface temperature, snow accumulation, and external temperature every 10 seconds.
3. Process and aggregate sensor readings using Azure Stream Analytics in **5-minute tumbling windows**.
4. Determine the safety status of each location as **Safe**, **Caution**, or **Unsafe**.
5. Store processed data in **Azure Cosmos DB** for fast access by the dashboard.
6. Archive processed data in **Azure Blob Storage** for historical analysis.
7. Display the latest ice conditions, safety statuses, and historical trends from the last hour on a web dashboard hosted on **Azure App Service**.

---

## 4. System Architecture

The system uses different Azure services to collect, process, store, and display ice and weather data in real time.

### Architecture Diagram

![Architecture diagram](architecture/architecture-diagram.png)

*Figure 1: Rideau Canal Skateway Real-Time Ice Monitoring System Architecture.*

### Data Flow

1. **Sensors -> Azure IoT Hub:** The Python simulator connects to three registered IoT devices (`dows-lake`, `fifth-avenue`, and `nac`). Every 10 seconds, each device sends a JSON message containing the location, ice thickness, surface temperature, snow accumulation, external temperature, and a UTC timestamp.

2. **Azure IoT Hub -> Azure Stream Analytics:** Azure IoT Hub receives the sensor readings. Azure Stream Analytics reads the incoming data through the `iothub-input` input using the `$Default` consumer group.

3. **Azure Stream Analytics -> Data Storage:** Every 5 minutes, Stream Analytics groups the readings by location, calculates the aggregated values, and determines the safety status. The same results are sent to two outputs:

   - **`cosmos-output`:** Stores the results in the `RideauCanalDB` database and `SensorAggregations` container. One document is created for each location every 5 minutes.
   - **`blob-output`:** Stores a copy of the results in the `historical-data` container under the path `aggregations/{date}/{time}` in line-separated JSON format.

4. **Azure Cosmos DB -> Web Dashboard:** The Node.js and Express server retrieves data from Cosmos DB using the following API endpoints:

   - `/api/latest` - Retrieves the latest 5-minute results for each location.
   - `/api/history` - Retrieves historical readings for the charts.
   - `/api/status` - Retrieves the overall safety status.

   The dashboard automatically refreshes every 30 seconds to display the latest available data.

### Azure Services Used

| Service | Resource Name | Purpose |
|---|---|---|
| Azure IoT Hub (Free tier) | `rideau-canal-iothub-randa` | Receives sensor readings from the three devices. |
| Azure Stream Analytics | `rideau-canal-asa-randa` | Processes readings every 5 minutes and calculates the safety status. |
| Azure Cosmos DB for NoSQL (Free tier, 400 RU/s) | `rideau-canal-cosmos-randa` | Stores processed data for the dashboard. |
| Azure Blob Storage | `rideaucanalranda` | Stores historical data for future analysis. |
| Azure App Service (Linux, Free F1) | `rideau-canal-dashboard-randa` | Hosts the web dashboard. |

### Resource Group and Region

All Azure resources are organized under the resource group `cst8916-final-rg`.

Most resources are located in **Canada Central**. However, Azure Cosmos DB is located in **East US 2** because Canada Central was not available for Cosmos DB under my Azure for Students subscription.

---

## 5. Implementation Overview

This section explains how each part of the system was developed and configured.

### IoT Sensor Simulation

**Repository:** https://github.com/RandaOmer92/rideau-canal-sensor-simulation

The sensor simulation was developed using Python and the Azure IoT Device SDK (`IoTHubDeviceClient` and `Message`).

The `sensor_simulator.py` script simulates three sensors, one for each location. Each sensor connects to Azure IoT Hub using its own connection string stored in the `.env` file.

Every 10 seconds, each sensor sends a JSON message containing the location, ice thickness, surface temperature, snow accumulation, external temperature, and timestamp.

The sensor values change gradually within the ranges defined for each location in the `config/sensor_config.json` file.

### Azure IoT Hub Configuration

Azure IoT Hub receives the readings sent by the three simulated sensors.

The following configuration was used:

- **Tier:** Free (8,000 messages per day)
- **Registered devices:** `dows-lake`, `fifth-avenue`, and `nac`
- **Authentication:** Symmetric key
- **Access policy used by Stream Analytics:** `iothubowner`
- **Consumer group:** `$Default`

### Azure Stream Analytics Job

Azure Stream Analytics processes the incoming sensor readings and groups them by location every 5 minutes.

The following configuration was used:

- **Input:** `iothub-input` (Azure IoT Hub)
- **Input format:** JSON, UTF-8
- **Output 1:** `cosmos-output` (Azure Cosmos DB, document ID `id`)
- **Output 2:** `blob-output` (Azure Blob Storage, line-separated JSON)
- **Window type:** 5-minute tumbling window
- **Grouping:** By location

The query calculates the following values for each location:

- Average, minimum, and maximum ice thickness
- Average, minimum, and maximum surface temperature
- Maximum snow accumulation
- Average external temperature
- Total number of readings received

#### Safety Status Rules

The safety status is calculated using the average ice thickness and average surface temperature for each 5-minute window.

| Safety Status | Average Ice Thickness | Average Surface Temperature |
|---|---|---|
| Safe | 30 cm or more | -2°C or lower |
| Caution | 25 cm or more | 0°C or lower, when the Safe conditions are not met |
| Unsafe | Does not meet the Safe or Caution conditions | |

The query checks the Safe conditions first, followed by Caution. If neither condition is met, the location is marked as Unsafe.

#### Stream Analytics Query

The SQL query is available in [stream-analytics/query.sql](stream-analytics/query.sql).

The query has three main steps:

1. Group and calculate sensor readings for each location every 5 minutes.
2. Create a unique document ID and calculate the safety status.
3. Send the processed results to Cosmos DB and Blob Storage.

```sql
-- Step 1: Calculate the sensor values for each location
-- using 5-minute tumbling windows.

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

-- Step 2: Create a unique document ID and calculate
-- the safety status using the average values.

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

-- Step 3a: Store the processed results in Cosmos DB
-- for the web dashboard.

SELECT * INTO [cosmos-output] FROM Results

-- Step 3b: Store a copy of the results in Blob Storage
-- for historical analysis.

SELECT * INTO [blob-output] FROM Results
```

### Azure Cosmos DB Setup

Azure Cosmos DB stores the processed results from Stream Analytics. The web dashboard uses this database to retrieve the latest conditions and historical readings for each location.

The following configuration was used:

- **API:** NoSQL
- **Capacity mode:** Provisioned throughput
- **Free tier:** Enabled, with the account limited to 1,000 RU/s
- **Database:** `RideauCanalDB`
- **Container:** `SensorAggregations`
- **Throughput:** Manual, 400 RU/s
- **Partition key:** `/location`
- **Document ID format:** `{location}-{timestamp}`

Each document contains the processed readings and safety status for one location during a 5-minute window.

Example of a document ID:

`Dow's Lake-2026-12-10T00:50:00.0000000Z`

### Azure Blob Storage Configuration

Azure Blob Storage stores a copy of every processed result. This allows historical data to be kept for future analysis.

The following configuration was used:

- **Storage account:** `rideaucanalranda`
- **Performance:** Standard
- **Redundancy:** Locally Redundant Storage (LRS)
- **Access tier:** Hot
- **Container:** `historical-data`
- **Container access:** Private
- **Path pattern:** `aggregations/{date}/{time}`
- **Date format:** `YYYY/MM/DD`
- **Time format:** `HH`
- **File format:** Line-separated JSON

The files are organized by UTC date and hour. Each line contains one processed result from Stream Analytics.

### Web Dashboard

**Repository:** https://github.com/RandaOmer92/rideau-canal-dashboard

The web dashboard was developed using Node.js 22, Express, HTML, CSS, and JavaScript.

The backend uses the `@azure/cosmos` package to connect to Cosmos DB and retrieve the processed sensor data. Chart.js is used to display historical readings.

The dashboard includes:

- Three location cards for Dow's Lake, Fifth Avenue, and NAC
- The latest processed ice and weather readings for each location
- Safety badges showing Safe, Caution, or Unsafe
- An overall system safety status
- A chart showing ice thickness trends from the last hour
- A chart showing surface temperature trends from the last hour
- Automatic refresh every 30 seconds

### Azure App Service Deployment

Azure App Service is used to host the web dashboard so it can be accessed online through a web browser.

The following configuration was used:

- **Web App name:** `rideau-canal-dashboard-randa`
- **Operating system:** Linux
- **Runtime:** Node.js 22 LTS
- **App Service plan:** Free F1
- **Deployment method:** GitHub Actions

The following environment variables were configured in Azure App Service:

- `COSMOS_ENDPOINT`
- `COSMOS_KEY`
- `COSMOS_DATABASE`
- `COSMOS_CONTAINER`
- `SCM_DO_BUILD_DURING_DEPLOYMENT`

The Cosmos DB connection values are stored in the App Service environment variables instead of being hardcoded in the application.

GitHub Actions is used for continuous deployment. When changes are pushed to the configured branch, the updated dashboard is automatically deployed to Azure App Service.

---

## 6. Repository Links

The project is divided into separate GitHub repositories for the sensor simulation and the web dashboard.

- **Sensor Simulation:** [GitHub Repository](https://github.com/RandaOmer92/rideau-canal-sensor-simulation)
- **Web Dashboard:** [GitHub Repository](https://github.com/RandaOmer92/rideau-canal-dashboard)
- **Live Dashboard:** [View Live Dashboard](https://rideau-canal-dashboard-randa-fyh8duabf6ahe8ac.canadacentral-01.azurewebsites.net)

---

## 7. Video Demonstration

The video demonstration will show how the sensor simulation, Azure services, and web dashboard work together.

**Video link:** 

---

## 8. Setup Instructions

### Prerequisites

The following are required to set up and run the project:

- Azure subscription (Azure for Students)
- Python 3.10 or later
- Node.js 20 or later
- Git
- GitHub account

### High-Level Setup Steps

#### Step 1: Set Up Azure IoT Hub

- Create an Azure IoT Hub using the Free tier.
- Register three IoT devices: `dows-lake`, `fifth-avenue`, and `nac`.
- Copy the primary connection string for each device.

#### Step 2: Set Up the Sensor Simulation

- Clone the sensor simulation repository.
- Install the required Python packages:

    ```bash
    python -m pip install -r requirements.txt
    ```

- Add the three device connection strings to the `.env` file.
- Start the simulator using the following command:

    ```bash
    python sensor_simulator.py
    ```

For detailed instructions, see the [Sensor Simulation README](https://github.com/RandaOmer92/rideau-canal-sensor-simulation#readme).

#### Step 3: Set Up Azure Blob Storage

- Create an Azure Storage account.
- Create a private container named `historical-data`.
- This container will store the processed results for historical analysis.

#### Step 4: Set Up Azure Cosmos DB

- Create an Azure Cosmos DB for NoSQL account.
- Create a database named `RideauCanalDB`.
- Create a container named `SensorAggregations`.
- Set the partition key to `/location`.

#### Step 5: Set Up Azure Stream Analytics

- Create an Azure Stream Analytics job.
- Add an IoT Hub input named `iothub-input`.
- Add a Cosmos DB output named `cosmos-output` and set the document ID to `id`.
- Add a Blob Storage output named `blob-output`.
- Set the blob path to `aggregations/{date}/{time}`.
- Select line-separated JSON as the output format.
- Copy the SQL query from [stream-analytics/query.sql](stream-analytics/query.sql) into the Stream Analytics query editor.
- Save the query.
- Start the Stream Analytics job and select **Now** as the output start time.

#### Step 6: Set Up the Web Dashboard

- Clone the web dashboard repository.
- Add the Cosmos DB configuration values to the `.env` file.
- Install the required packages:

    ```bash
    npm install
    ```

- Start the dashboard locally:

    ```bash
    npm start
    ```

#### Step 7: Deploy the Web Dashboard

- Create an Azure App Service using Linux, Node.js 22 LTS, and the Free F1 plan.
- Add the Cosmos DB configuration values to the App Service environment variables.
- Connect the dashboard GitHub repository to Azure App Service.
- Configure continuous deployment using GitHub Actions.
- Open the deployed dashboard URL to check that the data is displayed correctly.

For detailed instructions, see the [Web Dashboard README](https://github.com/RandaOmer92/rideau-canal-dashboard#readme).

### Detailed Setup in Component Repositories

For full installation, configuration, and troubleshooting instructions, see:

- **Sensor Simulation:** [rideau-canal-sensor-simulation README](https://github.com/RandaOmer92/rideau-canal-sensor-simulation#readme)
- **Web Dashboard:** [rideau-canal-dashboard README](https://github.com/RandaOmer92/rideau-canal-dashboard#readme)

**Note:** Connection strings, database keys, and `.env` files are not committed to GitHub.

---

## 9. Results and Analysis

### Sample Outputs and Screenshots

The following screenshots show the results of testing the system, from receiving sensor readings in Azure IoT Hub to displaying the processed data on the web dashboard.

#### IoT Hub Devices

![IoT Hub devices](screenshots/01-iot-hub-devices.png)

*Figure 2: The three registered devices in Azure IoT Hub.*

#### IoT Hub Metrics

![IoT Hub metrics](screenshots/02-iot-hub-metrics.png)

*Figure 3: IoT Hub metrics showing the messages received from the sensor simulator.*

#### Stream Analytics Query

![Stream Analytics query](screenshots/03-stream-analytics-query.png)

*Figure 4: The Stream Analytics query with the live input preview.*

#### Stream Analytics Job Running

![Stream Analytics running](screenshots/04-stream-analytics-running.png)

*Figure 5: The Stream Analytics job running and processing sensor readings.*

#### Cosmos DB Data

![Cosmos DB data](screenshots/05-cosmos-db-data.png)

*Figure 6: Processed sensor data stored in the SensorAggregations container.*

#### Blob Storage Files

![Blob Storage files](screenshots/06-blob-storage-files.png)

*Figure 7: Historical data files stored in the historical-data container, organized by date and hour.*

#### Dashboard Running Locally

![Dashboard local](screenshots/07-dashboard-local.png)

*Figure 8: The web dashboard running locally.*

#### Dashboard Deployed on Azure

![Dashboard Azure](screenshots/08-dashboard-azure.png)

*Figure 9: The web dashboard deployed on Azure App Service.*

### Sample Cosmos DB Document

The following document shows an example of the processed sensor data stored in Cosmos DB for one location during a 5-minute window.

```json
{
    "id": "Dow's Lake-2026-12-10T00:50:00.0000000Z",
    "location": "Dow's Lake",
    "windowEnd": "2026-12-10T00:50:00.0000000Z",
    "avgIceThicknessCm": 33.63,
    "minIceThicknessCm": 32.66,
    "maxIceThicknessCm": 34.87,
    "avgSurfaceTemperatureC": -5.94,
    "minSurfaceTemperatureC": -6.46,
    "maxSurfaceTemperatureC": -5.25,
    "maxSnowAccumulationCm": 4.17,
    "avgExternalTemperatureC": -12.51,
    "readingCount": 23,
    "safetyStatus": "Safe"
}
```

### Data Analysis

During testing, each location showed different ice conditions and safety statuses.

- **Dow's Lake:** Remained **Safe** during testing because its average ice thickness stayed above 30 cm and its average surface temperature stayed below -2°C.

- **Fifth Avenue:** Showed **Caution** after I adjusted its simulated sensor ranges. Its ice thickness stayed between 25 and 30 cm, and its surface temperature stayed between -2°C and 0°C.

- **NAC:** Changed between **Caution** and **Unsafe** because its surface temperature sometimes went above 0°C or its ice thickness dropped below 25 cm.

- **Overall Safety Status:** The dashboard displays the worst safety status of the three locations. For example, if one location is Unsafe, the overall system status will also be Unsafe.

The results show that the system can identify different ice conditions and calculate the safety status for each location based on the simulated readings.

### System Performance Observations

During testing, I observed the following:

- Each sensor sends a reading every 10 seconds, resulting in approximately 30 readings per location in a complete 5-minute window.

- Some windows contained 29 readings because of the timing of incoming messages. Windows affected by stopping or restarting the simulator may contain fewer readings.

- The processed results appeared in Cosmos DB and Blob Storage shortly after each 5-minute window ended.

- The dashboard automatically refreshed every 30 seconds without reloading the entire page.

- The three sensors send approximately 1,080 messages per hour. Since the IoT Hub Free tier allows 8,000 messages per day, the simulator can run for approximately 7 hours per day before reaching the daily limit, assuming no other messages use the quota.

Overall, the system successfully collected, processed, stored, and displayed the simulated sensor data during testing.

---

## 10. Challenges and Solutions

During the development and testing of this project, I faced several challenges. The following sections explain the problems I encountered and how I solved them.

### Challenge 1: Cosmos DB Region Availability

**Problem:** When I tried to create the Cosmos DB account, Canada Central was not available under my Azure for Students subscription.

**Solution:** I created the Cosmos DB account in East US 2 and kept the other Azure resources in Canada Central. Stream Analytics and Azure App Service were still able to connect to Cosmos DB, even though it was located in a different region.

### Challenge 2: GitHub Actions Deployment Failure

**Problem:** The first dashboard deployment through GitHub Actions failed during the Azure login step with the error "No subscriptions found".

**Solution:** The deployment identity permissions needed more time to take effect. I waited approximately two minutes and ran the failed job again. The deployment completed successfully.

### Challenge 3: Displaying All Three Safety Statuses

**Problem:** During testing, Fifth Avenue did not consistently show the Caution status. This made it difficult to demonstrate all three safety statuses on the dashboard.

**Solution:** I adjusted the ice thickness and surface temperature ranges for Fifth Avenue in the `config/sensor_config.json` file. This allowed Fifth Avenue to consistently meet the Caution conditions without meeting the Safe conditions. After this change, I was able to demonstrate Safe, Caution, and Unsafe on the dashboard at the same time.

### Challenge 4: Missing Data After Changing the Configuration

**Problem:** After changing the sensor configuration, I noticed that no new readings were appearing on the dashboard. The simulator was still stopped because I had used the same terminal to run Git commands.

**Solution:** I restarted the simulator and opened a separate terminal for Git commands. This allowed the simulator to continue sending sensor readings while I committed and pushed my changes to GitHub.

---

## 11. AI Tools Disclosure

### AI Tools Used

- **Tool:** Claude (Anthropic)
- **Purpose:** Code generation, debugging, documentation
- **Extent:**
  - **AI-generated:** I used Claude to help me write the initial code for the sensor simulator, Stream Analytics query, and dashboard (both back end and front end). I also used it to review my architecture diagram, organize my README, and help troubleshoot errors during testing and deployment.
  - **My own work:** I designed and created the architecture diagram, set up and configured all the Azure services myself, ran and tested the entire system, and made changes to the code, including adjusting the sensor ranges for Fifth Avenue. I rewrote the README sections in my own words, captured and annotated all the screenshots, and recorded and narrated the demonstration video.  I reviewed all the code and can explain how each part works.

---

## 12. References

### Libraries Used

**Sensor Simulation (Python):**

- [azure-iot-device](https://pypi.org/project/azure-iot-device/) - Sends the sensor readings to Azure IoT Hub
- [python-dotenv](https://pypi.org/project/python-dotenv/) - Loads the device connection strings from the `.env` file

**Web Dashboard (Node.js):**

- [Express](https://expressjs.com/) - Web server and API endpoints
- [@azure/cosmos](https://www.npmjs.com/package/@azure/cosmos) - Reads the processed data from Cosmos DB
- [dotenv](https://www.npmjs.com/package/dotenv) - Loads the Cosmos DB settings from the `.env` file
- [Chart.js](https://www.chartjs.org/docs/latest/) - Displays the historical charts

### Other Resources

- CST8916 course labs (IoT Hub lab and Event Hubs lab)
- [Azure IoT Hub documentation](https://learn.microsoft.com/en-us/azure/iot-hub/)
- [Azure Stream Analytics windowing functions](https://learn.microsoft.com/en-us/azure/stream-analytics/stream-analytics-window-functions)
- [Azure Cosmos DB for NoSQL documentation](https://learn.microsoft.com/en-us/azure/cosmos-db/nosql/)
- [Stream Analytics Blob Storage output](https://learn.microsoft.com/en-us/azure/stream-analytics/blob-storage-azure-data-lake-gen2-output)
- [Deploy a Node.js web app to Azure App Service](https://learn.microsoft.com/en-us/azure/app-service/quickstart-nodejs)