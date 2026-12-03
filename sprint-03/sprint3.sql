/*
Nivel 1 - Ejercicio 1
Crear un proyecto nuevo en Google Cloud llamado sprint3-analytics-[tu-nombre] e implementar
físicamente la arquitectura Medallion con tres datasets, cada uno creado con un método diferente:
- sprint3_bronze (capa Bronze, datos crudos): interfaz gráfica (UI) de BigQuery.
- sprint3_silver (capa Silver, datos limpios): código SQL (CREATE SCHEMA).
- sprint3_gold (capa Gold, datos de negocio): Cloud Shell (línea de comandos bq).
Los tres datasets deben estar en la misma región que los datos originales.
*/

-- gcloud projects create sprint3-analytics-pedrotubin

-- sprint3_bronze se crea desde la interfaz de BigQuery, en la región EU.

CREATE SCHEMA sprint3_silver
OPTIONS (location = 'EU');

-- bq --location=EU mk --dataset sprint3-analytics-pedrotubin:sprint3_gold


/*
Nivel 1 - Ejercicio 2
Escribir y ejecutar las sentencias CREATE EXTERNAL TABLE para los 5 archivos del Data Lake,
conectándolos al dataset sprint3_bronze:
- transactions_raw (ERP/transactions.csv): delimitador ; (punto y coma).
- companies_raw (ERP/companies.csv): ignorar la primera fila y definir el esquema a mano (todo es texto).
- american_users_raw (CRM/american_users.csv): estándar.
- european_users_raw (CRM/european_users.csv): estándar.
- credit_cards_raw (CRM/credit_cards.csv): estándar.
*/

CREATE OR REPLACE EXTERNAL TABLE sprint3_bronze.transactions_raw OPTIONS (
  format = 'CSV',
  uris = ['gs://bootcamp-data-analytics-public/ERP/transactions.csv'],
  field_delimiter = ';'
);

CREATE OR REPLACE EXTERNAL TABLE sprint3_bronze.companies_raw (
  company_id STRING,
  company_name STRING,
  phone STRING,
  email STRING,
  country STRING,
  website STRING
) OPTIONS (
  format = 'CSV',
  uris = ['gs://bootcamp-data-analytics-public/ERP/companies.csv'],
  skip_leading_rows = 1
);

CREATE OR REPLACE EXTERNAL TABLE sprint3_bronze.american_users_raw OPTIONS (
  format = 'CSV',
  uris = ['gs://bootcamp-data-analytics-public/CRM/american_users.csv']
);

CREATE OR REPLACE EXTERNAL TABLE sprint3_bronze.european_users_raw OPTIONS (
  format = 'CSV',
  uris = ['gs://bootcamp-data-analytics-public/CRM/european_users.csv']
);

CREATE OR REPLACE EXTERNAL TABLE sprint3_bronze.credit_cards_raw OPTIONS (
  format = 'CSV',
  uris = ['gs://bootcamp-data-analytics-public/CRM/credit_cards.csv']
);


/*
Nivel 1 - Ejercicio 3
Cargar manualmente (Upload) el archivo products.csv del sprint 2 en el dataset sprint3_bronze
y crear la tabla products_raw, que será la única tabla nativa por ahora.
*/

-- products_raw se carga desde la interfaz (Upload de products.csv en sprint3_bronze).


/*
Nivel 1 - Ejercicio 4
a) Crear la tabla sprint3_bronze.transactions_raw_native, copia exacta de la tabla externa
transactions_raw, con código generado por el asistente de IA (Gemini) de BigQuery.
b) Comparar el coste de leer una sola columna (id) en la tabla externa y en la nativa,
con los bytes procesados y los bytes facturados.
c) Sin ejecutar, anotar los bytes que indica el validador para SELECT *, SELECT * LIMIT 10
y SELECT id sobre transactions_raw_native, y para SELECT * LIMIT 10 sobre transactions_raw.
*/

/* Write a SQL query to create a new table called transactions_raw_native in the sprint3_bronze dataset.
It should contain all data from the transactions_raw table.
Please use CREATE OR REPLACE TABLE so I don't get errors if I run it more than once. */
CREATE OR REPLACE TABLE sprint3_bronze.transactions_raw_native AS

SELECT *
FROM sprint3_bronze.transactions_raw;

SELECT id FROM sprint3_bronze.transactions_raw;

SELECT id FROM sprint3_bronze.transactions_raw_native;

SELECT * FROM sprint3_bronze.transactions_raw_native;
SELECT * FROM sprint3_bronze.transactions_raw_native LIMIT 10;
SELECT id FROM sprint3_bronze.transactions_raw_native;

SELECT * FROM sprint3_bronze.transactions_raw LIMIT 10;


/*
Nivel 1 - Ejercicio 5
Mostrar los 5 días con más ingresos del año 2021.
*/

SELECT DATE(tr.timestamp) AS t_date, ROUND(SUM(tr.amount), 2) AS tr_amount
FROM sprint3_bronze.transactions_raw_native AS tr
WHERE EXTRACT(YEAR FROM tr.timestamp) = 2021
  AND tr.declined = 0
GROUP BY t_date
ORDER BY tr_amount DESC
LIMIT 5;


/*
Nivel 1 - Ejercicio 6
Listar el nombre, el país y la fecha de las transacciones realizadas por empresas que hicieron
operaciones de entre 100 y 200 euros en alguna de estas fechas: 29-04-2015, 20-07-2018 o 13-03-2024.
*/

SELECT c.company_name, c.country, DATE(t.timestamp) AS t_date
FROM sprint3_bronze.transactions_raw_native AS t
JOIN sprint3_bronze.companies_raw AS c
  ON t.business_id = c.company_id
