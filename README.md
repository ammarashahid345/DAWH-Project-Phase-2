# DAWH-Project-Phase-2
Group Members : Ammara Shahid (36238), Zunaira Hassan (36225)
# Phase 2 – Inventory, Expiry & Replenishment Data Warehouse

## Project Overview

Phase 2 focuses on developing an Inventory and Replenishment Data Mart for a pharmaceutical cold supply chain.

The main objective is to reduce warehouse stockouts, prevent overstocking, monitor near-expiry medicines, and improve inventory management through data-driven insights.

The solution uses an automated Data Warehouse pipeline to transform pharmaceutical supply chain data into analytical information for warehouse managers and business stakeholders.

## Technologies Used

- **Apache Airflow** – Workflow orchestration and pipeline automation.
- **PostgreSQL** – Data warehouse database.
- **Python** – Data processing and synthetic data generation.
- **Docker** – Containerized project environment.
- **Power BI** – Inventory intelligence and business dashboards.
- **Grafana** – Data warehouse and pipeline monitoring.
- **SQL** – Dimensional transformations and analytical queries.

## Data Sources

Phase 2 primarily uses the following datasets:

1. Manufacturing Data
2. Manufacturer Delivery Data
3. Warehouse Inventory Data
4. Conformed Medicine Dimension

## Data Warehouse Design

The Phase 2 data mart follows a dimensional modelling approach.

**Main Fact Table:**
- `mart.fact_inventory_snapshot`

**Dimension Tables:**
- `mart.dim_date`
- `mart.dim_medicine`
- `mart.dim_warehouse`
- `mart.dim_batch`
- `mart.dim_inventory_status`
- `mart.dim_storage_zone`
- `mart.dim_inbound_junk`

The inventory fact table stores inventory snapshots and analytical measures such as available stock, closing quantity, days to expiry, days of supply, stock status, FEFO compliance, and suggested replenishment.

## Data Engineering Pipeline

The pipeline is orchestrated using Apache Airflow.

Main processing stages:

1. Generate synthetic records to simulate new pharmaceutical supply chain activity.
2. Ingest new source data.
3. Validate and process the incoming records.
4. Transform and load inventory data into the dimensional data warehouse.
5. Execute analytical SQL queries.
6. Refresh Power BI dashboards to reflect updated inventory information.

## Analytical Business Questions

Three analytical SQL queries were developed and executed in PostgreSQL.

### 1. Stockout, Reorder and Overstock Analysis

Identifies warehouses and medicines with stockout risk, below-reorder stock, healthy stock, and overstock conditions.

**Key result:** 216 stockout lots with 2,029,720 suggested replenishment packs.

### 2. Expiry Risk Analysis

Calculates inventory quantities and financial risk across three expiry windows:

- 0–30 days
- 31–60 days
- 61–90 days

**Key result:** New England Cold Chain Hub shows the highest expiry risk value across the three windows.

### 3. FEFO Compliance Analysis

Evaluates First Expired, First Out (FEFO) compliance across all six warehouses.

**Key result:** Southern Distribution Center has the highest compliance at 96.50%, while Southeast Distribution Center has the lowest at 96.26%.

## Dashboard and Monitoring

The Phase 2 solution supports inventory analysis through Power BI and pipeline monitoring through Grafana.

Key inventory indicators include:

- Available Stock (Packs)
- Expiry Risk Value
- FEFO Compliance Percentage
- Suggested Replenishment

## Data Refresh and Validation

Synthetic refresh cycles were implemented to demonstrate incremental data loading.

The pipeline preserves historical warehouse data and adds new records instead of replacing existing records.

Inventory fact table validation includes checks for duplicate inventory snapshots and missing dimension references.

## Repository Contents

- `Phase2_Analytical_Queries.sql` – Analytical SQL queries for inventory, expiry risk, and FEFO compliance.
- Airflow DAGs and supporting pipeline scripts.
- Data warehouse transformation scripts.
- Project documentation and supporting files.

## Conclusion

The Phase 2 Inventory and Replenishment Data Mart provides an analytical foundation for pharmaceutical inventory management.

By combining automated data engineering, dimensional modelling, SQL analytics, and BI dashboards, the solution helps stakeholders identify stock shortages, manage expiry exposure, and monitor warehouse inventory rotation practices.

**Project:** Data Analytics and Warehousing – Fall 2026  
**Phase:** 2 – Inventory, Expiry & Replenishment Data Mart
