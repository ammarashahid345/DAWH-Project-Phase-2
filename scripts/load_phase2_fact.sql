INSERT INTO mart.fact_inventory_snapshot (
    snapshot_date_fk,
    expiry_date_fk,
    med_fk,
    warehouse_fk,
    location_fk,
    batch_fk,
    zone_fk,
    inv_status_fk,
    inbound_junk_fk,
    inventorysnapshotid,
    warehouselotid,
    inboundshipmentid,
    inboundshipmentlinenumber,
    opening_qty_packs,
    received_qty_packs,
    putaway_qty_packs,
    quarantine_qty_packs,
    available_qty_packs,
    reserved_qty_packs,
    picked_qty_packs,
    shipped_qty_packs,
    transferin_qty_packs,
    transferout_qty_packs,
    damaged_qty_packs,
    expired_qty_packs,
    adjustment_qty_packs,
    closing_qty_packs,
    days_to_expiry,
    cycle_count_variance_packs,
    dock_to_stock_hours,
    order_picking_accuracy_pct,
    allocated_bin_capacity_packs,
    unit_manufacturing_cost_usd,
    inventory_value_usd,
    expiry_at_risk_value_usd,
    expired_value_usd,
    stockout_risk_flag,
    days_of_supply,
    suggested_replenishment_packs,
    avg_daily_shipped_28d,
    reorder_point_packs,
    stock_status
)
WITH daily AS (
    SELECT
        "WarehouseID" AS warehouse_id,
        "MedicineID" AS medicine_id,
        DATE '1899-12-30' + "SnapshotDate"::INTEGER AS snapshot_date,
        SUM("ShippedQuantityPacks"::INTEGER) AS daily_shipped,
        SUM("AvailableQuantityPacks"::INTEGER) AS daily_available
    FROM raw.warehouse_data
    GROUP BY 1, 2, 3
),
rolling AS (
    SELECT
        *,
        COUNT(*) OVER (
            PARTITION BY warehouse_id, medicine_id
            ORDER BY snapshot_date
            RANGE BETWEEN INTERVAL '27 days' PRECEDING AND CURRENT ROW
        ) AS available_days,
        SUM(daily_shipped) OVER (
            PARTITION BY warehouse_id, medicine_id
            ORDER BY snapshot_date
            RANGE BETWEEN INTERVAL '27 days' PRECEDING AND CURRENT ROW
        ) AS shipped_28d
    FROM daily
),
metrics AS (
    SELECT
        r.*,
        CASE WHEN available_days = 28
             THEN ROUND(shipped_28d / 28.0, 2)
        END AS avg_shipped,
        m.safety_stock_days,
        m.manufacturing_lead_time_days,
        m.reorder_review_cycle_days
    FROM rolling r
    JOIN mart.dim_medicine m
        ON r.medicine_id = m.medicine_id
),
source_data AS (
    SELECT
        w.*,
        DATE '1899-12-30' + w."SnapshotDate"::INTEGER AS snapshot_date,
        DATE '1899-12-30' + w."BatchExpiryDate"::INTEGER AS expiry_date,
        d."DestinationCity" AS destination_city,
        d."DestinationState" AS destination_state,
        d."DestinationCountryCode" AS destination_country,
        d."TransportMode",
        d."ColdChainRequiredFlag",
        d."OnTimeDeliveryFlag",
        d."InFullDeliveryFlag",
        d."OTIFFlag",
        m."UnitManufacturingCostUSD"::NUMERIC AS unit_cost,
        dm.med_pk,
        dw.warehouse_pk,
        dl.location_pk,
        db.batch_pk,
        dz.zone_pk,
        ds.inv_status_pk,
        dj.inbound_junk_pk,
        mt.avg_shipped,
        mt.daily_available,
        mt.safety_stock_days,
        mt.manufacturing_lead_time_days,
        mt.reorder_review_cycle_days,
        CASE WHEN mt.avg_shipped IS NOT NULL
             THEN CEIL(
                 mt.avg_shipped *
                 (mt.safety_stock_days + mt.manufacturing_lead_time_days)
             )
        END AS reorder_point
    FROM raw.warehouse_data w
    JOIN raw.manufacturer_delivery_data d
        ON w."InboundShipmentID" = d."ShipmentID"
       AND w."InboundShipmentLineNumber" = d."ShipmentLineNumber"
    JOIN raw.master_data m
        ON w."MedicineID" = m."MedicineID"
    JOIN mart.dim_medicine dm
        ON w."MedicineID" = dm.medicine_id
    JOIN mart.dim_warehouse dw
        ON w."WarehouseID" = dw.warehouse_id
    JOIN mart.dim_location dl
        ON TRIM(d."DestinationCity") = TRIM(dl.city)
       AND TRIM(d."DestinationState") = TRIM(dl.state_code)
       AND TRIM(d."DestinationCountryCode") = TRIM(dl.country_code)
    JOIN mart.dim_batch db
        ON w."ProductionBatchID" = db.production_batch_id
    JOIN mart.dim_storage_zone dz
        ON w."StorageZoneID" = dz.storage_zone_id
    JOIN mart.dim_inventory_status ds
        ON w."InventoryStatus" = ds.inventory_status
       AND w."StockoutFlag" = ds.stockout_flag
       AND w."NearExpiryFlag" = ds.near_expiry_flag
       AND w."FEFOComplianceFlag" = ds.fefo_compliance_flag
       AND w."CycleCountPerformedFlag" = ds.cycle_count_flag
       AND ds.expiry_bucket =
           CASE
               WHEN w."DaysToExpiry"::INTEGER <= 0 THEN 'Expired'
               WHEN w."DaysToExpiry"::INTEGER <= 30 THEN '1-30 Days'
               WHEN w."DaysToExpiry"::INTEGER <= 60 THEN '31-60 Days'
               WHEN w."DaysToExpiry"::INTEGER <= 90 THEN '61-90 Days'
               ELSE 'Above 90 Days'
           END
       AND w."WarehouseActivityStatus" = ds.warehouse_activity_status
    JOIN mart.dim_inbound_junk dj
        ON d."TransportMode" = dj.transport_mode
       AND d."ColdChainRequiredFlag" = dj.cold_chain_required_flag
       AND d."OnTimeDeliveryFlag" = dj.on_time_delivery_flag
       AND d."InFullDeliveryFlag" = dj.in_full_delivery_flag
       AND d."OTIFFlag" = dj.otif_flag
    JOIN metrics mt
        ON w."WarehouseID" = mt.warehouse_id
       AND w."MedicineID" = mt.medicine_id
       AND DATE '1899-12-30' + w."SnapshotDate"::INTEGER = mt.snapshot_date
)
SELECT
    dd.date_pk,
    ed.date_pk,
    s.med_pk,
    s.warehouse_pk,
    s.location_pk,
    s.batch_pk,
    s.zone_pk,
    s.inv_status_pk,
    s.inbound_junk_pk,
    s."InventorySnapshotID",
    s."WarehouseLotID",
    s."InboundShipmentID",
    s."InboundShipmentLineNumber"::SMALLINT,
    s."OpeningQuantityPacks"::INTEGER,
    s."ReceivedQuantityPacks"::INTEGER,
    s."PutawayQuantityPacks"::INTEGER,
    s."QuarantineQuantityPacks"::INTEGER,
    s."AvailableQuantityPacks"::INTEGER,
    s."ReservedQuantityPacks"::INTEGER,
    s."PickedQuantityPacks"::INTEGER,
    s."ShippedQuantityPacks"::INTEGER,
    s."TransferInQuantityPacks"::INTEGER,
    s."TransferOutQuantityPacks"::INTEGER,
    s."DamagedQuantityPacks"::INTEGER,
    s."ExpiredQuantityPacks"::INTEGER,
    s."AdjustmentQuantityPacks"::INTEGER,
    s."ClosingQuantityPacks"::INTEGER,
    s."DaysToExpiry"::SMALLINT,
    s."CycleCountVariancePacks"::INTEGER,
    NULLIF(BTRIM(s."DockToStockHours"), '')::NUMERIC(6,2),
    NULLIF(BTRIM(s."OrderPickingAccuracyPct"), '')::NUMERIC(5,2),
    s."AllocatedBinCapacityPacks"::INTEGER,
    s.unit_cost,
    s."ClosingQuantityPacks"::NUMERIC * s.unit_cost,
    CASE
        WHEN s."DaysToExpiry"::INTEGER BETWEEN 0 AND 90
        THEN s."ClosingQuantityPacks"::NUMERIC * s.unit_cost
        ELSE 0
    END,
    s."ExpiredQuantityPacks"::NUMERIC * s.unit_cost,
    CASE
        WHEN s.avg_shipped IS NULL THEN NULL
        WHEN s.daily_available <= s.reorder_point THEN 'Y'
        ELSE 'N'
    END,
    CASE
        WHEN s.avg_shipped > 0
        THEN ROUND(s.daily_available / s.avg_shipped, 1)
    END,
    CASE
    WHEN s.avg_shipped IS NOT NULL
         AND s.daily_available <= s.reorder_point
    THEN GREATEST(
        0,
        CEIL(
            s.avg_shipped *
            (s.safety_stock_days +
             s.manufacturing_lead_time_days +
             s.reorder_review_cycle_days)
        ) - s.daily_available
    )::INTEGER
    WHEN s.avg_shipped IS NOT NULL THEN 0
    END,
    s.avg_shipped,
    s.reorder_point::INTEGER,
    CASE
        WHEN s.avg_shipped IS NULL THEN 'Insufficient history'
        WHEN s.avg_shipped = 0 THEN 'No recent demand'
        WHEN s.daily_available = 0 THEN 'Stockout'
        WHEN s.daily_available <= s.reorder_point THEN 'Below reorder point'
        WHEN s.daily_available / s.avg_shipped >
             (s.safety_stock_days +
              s.manufacturing_lead_time_days +
              s.reorder_review_cycle_days)
        THEN 'Overstock'
        ELSE 'Healthy'
    END
FROM source_data s
JOIN mart.dim_date dd
    ON s.snapshot_date = dd.full_date
JOIN mart.dim_date ed
    ON s.expiry_date = ed.full_date
WHERE NOT EXISTS (
    SELECT 1
    FROM mart.fact_inventory_snapshot f
    WHERE f.snapshot_date_fk = dd.date_pk
      AND f.inventorysnapshotid = s."InventorySnapshotID"
);
