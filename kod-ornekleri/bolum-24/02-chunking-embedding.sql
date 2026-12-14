-- ============================================================================
-- 02-chunking-embedding.sql
-- ----------------------------------------------------------------------------
-- Doküman içeriğini chunk'lara ayır + her chunk için embedding üret.
-- AI_GENERATE_CHUNKS + AI_GENERATE_EMBEDDINGS T-SQL'in içinde.
-- ============================================================================

USE demo;
GO

-- AI_GENERATE_CHUNKS: T-SQL içinde text chunking
-- Microsoft Learn: text-chunking-transact-sql

DECLARE @doc_id BIGINT = (SELECT TOP(1) doc_id FROM ai.documents);
DECLARE @content NVARCHAR(MAX) = (SELECT content FROM ai.documents WHERE doc_id = @doc_id);

-- CHUNK_SIZE karakter sayısıdır, OVERLAP yüzdedir (0-50).
-- 2000 karakter yaklaşık 500 token eder.
INSERT INTO ai.chunks (doc_id, chunk_index, content, token_count)
SELECT @doc_id,
       chunk_order,
       chunk,
       LEN(chunk) / 4  -- yaklaşık token (1 token ~ 4 char İngilizce, ~3 char Türkçe)
FROM AI_GENERATE_CHUNKS(
    SOURCE = @content,
    CHUNK_TYPE = FIXED,
    CHUNK_SIZE = 2000,
    OVERLAP = 10
);
GO

-- Embedding üret (toplu — her chunk için)
-- Önkoşul: CREATE EXTERNAL MODEL aoai_embed_small (Bölüm 22)
-- Model tanımlı değilse embedding NULL kalır. Dinamik SQL, model yokken
-- betiğin derleme hatası vermemesi içindir.
IF EXISTS (SELECT 1 FROM sys.external_models WHERE name = N'aoai_embed_small')
    EXEC sys.sp_executesql N'
        UPDATE ai.chunks
        SET embedding = AI_GENERATE_EMBEDDINGS(content USE MODEL aoai_embed_small)
        WHERE embedding IS NULL
          AND doc_id IN (SELECT doc_id FROM ai.documents);';
ELSE
    PRINT N'aoai_embed_small tanımlı değil, embedding üretilmedi.';
GO

-- Doğrulama
SELECT
    c.doc_id,
    c.chunk_index,
    LEFT(c.content, 60) AS preview,
    c.token_count,
    CASE WHEN c.embedding IS NULL THEN 'PENDING' ELSE 'EMBEDDED' END AS status
FROM ai.chunks c
ORDER BY c.doc_id, c.chunk_index;
GO
