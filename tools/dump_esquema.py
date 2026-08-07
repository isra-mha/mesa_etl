"""Genera la documentación del modelo de datos leyendo la base en vivo.

Extrae tablas, columnas y llaves foráneas del catálogo de SQL Server y produce:

    docs/esquema.json  — la estructura en crudo, reutilizable
    docs/esquema.html  — explorador interactivo (usa tools/esquema_template.html)

Uso:
    uv run python tools/dump_esquema.py

Requiere el .env de la raíz, igual que la app (ver app/db.py).
"""

import json
import re
import struct
import sys
from collections import Counter
from datetime import date, datetime, timedelta, timezone
from decimal import Decimal
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RAIZ / "app"))

from db import get_connection  # noqa: E402  (necesita el sys.path de arriba)

SALIDA = RAIZ / "docs"
PLANTILLA = RAIZ / "tools" / "esquema_template.html"
DDL = RAIZ / "sql" / "01_schema"

# Cada CREATE TABLE del DDL viene precedido de un bloque de comentario:
#
#     -- ============================================================
#     --  4. PEDIDO_ITEM
#     --  Cada línea de un pedido.
#     --  Precio copiado al momento del pedido — integridad histórica.
#     -- ============================================================
#     CREATE TABLE pedido_item (
#
# De ahí sale la descripción de la tabla: la fuente es el DDL versionado,
# así que editar el comentario actualiza la documentación.
BLOQUE_DDL = re.compile(
    r"--\s*={10,}\s*\n((?:\s*--.*\n)+?)\s*--\s*={10,}\s*\nCREATE TABLE (\w+)", re.M
)

# Orden y descripción de los módulos. El orden sigue al de sql/01_schema/.
MODULOS = [
    ("plataforma", "Plataforma", "Owners, sucursales, usuarios, turnos y planes. La capa SaaS sobre la que se apoya todo lo demás."),
    ("operacion", "Operación", "El flujo del servicio: mesa, comanda, pedido, items, cuenta y cierre de caja."),
    ("menu", "Menú e inventario", "Catálogo de platillos, precios por sucursal, ingredientes, recetas y movimientos de inventario."),
    ("crm", "CRM", "Comensales, visitas, campañas de WhatsApp, recordatorios y encuestas."),
    ("lealtad", "Lealtad", "Configuración del programa de puntos, saldo por comensal y transacciones."),
    ("analitica", "Analítica", "Tablas precalculadas: reporte diario, rentabilidad, merma, LTV y desempeño."),
]

SQL_TABLAS = """
SELECT s.name, t.name, ISNULL(p.rows, 0)
FROM sys.tables t
JOIN sys.schemas s ON t.schema_id = s.schema_id
LEFT JOIN sys.partitions p ON t.object_id = p.object_id AND p.index_id IN (0, 1)
ORDER BY s.name, t.name
"""

SQL_COLUMNAS = """
SELECT s.name, t.name, c.name, ty.name, c.max_length, c.precision, c.scale,
       c.is_nullable, c.is_identity,
       CASE WHEN EXISTS (
           SELECT 1 FROM sys.index_columns ic
           JOIN sys.indexes i ON ic.object_id = i.object_id AND ic.index_id = i.index_id
           WHERE i.is_primary_key = 1
             AND ic.object_id = c.object_id AND ic.column_id = c.column_id
       ) THEN 1 ELSE 0 END
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
JOIN sys.schemas s ON t.schema_id = s.schema_id
JOIN sys.types ty ON c.user_type_id = ty.user_type_id
ORDER BY s.name, t.name, c.column_id
"""

