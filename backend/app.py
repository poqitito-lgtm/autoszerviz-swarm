import os
import time
import psycopg2
from psycopg2.extras import RealDictCursor
from flask import Flask, request, jsonify

app = Flask(__name__)

def get_db_password():
    secret_path = os.environ.get("DB_PASSWORD_FILE")
    if secret_path and os.path.exists(secret_path):
        with open(secret_path, "r") as f:
            return f.read().strip()
    return os.environ.get("DB_PASSWORD", "titkosjelszo")

def get_db_connection():
    return psycopg2.connect(
        host=os.environ.get("DB_HOST", "db"),
        database=os.environ.get("DB_NAME", "autoszerviz"),
        user=os.environ.get("DB_USER", "szerviz_user"),
        password=get_db_password()
    )

def init_db():
    retries = 10
    while retries > 0:
        try:
            conn = get_db_connection()
            cur = conn.cursor()
            cur.execute("""
                CREATE TABLE IF NOT EXISTS appointments (
                    id SERIAL PRIMARY KEY,
                    customer_name VARCHAR(100) NOT NULL,
                    license_plate VARCHAR(20) NOT NULL,
                    service_type VARCHAR(100) NOT NULL,
                    appointment_date DATE NOT NULL,
                    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
                );
            """)
            conn.commit()
            cur.close()
            conn.close()
            print("Adatbázis sikeresen inicializálva.")
            return
        except Exception as e:
            print(f"Várakozás az adatbázisra... ({e})")
            retries -= 1
            time.sleep(3)

init_db()

@app.route("/api/health", methods=["GET"])
def health():
    return jsonify({"status": "ok", "container": os.uname().nodename}), 200

@app.route("/api/appointments", methods=["GET"])
def get_appointments():
    conn = get_db_connection()
    cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute("SELECT id, customer_name, license_plate, service_type, TO_CHAR(appointment_date, 'YYYY-MM-DD') as appointment_date FROM appointments ORDER BY appointment_date ASC, id DESC;")
    rows = cur.fetchall()
    cur.close()
    conn.close()
    return jsonify(rows), 200

@app.route("/api/appointments", methods=["POST"])
def create_appointment():
    data = request.get_json()
    if not data or not all(k in data for k in ("customer_name", "license_plate", "service_type", "appointment_date")):
        return jsonify({"error": "Minden mező kitöltése kötelező!"}), 400

    conn = get_db_connection()
    cur = conn.cursor(cursor_factory=RealDictCursor)
    cur.execute(
        """
        INSERT INTO appointments (customer_name, license_plate, service_type, appointment_date)
        VALUES (%s, %s, %s, %s)
        RETURNING id, customer_name, license_plate, service_type, TO_CHAR(appointment_date, 'YYYY-MM-DD') as appointment_date;
        """,
        (data["customer_name"], data["license_plate"].upper(), data["service_type"], data["appointment_date"])
    )
    new_row = cur.fetchone()
    conn.commit()
    cur.close()
    conn.close()
    return jsonify(new_row), 201

@app.route("/api/appointments/<int:app_id>", methods=["DELETE"])
def delete_appointment(app_id):
    conn = get_db_connection()
    cur = conn.cursor()
    cur.execute("DELETE FROM appointments WHERE id = %s;", (app_id,))
    conn.commit()
    cur.close()
    conn.close()
    return jsonify({"deleted": app_id}), 200

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
