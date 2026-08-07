"""Genera la documentación del modelo de datos leyendo la base en vivo.

Extrae tablas, columnas y llaves foráneas del catálogo de SQL Server y produce:

    docs/esquema.json  — la estructura en crudo, reutilizable
    docs/esquema.html  — explorador interactivo (usa tools/esquema_template.html)

Uso:
    uv run python tools/dump_esquema.py

Requiere el .env de la raíz, igual que la app (ver app/db.py).
"""

import json
import sys
from collections import Counter
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RAIZ / "app"))

from db import get_connection  # noqa: E402  (necesita el sys.path de arriba)

SALIDA = RAIZ / "docs"
PLANTILLA = RAIZ / "tools" / "esquema_template.html"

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


def extraer():
    conn = get_connection()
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

    conn.close()
    return tablas, fks


def main():
    tablas, fks = extraer()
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
    print(f"\nEscrito en {SALIDA.relative_to(RAIZ)}/: esquema.json, esquema.html")


if __name__ == "__main__":
    main()