SQL_FKS = """
SELECT ps.name, pt.name, pc.name, rs.name, rt.name, rc.name, fk.name
FROM sys.foreign_keys fk
JOIN sys.foreign_key_columns fkc ON fk.object_id = fkc.constraint_object_id
JOIN sys.tables pt ON fkc.parent_object_id = pt.object_id
JOIN sys.schemas ps ON pt.schema_id = ps.schema_id
JOIN sys.columns pc ON fkc.parent_object_id = pc.object_id AND fkc.parent_column_id = pc.column_id
JOIN sys.tables rt ON fkc.referenced_object_id = rt.object_id
JOIN sys.schemas rs ON rt.schema_id = rs.schema_id
JOIN sys.columns rc ON fkc.referenced_object_id = rc.object_id AND fkc.referenced_column_id = rc.column_id
"""


def formato_tipo(tipo, max_length, precision, escala):
    """Reconstruye el tipo como se escribiría en el DDL: decimal(10,2), varchar(100)…"""
    if tipo in ("decimal", "numeric"):
        return f"{tipo}({precision},{escala})"
    if tipo in ("varchar", "nvarchar", "char", "nchar"):
        if max_length == -1:
            largo = "max"
        else:
            # nvarchar/nchar guardan 2 bytes por carácter
            largo = max_length // 2 if tipo.startswith("n") else max_length
        return f"{tipo}({largo})"
    return tipo


def descripciones_del_ddl():
    """Devuelve {nombre_tabla: [líneas de descripción]} leídas de sql/01_schema/."""
    descripciones = {}
    for archivo in sorted(DDL.glob("0[1-6]_*.sql")):
        for cuerpo, tabla in BLOQUE_DDL.findall(archivo.read_text(encoding="utf-8")):
            lineas = [re.sub(r"^\s*--\s?", "", l).strip() for l in cuerpo.splitlines()]
            lineas = [l for l in lineas if l]
            # La primera línea es el título numerado ("4. PEDIDO_ITEM"), no descripción.
            if lineas and re.match(r"^\d+\.", lineas[0]):
                lineas = lineas[1:]
            if lineas:
                descripciones[tabla] = lineas
    return descripciones


# pyodbc no decodifica DATETIMEOFFSET (tipo ODBC -155) por su cuenta y varias
# columnas del modelo lo usan, así que se registra un conversor propio.
SQL_DATETIMEOFFSET = -155


def convertir_datetimeoffset(valor):
    anio, mes, dia, hora, minuto, seg, nanos, tz_h, tz_m = struct.unpack("<6hI2h", valor)
    return datetime(anio, mes, dia, hora, minuto, seg, nanos // 1000,
                    timezone(timedelta(hours=tz_h, minutes=tz_m)))


# Columnas cuyo contenido no se publica aunque venga del seed.
SENSIBLES = ("password", "hash", "token", "secret", "api_key")

# Un valor más largo que esto se corta en la muestra.
MAX_VALOR = 60


def formato_valor(v):
    """Convierte un valor de pyodbc a texto corto y legible."""
    if v is None:
        return None
    if isinstance(v, bool):
        return "1" if v else "0"
    if isinstance(v, Decimal):
        return f"{v:f}"
    if isinstance(v, (datetime, date)):
        return v.isoformat(sep=" ", timespec="seconds") if isinstance(v, datetime) else v.isoformat()
    s = str(v).replace("\n", " ").strip()
    return s[:MAX_VALOR] + "…" if len(s) > MAX_VALOR else s


# SQL Server reescribe CHECK (estado IN ('a','b')) como ([estado]='b' OR [estado]='a'),
# así que basta con recolectar los literales asociados a cada columna.
RE_CHECK_VALOR = re.compile(r"\[(\w+)\]=N?'([^']*)'")

