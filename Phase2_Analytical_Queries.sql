-- Pharma Cold Chain DAWH - Phase 2 Analytical Queries
-- Database: pharma_dwh | Schema: mart

-- ============================================================
-- QUERY 1: Latest stock risk by warehouse and medicine
-- ============================================================
WITH latest_snapshot AS (
    SELECT warehouse_fk, med_fk, MAX(snapshot_date_fk) AS latest_date
    FROM mart.fact_inventory_snapshot
    GROUP BY warehouse_fk, med_fk
),
current_stock AS (
    SELECT f.*
    FROM mart.fact_inventory_snapshot f
    JOIN latest_snapshot ls
      ON f.warehouse_fk = ls.warehouse_fk
     AND f.med_fk = ls.med_fk
     AND f.snapshot_date_fk = ls.latest_date
)
SELECT
    w.warehouse_name,
    m.medicine_name,
    f.stock_status,
    COUNT(*) AS lot_snapshots,
    SUM(f.available_qty_packs) AS available_stock_packs,
    ROUND(AVG(f.days_of_supply), 2) AS avg_days_of_supply,
    SUM(f.suggested_replenishment_packs) AS suggested_replenishment_packs
FROM current_stock f
JOIN mart.dim_warehouse w ON f.warehouse_fk = w.warehouse_pk
JOIN mart.dim_medicine m ON f.med_fk = m.med_pk
GROUP BY w.warehouse_name, m.medicine_name, f.stock_status
ORDER BY
    CASE LOWER(f.stock_status)
        WHEN 'stockout' THEN 1
        WHEN 'below reorder point' THEN 2
        WHEN 'overstock' THEN 3
        WHEN 'healthy' THEN 4
        ELSE 5
    END,
    SUM(f.suggested_replenishment_packs) DESC;

-- QUERY 1A: Summary of latest stock status categories
WITH latest_snapshot AS (
    SELECT warehouse_fk, med_fk, MAX(snapshot_date_fk) AS latest_date
    FROM mart.fact_inventory_snapshot
    GROUP BY warehouse_fk, med_fk
),
current_stock AS (
    SELECT f.*
    FROM mart.fact_inventory_snapshot f
    JOIN latest_snapshot ls
      ON f.warehouse_fk = ls.warehouse_fk
     AND f.med_fk = ls.med_fk
     AND f.snapshot_date_fk = ls.latest_date
)
SELECT
    stock_status,
    COUNT(*) AS lot_snapshots,
    SUM(available_qty_packs) AS total_available_packs,
    SUM(suggested_replenishment_packs) AS total_replenishment_packs
FROM current_stock
GROUP BY stock_status
ORDER BY
    CASE LOWER(stock_status)
        WHEN 'stockout' THEN 1
        WHEN 'below reorder point' THEN 2
        WHEN 'overstock' THEN 3
        WHEN 'healthy' THEN 4
        ELSE 5
    END;

-- ============================================================
-- QUERY 2: Expiry risk by warehouse and 30/60/90-day window
-- Each lot is counted at its first snapshot within each window.
-- ============================================================
WITH expiry_lots AS (
    SELECT
        f.inventorysnapshotid,
        f.warehouse_fk,
        f.med_fk,
        f.days_to_expiry,
        f.closing_qty_packs,
        f.expiry_at_risk_value_usd,
        CASE
            WHEN f.days_to_expiry BETWEEN 0 AND 30 THEN '0-30 Days'
            WHEN f.days_to_expiry BETWEEN 31 AND 60 THEN '31-60 Days'
            WHEN f.days_to_expiry BETWEEN 61 AND 90 THEN '61-90 Days'
        END AS expiry_window,
        ROW_NUMBER() OVER (
            PARTITION BY f.inventorysnapshotid,
                CASE
                    WHEN f.days_to_expiry BETWEEN 0 AND 30 THEN '0-30 Days'
                    WHEN f.days_to_expiry BETWEEN 31 AND 60 THEN '31-60 Days'
                    WHEN f.days_to_expiry BETWEEN 61 AND 90 THEN '61-90 Days'
                END
            ORDER BY f.snapshot_date_fk
        ) AS rn
    FROM mart.fact_inventory_snapshot f
    WHERE f.days_to_expiry BETWEEN 0 AND 90
)
SELECT
    w.warehouse_name,
    e.expiry_window,
    COUNT(*) AS inventory_lots,
    SUM(e.closing_qty_packs) AS stock_packs,
    ROUND(SUM(e.expiry_at_risk_value_usd)::numeric, 2) AS expiry_risk_value_usd
FROM expiry_lots e
JOIN mart.dim_warehouse w ON e.warehouse_fk = w.warehouse_pk
WHERE e.rn = 1
GROUP BY w.warehouse_name, e.expiry_window
ORDER BY
    CASE e.expiry_window
        WHEN '0-30 Days' THEN 1
        WHEN '31-60 Days' THEN 2
        ELSE 3
    END,
    expiry_risk_value_usd DESC;

-- ============================================================
-- QUERY 3: FEFO compliance percentage by warehouse
-- Formula: compliant lot snapshots / all lot snapshots * 100
-- ============================================================
SELECT
    w.warehouse_name,
    COUNT(*) AS total_lot_snapshots,
    COUNT(*) FILTER (
        WHERE LOWER(COALESCE(s.fefo_compliance_flag::text, ''))
        IN ('y', 'yes', 'true', '1')
    ) AS fefo_compliant_lot_snapshots,
    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE LOWER(COALESCE(s.fefo_compliance_flag::text, ''))
            IN ('y', 'yes', 'true', '1')
        ) / NULLIF(COUNT(*), 0),
        2
    ) AS fefo_compliance_pct
FROM mart.fact_inventory_snapshot f
JOIN mart.dim_warehouse w ON f.warehouse_fk = w.warehouse_pk
JOIN mart.dim_inventory_status s ON f.inv_status_fk = s.inv_status_pk
GROUP BY w.warehouse_name
ORDER BY fefo_compliance_pct ASC;
