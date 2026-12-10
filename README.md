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