# Valores de ejemplo por nombre de columna, de lo más específico a lo más genérico.
EJEMPLOS_POR_NOMBRE = [
    (r"email",                      "sofia@mesa.mx"),
    (r"whatsapp|telefono",          "2221234567"),
    (r"rfc",                        "RME240101ABC"),
    (r"url|foto",                   "https://cdn.mesa.mx/platillo.jpg"),
    (r"direccion",                  "Av. Juárez 123, Centro"),
    (r"ciudad",                     "Puebla"),
    (r"zona_horaria",               "America/Mexico_City"),
    (r"modificador|comentario",     "sin cebolla, salsa aparte"),
    (r"descripcion",                "Descripción breve del registro"),
    (r"motivo|nota",                "Ajuste por merma de cocina"),
    (r"nombre_empresa",             "Restaurante Mesa S.A. de C.V."),
    (r"nombre|titulo",              "Ejemplo"),
    (r"hora",                       "14"),
    (r"capacidad|numero",           "4"),
    (r"cantidad|unidades",          "2"),
    (r"puntos",                     "120"),
    (r"porcentaje",                 "12.50"),
    (r"precio|costo|total|monto|subtotal|iva|propina|margen|ingreso", "185.00"),
]

EJEMPLOS_POR_TIPO = [
    (r"^uniqueidentifier",  "00000000-0000-0000-0000-0000000000aa"),
    (r"^bit",               "1"),
    (r"^(tiny|small|big)?int", "1"),
    (r"^datetimeoffset",    "2026-08-07 14:30:00-06:00"),
    (r"^datetime",          "2026-08-07 14:30:00"),
    (r"^date",              "2026-08-07"),
    (r"^time",              "14:30:00"),
    (r"^(var)?char|^n(var)?char|^text", "texto de ejemplo"),
]


def valores_permitidos(cur):
    """{(schema, tabla, columna): [valores que acepta el CHECK]}"""
    cur.execute("""
        SELECT s.name, t.name, cc.definition
        FROM sys.check_constraints cc
        JOIN sys.tables t ON cc.parent_object_id = t.object_id
        JOIN sys.schemas s ON t.schema_id = s.schema_id
    """)
    permitidos = {}
    for schema, tabla, definicion in cur.fetchall():
        for col, val in RE_CHECK_VALOR.findall(definicion):
            permitidos.setdefault((schema, tabla, col), []).append(val)
    return permitidos


def valor_ejemplo(col, clave_tabla, permitidos, pk_reales, fks):
    """Inventa un valor que ilustre el tipo y el dominio de la columna."""
    nombre, tipo = col["n"], col["t"]
    bajo = nombre.lower()

    if any(p in bajo for p in ("password", "hash")):
        return "$2b$12$…"
    if any(p in bajo for p in SENSIBLES):
        return "‹oculto›"

    # 1. Si un CHECK restringe la columna, usar un valor que la base acepta.
    opciones = permitidos.get((clave_tabla[0], clave_tabla[1], nombre))
    if opciones:
        return sorted(opciones)[0]

    # 2. Si es FK y la tabla destino tiene una fila real, reusar ese id:
    #    así los ejemplos quedan coherentes con el seed.
    for fk in fks:
        if fk["col"] == nombre:
            real = pk_reales.get(fk["a"], {}).get(fk["acol"])
            if real:
                return real

    # 3. Heurística por nombre y, si no, por tipo.
    for patron, valor in EJEMPLOS_POR_NOMBRE:
        if re.search(patron, bajo):
            return valor
    if tipo.startswith(("decimal", "numeric")):
        escala = int(tipo.split(",")[1].rstrip(")"))
        return f"185.{'0' * escala}" if escala else "185"
    for patron, valor in EJEMPLOS_POR_TIPO:
        if re.match(patron, tipo):
            return valor
    return "—"


def fila_muestra(cur, schema, tabla, columnas):
    """Devuelve la primera fila de la tabla como lista de strings, o None si está vacía."""
    cur.execute(f"SELECT TOP 1 * FROM [{schema}].[{tabla}]")
    fila = cur.fetchone()
    if fila is None:
        return None
    nombres = [d[0] for d in cur.description]
    valores = dict(zip(nombres, fila))
    salida = []
    for c in columnas:
        if any(p in c["n"].lower() for p in SENSIBLES):
            salida.append("‹oculto›")
        else:
            salida.append(formato_valor(valores.get(c["n"])))
    return salida


