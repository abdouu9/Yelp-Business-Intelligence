
import json
import time
import pyodbc


# ============================================================
# 1. CONFIGURATION
# ============================================================

DATA_PATH = r"C:\Projects\Yelp business Intelligence\yelp_dataset"

# Replace these values with your SQL Server connection details.
CONNECTION_STRING = (
    'DRIVER={ODBC Driver 18 for SQL Server};'
    'SERVER=LAPTOP\\SQLEXPRESS;'
    'DATABASE=YelpDatabase;'
    'Trusted_Connection=yes;'
    "TrustServerCertificate=yes;"
)

# Batch sizes
BATCH_SIZES = {
    "business": 5000,
    "checkin": 50000,
    "review": 20000,
    "tip": 20000,
    "user": 30000
}


# ============================================================
# 2. DATA TRANSFORMATIONS
# ============================================================

def to_json(value):
    return json.dumps(value) if value is not None else None


def transform_business(record):
    return (
        record["business_id"],
        record["name"],
        record["address"],
        record["city"],
        record["state"],
        record["postal_code"],
        record["latitude"],
        record["longitude"],
        record["stars"],
        record["review_count"],
        record["is_open"],
        to_json(record["attributes"]),
        to_json(record["categories"]),
        to_json(record["hours"])
    )


def transform_checkin(record):
    return (
        record["business_id"],
        record["date"]
    )


def transform_review(record):
    return (
        record["review_id"],
        record["user_id"],
        record["business_id"],
        record["stars"],
        record["useful"],
        record["funny"],
        record["cool"],
        record["text"],
        record["date"]
    )


def transform_tip(record):
    return (
        record["user_id"],
        record["business_id"],
        record["text"],
        record["date"],
        record["compliment_count"]
    )


def transform_user(record):
    return (
        record["user_id"],
        record["name"],
        record["review_count"],
        record["yelping_since"],
        record["useful"],
        record["funny"],
        record["cool"],
        to_json(record["elite"]),
        to_json(record["friends"]),
        record["fans"],
        record["average_stars"],
        record["compliment_hot"],
        record["compliment_more"],
        record["compliment_profile"],
        record["compliment_cute"],
        record["compliment_list"],
        record["compliment_note"],
        record["compliment_plain"],
        record["compliment_cool"],
        record["compliment_funny"],
        record["compliment_writer"],
        record["compliment_photos"]
    )


# ============================================================
# 3. SQL INSERT QUERIES
# ============================================================

QUERIES = {

    "business": """
        INSERT INTO bronze.business (
            business_id, name, address, city, state, postal_code,
            latitude, longitude, stars, review_count, is_open,
            attributes, categories, hours
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    """,

    "checkin": """
        INSERT INTO bronze.checkin (
            business_id, [date]
        )
        VALUES (?, ?)
    """,

    "review": """
        INSERT INTO bronze.review (
            review_id, user_id, business_id, stars,
            useful, funny, cool, [text], [date]
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    """,

    "tip": """
        INSERT INTO bronze.tip (
            user_id, business_id, [text], [date],
            compliment_count
        )
        VALUES (?, ?, ?, ?, ?)
    """,

    "user": """
        INSERT INTO bronze.[user] (
            user_id, name, review_count, yelping_since,
            useful, funny, cool, elite, friends, fans,
            average_stars, compliment_hot, compliment_more,
            compliment_profile, compliment_cute, compliment_list,
            compliment_note, compliment_plain, compliment_cool,
            compliment_funny, compliment_writer, compliment_photos
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    """
}


# ============================================================
# 4. REUSABLE LOADING FUNCTION
# ============================================================

def load_jsonl_to_sql(
    conn,
    table_name,
    file_name,
    transform,
    batch_size,
):

    cursor = conn.cursor()
    cursor.fast_executemany = True

    file_path = f"{DATA_PATH}\\{file_name}"
    query = QUERIES[table_name]

    batch = []
    total_loaded = 0
    start_time = time.time()
    print("\n" + "=" * 55)
    print(f"Loading table: bronze.{table_name}")
    print("=" * 55)

    try:

        # Empty the table before reloading
        cursor.execute(f"TRUNCATE TABLE bronze.[{table_name}]")
        conn.commit()

        print(f"Table bronze.{table_name} truncated.")

        with open(file_path, "r", encoding="utf-8") as file:

            for line in file:

                record = json.loads(line)

                batch.append(transform(record))

                # Insert records when batch is full
                if len(batch) >= batch_size:

                    cursor.executemany(query, batch)
                    conn.commit()

                    total_loaded += len(batch)

                    print(f"Loaded {total_loaded:,} records.")

                    batch.clear()

            # Insert remaining records
            if batch:

                cursor.executemany(query, batch)
                conn.commit()

                total_loaded += len(batch)

                print(f"Loaded {total_loaded:,} records.")

        elapsed_time = time.time() - start_time

        print("-" * 55)
        print(f"Table: bronze.{table_name}")
        print(f"Total records loaded: {total_loaded:,}")
        print(f"Execution time: {elapsed_time:.2f} seconds")
        print("Loading completed successfully.")

    except Exception as e:

        conn.rollback()

        print(f"\nError loading bronze.{table_name}: {e}")

        raise

    finally:
        cursor.close()


# ============================================================
# 5. MAIN EXECUTION
# ============================================================

def main():

    conn = None

    try:

        print("Connecting to SQL Server...")

        conn = pyodbc.connect(CONNECTION_STRING)

        print("Connection established successfully.")

        # Business
        load_jsonl_to_sql(
            conn,
            "business",
            "business.json",
            transform_business,
            BATCH_SIZES["business"]
        )

        # Check-in
        load_jsonl_to_sql(
            conn,
            "checkin",
            "checkin.json",
            transform_checkin,
            BATCH_SIZES["checkin"]
        )

        # Reviews
        load_jsonl_to_sql(
            conn,
            "review",
            "review.json",
            transform_review,
            BATCH_SIZES["review"]
        )

        # Tips
        load_jsonl_to_sql(
            conn,
            "tip",
            "tip.json",
            transform_tip,
            BATCH_SIZES["tip"]
        )

        # Users
        load_jsonl_to_sql(
            conn,
            "user",
            "user.json",
            transform_user,
            BATCH_SIZES["user"],
        )

        print("\n" + "=" * 55)
        print("ALL BRONZE TABLES LOADED SUCCESSFULLY")
        print("=" * 55)

    except Exception as e:

        print(f"\nBRONZE LOADING PROCESS FAILED: {e}")

    finally:

        if conn:
            conn.close()
            print("\nSQL Server connection closed.")


if __name__ == "__main__":
    main()