WHERE t.amount BETWEEN 100 AND 200
  AND DATE(t.timestamp) IN ('2015-04-29', '2018-07-20', '2024-03-13');


/*
Nivel 2 - Ejercicio 1
Crear la tabla sprint3_silver.products_clean a partir de sprint3_bronze.products_raw:
- Renombrar id a product_id y product_name a name.
- Quitar el prefijo "WH-" de warehouse_id y convertirlo a entero (INT64).
- Asegurar que price es un número (FLOAT64), sin símbolos de moneda.
- Conservar el campo weight tal cual.
*/

CREATE OR REPLACE TABLE sprint3_silver.products_clean AS
SELECT
  id AS product_id,
  product_name AS name,
  CAST(REPLACE(warehouse_id, 'WH-', '') AS INT64) AS warehouse_id,
  colour, price, weight, category, brand, cost, launch_date
FROM sprint3_bronze.products_raw;


/*
Nivel 2 - Ejercicio 2
Crear la tabla sprint3_silver.transactions_clean a partir de transactions_raw:
- Renombrar id a transaction_id.
- Usar SAFE_CAST en amount y sustituirlo por 0 si falla (IFNULL).
- Convertir timestamp (STRING) a TIMESTAMP.
- Asegurar que lat y longitude sean FLOAT64 (con SAFE_CAST).
- Transformar el texto product_ids en un ARRAY de enteros ("1, 2, 3" -> [1, 2, 3]).
- Mantener el resto de campos igual.
*/

CREATE OR REPLACE TABLE sprint3_silver.transactions_clean AS
SELECT
  id AS transaction_id,
  IFNULL(SAFE_CAST(amount AS FLOAT64), 0) AS amount,
  CAST(timestamp AS TIMESTAMP) AS timestamp,
  SAFE_CAST(lat AS FLOAT64) AS lat,
  SAFE_CAST(longitude AS FLOAT64) AS longitude,
  ARRAY(SELECT CAST(REPLACE(x, ' ', '') AS INT64) FROM UNNEST(SPLIT(product_ids, ',')) AS x) AS product_ids,
  card_id, business_id, user_id, declined
FROM sprint3_bronze.transactions_raw;


/*
Nivel 2 - Ejercicio 3
Crear la tabla sprint3_silver.users_combined con UNION ALL de los usuarios de EE. UU. y de Europa,
con una columna calculada origin que indique su procedencia. Renombrar id a user_id.
*/

CREATE OR REPLACE TABLE sprint3_silver.users_combined AS
SELECT id AS user_id, name, surname, email, phone, address,
  city, country, birth_date, postal_code, 'USA' AS origin
FROM sprint3_bronze.american_users_raw
UNION ALL
SELECT id AS user_id, name, surname, email, phone, address,
  city, country, birth_date, postal_code, 'Europe' AS origin
FROM sprint3_bronze.european_users_raw;


/*
Nivel 2 - Ejercicio 4
Crear las tablas nativas sprint3_silver.companies_clean y sprint3_silver.credit_cards_clean
a partir de la capa Bronze, copiando los datos tal cual. Si hace falta, renombrar el id.
*/

CREATE OR REPLACE TABLE sprint3_silver.companies_clean AS
SELECT *
FROM sprint3_bronze.companies_raw;

CREATE OR REPLACE TABLE sprint3_silver.credit_cards_clean AS
SELECT id AS card_id, * EXCEPT (id)
FROM sprint3_bronze.credit_cards_raw;


/*
Nivel 3 - Ejercicio 1
Crear la vista sprint3_gold.v_marketing_kpis con, para cada compañía, el nombre, el teléfono y el país,
la media de compra (AVG(amount)) y una columna client_tier: "Premium" si la media es superior a 260 €
y "Standard" si es igual o inferior. Consultar la vista con SELECT *, primero los clientes "Premium"
y, dentro de cada grupo, los de mayor media de compra.
*/

CREATE OR REPLACE VIEW sprint3_gold.v_marketing_kpis AS
  SELECT
    c.company_id,
    c.company_name,
    c.phone,
    c.country,
    ROUND(AVG(t.amount), 2) AS amount_mean,
    CASE
      WHEN AVG(t.amount) > 260 THEN 'Premium'
      ELSE 'Standard'
    END AS client_tier
  FROM sprint3_silver.companies_clean AS c
  JOIN sprint3_silver.transactions_clean AS t
    ON c.company_id = t.business_id
  WHERE t.declined = 0
  GROUP BY c.company_id, c.company_name, c.phone, c.country;

SELECT *
FROM sprint3_gold.v_marketing_kpis
ORDER BY client_tier, amount_mean DESC;


/*
Nivel 3 - Ejercicio 2
Crear la tabla sprint3_gold.product_sales_ranking con todos los productos (product_id, name, price
y color de products_clean) y una columna total_sold con el número de veces que se ha vendido cada uno,
incluidos los productos sin ventas.
*/

CREATE OR REPLACE TABLE sprint3_gold.product_sales_ranking AS
  SELECT
    p.product_id,
    p.name,
    p.price,
    p.colour,
    COUNT(t.product_id) AS total_sold
  FROM sprint3_silver.products_clean AS p
  LEFT JOIN (
    SELECT t.transaction_id, product_id
    FROM sprint3_silver.transactions_clean AS t, UNNEST(t.product_ids) AS product_id
    WHERE t.declined = 0
  ) AS t
    ON p.product_id = t.product_id
  GROUP BY p.product_id, p.name, p.price, p.colour;

SELECT *
FROM sprint3_gold.product_sales_ranking;


/*
Nivel 3 - Ejercicio 3
Exportar los datos de la tabla product_sales_ranking a Google Sheets o descargar el archivo CSV.
*/

