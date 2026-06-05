# Mesa · Portafolio de Data Analyst

Proyecto de análisis de datos construido sobre el modelo de datos de **Mesa**, una plataforma SaaS para restaurantes que unifica operación y CRM. El modelo (37 tablas, arquitectura Snowflake) sirve como caso de estudio realista para demostrar habilidades en SQL, ETL con Python y visualización en Power BI.

> **Nota:** Este repositorio es un portafolio de análisis de datos. Mesa no opera en producción; su modelo se usa como base de datos sintética coherente.

---

## Stack tecnológico

| Capa | Herramienta |
|---|---|
| Motor de base de datos | SQL Server 2022 Developer (Docker, local) |
| Lenguaje de consulta | T-SQL |
| ETL y datos sintéticos | Python 3 · Pandas · Faker |
| Visualización | Power BI (alimentado desde exports CSV/Excel) |
| Entorno local | macOS · Apple Silicon M1 · Rosetta 2 |

---

## Estructura del proyecto

```
mesa-etl/
├── docker-compose.yml          # Configuración del contenedor SQL Server
├── .gitignore
├── sql/
│   ├── 01_schema/              # DDL: 37 tablas, FKs, índices
│   ├── 02_seed/                # Inserción de datos sintéticos
│   └── 03_analytics/           # Views analíticas para reportes
├── python/
│   ├── generate_data.py        # Generación de datos con Faker
│   ├── etl.py                  # Carga a SQL Server
│   └── requirements.txt
├── powerbi/
│   └── mesa_dashboard.pbix
└── README.md
```

---

## Entorno local

SQL Server corre en un contenedor Docker local en macOS con Apple Silicon (M1), usando emulación Rosetta 2 ya que la imagen oficial de SQL Server es x86_64.

Power BI Desktop no existe para Mac. El dashboard se construyó conectando Power BI a exports CSV/Excel generados desde las views analíticas en Azure Data Studio.

---

## Modelo de datos

El modelo sigue una **arquitectura Snowflake** con 37 tablas distribuidas en 5 módulos:

| Módulo | Tablas | Plan mínimo |
|---|---|---|
| Plataforma | 8 | Todos |
| Operación | 6 | Fuego |
| Menú e Inventario | 8 | Fuego / Brasa |
| CRM | 7 | Sazón |
| Lealtad | 3 | Sazón |
| Analítica | 5 | Brasa |

---

## Historias analíticas

Las 5 preguntas de negocio que este portafolio responde con datos:

1. **El platillo estrella que no es tan estrella** — Rentabilidad real por platillo (matriz Kasavana-Smith)
2. **El dinero que se evapora** — Merma vs fuga de inventario expresada en pesos
3. **El momento del día donde está el dinero** — Hora pico vs hora más rentable
4. **El comensal que vale más de lo que parece** — LTV segmentado por comportamiento real
5. **El mesero que más vende vs el que más gana para la casa** — Ticket promedio vs margen confirmado

---

## Roadmap del portafolio

- [x] Fase 1 · Infraestructura y base de datos
- [ ] Fase 2 · DDL: 37 tablas con constraints e índices
- [ ] Fase 3 · Datos sintéticos coherentes con Python
- [ ] Fase 4 · Views analíticas en SQL
- [ ] Fase 5 · Dashboard en Power BI
