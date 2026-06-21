-- ============================================================
--  Mesa · Creación de la base de datos
--  Ejecutar contra la base de datos [master]
--  Debe correr ANTES que cualquier script de schema (01-07)
--
--  Collation: Latin1_General_CI_AI
--    CI = Case Insensitive  -> Mesa y mesa son iguales
--    AI = Accent Insensitive -> José y Jose son iguales
--  Correcto para datos en español: evita duplicar comensales
--  por diferencias de acento o mayúsculas.
-- ============================================================

USE master;
GO

-- ============================================================
--  1. CREAR LA BASE [mesa]
--  Solo si no existe, para que re-correr el script no truene.
--  Nota: si la base YA existe con otra collation, este script
--  no la corrige (no la borra a propósito, por seguridad).
--  En ese caso, tírala manualmente y vuelve a correr esto.
-- ============================================================
IF DB_ID('mesa') IS NULL
BEGIN
    CREATE DATABASE mesa COLLATE Latin1_General_CI_AI;
    PRINT 'Base de datos [mesa] creada con collation Latin1_General_CI_AI.';
END
ELSE
    PRINT 'La base de datos [mesa] ya existe — no se realizó ningún cambio.';
GO

-- ============================================================
--  2. VERIFICAR
--  Debe mostrar una fila: mesa | Latin1_General_CI_AI
-- ============================================================
SELECT
    name            AS base_de_datos,
    collation_name  AS collation
FROM sys.databases
WHERE name = 'mesa';
GO
