-- ============================================================================
-- 03-iqp-hints.sql
-- ----------------------------------------------------------------------------
-- 2025'in yeni IQP davranışları + USE HINT seçenekleri.
-- ============================================================================

USE demo;
GO

-- 1) OPPO (Optional Parameter Plan Optimization): 2025'te varsayılan olarak açık.
-- Veritabanı düzeyinde yönetilir:
--   ALTER DATABASE SCOPED CONFIGURATION SET OPTIONAL_PARAMETER_OPTIMIZATION = OFF;
-- Aşağıdaki hint OPPO ile ilgili değildir, optimized plan forcing'i kapatır.
DECLARE @cust INT = 1;  -- gerçekte sproc parametresi olur
SELECT * FROM sales.orders
WHERE customer_id = @cust OR @cust IS NULL
OPTION (USE HINT('DISABLE_OPTIMIZED_PLAN_FORCING'));
GO

-- 2) ABORT_QUERY_EXECUTION hint (2025): sorguyu çalıştırmadan reddeder.
-- Msg 8778 beklenen sonuçtur, bu yüzden TRY/CATCH içinde gösteriliyor.
-- Gerçek kullanımda hint koda yazılmaz, sorunlu sorguya Query Store'dan verilir:
--   EXEC sys.sp_query_store_set_hints @query_id = <query_id>,
--        @query_hints = N'OPTION (USE HINT (''ABORT_QUERY_EXECUTION''))';
--   Geri almak için: EXEC sys.sp_query_store_clear_hints @query_id = <query_id>;
BEGIN TRY
    SELECT * FROM sales.orders
    WHERE customer_id IN (SELECT customer_id FROM sales.customers WHERE full_name LIKE N'A%')
    OPTION (USE HINT('ABORT_QUERY_EXECUTION'));
END TRY
BEGIN CATCH
    PRINT CONCAT(N'Sorgu engellendi: ', ERROR_NUMBER(), N' ', ERROR_MESSAGE());
END CATCH;
GO

-- 3) Diğer faydalı IQP hint'leri
SELECT * FROM sales.orders o
JOIN sales.customers c ON c.customer_id = o.customer_id
WHERE c.city = N'İstanbul'
OPTION (
    USE HINT('FORCE_DEFAULT_CARDINALITY_ESTIMATION'),
    USE HINT('DISABLE_BATCH_MODE_ADAPTIVE_JOINS')
);
GO

-- Tüm USE HINT seçenekleri
SELECT * FROM sys.dm_exec_valid_use_hints;
GO

-- 4) Compatibility-level-bazlı IQP feature kontrolü
SELECT
    name,
    compatibility_level,
    is_query_store_on
FROM sys.databases
WHERE database_id > 4;
GO
