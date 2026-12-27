from datetime import datetime, timedelta
from pathlib import Path

import psycopg2
from airflow import DAG
from airflow.operators.python import PythonOperator

DB_CONFIG = {
    "host": "postgres",
    "port": 5432,
    "dbname": "pharma_dwh",
    "user": "airflow",
    "password": "airflow",
}

SQL_FILE = Path("/opt/airflow/scripts/load_phase2_fact.sql")


def validate_sql():
    if not SQL_FILE.exists():
        raise FileNotFoundError(f"SQL file not found: {SQL_FILE}")

    if not SQL_FILE.read_text().strip():
        raise ValueError("Inventory SQL file is empty")

    print("Inventory SQL file validation successful.")


def load_inventory_fact():
    sql = SQL_FILE.read_text()

    conn = psycopg2.connect(**DB_CONFIG)
    try:
        with conn.cursor() as cur:
            cur.execute(sql)
            print(f"Inserted rows: {cur.rowcount}")
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def verify_inventory_fact():
    conn = psycopg2.connect(**DB_CONFIG)
    try:
        with conn.cursor() as cur:
            cur.execute("""
                SELECT COUNT(*)
                FROM mart.fact_inventory_snapshot
            """)
            total_rows = cur.fetchone()[0]

            cur.execute("""
                SELECT COUNT(*)
                FROM (
                    SELECT snapshot_date_fk, inventorysnapshotid
                    FROM mart.fact_inventory_snapshot
                    GROUP BY snapshot_date_fk, inventorysnapshotid
                    HAVING COUNT(*) > 1
                ) duplicates
            """)
            duplicate_groups = cur.fetchone()[0]

            print(f"Total inventory fact rows: {total_rows}")
            print(f"Duplicate groups: {duplicate_groups}")

            if duplicate_groups > 0:
                raise ValueError("Duplicate inventory snapshot records found")
    finally:
        conn.close()


default_args = {
    "owner": "airflow",
    "retries": 2,
    "retry_delay": timedelta(minutes=2),
}

with DAG(
    dag_id="build_inventory_mart",
    default_args=default_args,
    description="Validate, load and verify Phase 2 inventory fact data",
    start_date=datetime(2026, 12, 9),
    schedule=None,
    catchup=False,
    tags=["phase2", "inventory"],
) as dag:

    validate = PythonOperator(
        task_id="validate_inventory_sql",
        python_callable=validate_sql,
    )

    load = PythonOperator(
        task_id="load_inventory_fact",
        python_callable=load_inventory_fact,
    )

    verify = PythonOperator(
        task_id="verify_inventory_fact",
        python_callable=verify_inventory_fact,
    )

    validate >> load >> verify
