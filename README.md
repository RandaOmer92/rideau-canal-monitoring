# Rideau Canal Skateway - Real-Time Ice Monitoring System

**CST8916 - Remote Data and Real-time Applications . Final Project . Fall 2026**

This project is a real-time monitoring system for the Rideau Canal Skateway in Ottawa. It uses simulated IoT sensors at three locations to collect ice and weather data and send it to Azure IoT Hub.

Azure Stream Analytics processes the data every 5 minutes and determines the safety status of each location. The processed data is stored in Azure Cosmos DB and Azure Blob Storage. A web dashboard hosted on Azure App Service displays the latest ice conditions, safety statuses, and historical trends.

---

## 1. Student Information

- **Name:** Randa Omer

- **Student ID:** 041079985

- **Course:** CST8916 - Remote Data and Real-time Applications, Fall 2026

| Repository | Link |
|---|---|
| Main documentation (this repository) | https://github.com/RandaOmer92/rideau-canal-monitoring |
| Sensor simulation | https://github.com/RandaOmer92/rideau-canal-sensor-simulation |
| Web dashboard | https://github.com/RandaOmer92/rideau-canal-dashboard |

---

## 2. Scenario Overview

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

## 3. System Architecture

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