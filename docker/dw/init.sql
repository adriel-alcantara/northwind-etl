-- Schemas das camadas do data warehouse
create schema if not exists bronze;
create schema if not exists silver;
create schema if not exists gold;

-- Extensão usada pela macro normalize_text para remover acentos
create extension if not exists unaccent;