def extraer():
    conn = get_connection()
    conn.add_output_converter(SQL_DATETIMEOFFSET, convertir_datetimeoffset)
    cur = conn.cursor()

    cur.execute(SQL_TABLAS)
    tablas = [
        {"schema": s, "nombre": t, "filas": filas, "cols": [], "fks": [], "refs": []}
        for s, t, filas in cur.fetchall()
    ]
    idx = {(t["schema"], t["nombre"]): t for t in tablas}

    cur.execute(SQL_COLUMNAS)
    for s, t, col, tipo, ml, pr, esc, nulo, ident, pk in cur.fetchall():
        idx[(s, t)]["cols"].append({
            "n": col,
            "t": formato_tipo(tipo, ml, pr, esc),
            "nul": bool(nulo),
            "pk": bool(pk),
            "id": bool(ident),
        })

    cur.execute(SQL_FKS)
    fks = []
    for ps, pt, pc, rs, rt, rc, nombre in cur.fetchall():
        origen, destino = f"{ps}.{pt}", f"{rs}.{rt}"
        fks.append({"de": origen, "col": pc, "a": destino, "acol": rc, "nombre": nombre})
        idx[(ps, pt)]["fks"].append({"col": pc, "a": destino, "acol": rc})
        idx[(rs, rt)]["refs"].append({"de": origen, "col": pc})

    # Una fila real de cada tabla que tenga datos; donde no la hay, una inventada
    # que ilustre el tipo de valor de cada columna.
    permitidos = valores_permitidos(cur)
    pk_reales = {}

    for t in tablas:
        t["muestra"] = fila_muestra(cur, t["schema"], t["nombre"], t["cols"]) if t["filas"] else None
        t["muestra_tipo"] = "real" if t["muestra"] else None
        if t["muestra"]:
            clave = f"{t['schema']}.{t['nombre']}"
            pk_reales[clave] = {c["n"]: v for c, v in zip(t["cols"], t["muestra"]) if v}

    for t in tablas:
        if t["muestra"]:
            continue
        t["muestra"] = [
            valor_ejemplo(c, (t["schema"], t["nombre"]), permitidos, pk_reales, t["fks"])
            for c in t["cols"]
        ]
        t["muestra_tipo"] = "ejemplo"

    conn.close()
    return tablas, fks


def main():
    tablas, fks = extraer()
    descripciones = descripciones_del_ddl()
    for t in tablas:
        t["desc"] = descripciones.get(t["nombre"], [])

    sin_desc = [t["nombre"] for t in tablas if not t["desc"]]
    SALIDA.mkdir(exist_ok=True)

    payload = {
        "tablas": tablas,
        "modulos": [{"id": i, "nombre": n, "desc": d} for i, n, d in MODULOS],
        "totales": {
            "tablas": len(tablas),
            "cols": sum(len(t["cols"]) for t in tablas),
            "fks": len(fks),
        },
    }

    (SALIDA / "esquema.json").write_text(
        json.dumps({"tablas": tablas, "fks": fks}, ensure_ascii=False, indent=1),
        encoding="utf-8",
    )

    html = PLANTILLA.read_text(encoding="utf-8")
    html = html.replace("__PAYLOAD__", json.dumps(payload, ensure_ascii=False))
    (SALIDA / "esquema.html").write_text(html, encoding="utf-8")

    por_schema = Counter(t["schema"] for t in tablas)
    cruzadas = sum(1 for f in fks if f["de"].split(".")[0] != f["a"].split(".")[0])

    print(f"{payload['totales']['tablas']} tablas · "
          f"{payload['totales']['cols']} columnas · "
          f"{payload['totales']['fks']} FKs ({cruzadas} entre módulos)")
    for schema, n in sorted(por_schema.items()):
        print(f"  {schema:<12} {n}")
    if sin_desc:
        print(f"\n⚠ Sin descripción en el DDL: {', '.join(sin_desc)}")
    print(f"\nEscrito en {SALIDA.relative_to(RAIZ)}/: esquema.json, esquema.html")


if __name__ == "__main__":
    main()
