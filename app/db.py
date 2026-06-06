import pyodbc

SERVER   = 'localhost,1433'
DATABASE = 'mesa'
USERNAME = 'SA'
PASSWORD = 'Isr4.SQL.P'  # <- tu password real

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