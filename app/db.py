import os
from pathlib import Path

import pyodbc
from dotenv import load_dotenv

# Ruta explícita al .env de la raíz: db.py lo importan tanto la app Streamlit
# (que corre desde app/) como los scripts de ETL, con directorios de trabajo distintos.
load_dotenv(Path(__file__).resolve().parent.parent / ".env")

SERVER   = os.getenv('MSSQL_SERVER',   'localhost,1435')  # contenedor mesaapp
DATABASE = os.getenv('MSSQL_DATABASE', 'mesa')
USERNAME = os.getenv('MSSQL_USER',     'SA')
PASSWORD = os.environ['SA_PASSWORD']   # sin default: falla claro si no está el .env

CONNECTION_STRING = (
    f"DRIVER={{ODBC Driver 18 for SQL Server}};"
    f"SERVER={SERVER};"
    f"DATABASE={DATABASE};"
    f"UID={USERNAME};"
    f"PWD={PASSWORD};"
    f"TrustServerCertificate=yes;"
)

def get_connection():
    return pyodbc.connect(CONNECTION_STRING)
