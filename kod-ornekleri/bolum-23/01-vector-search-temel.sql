-- ============================================================================
-- 01-vector-search-temel.sql
-- ----------------------------------------------------------------------------
-- VECTOR_SEARCH — DiskANN graph üzerinden approximate kNN.
-- ============================================================================

USE demo;
GO

-- Önkoşul: ai.document_chunks'ta embedding dolu + vector index var
--   CREATE VECTOR INDEX vi_document_chunks_embedding ON ai.document_chunks(embedding)
--       WITH (METRIC = 'cosine', TYPE = 'DiskANN');
--   SQL Server 2025'te vektör dizini olan tablo yazmaya kapanır (Msg 42231).

-- 1) Basit kNN: en yakın 10 chunk
DECLARE @query_emb VECTOR(1536) = AI_GENERATE_EMBEDDINGS(
    N'SQL Server vector arama nasıl çalışır?'
    USE MODEL aoai_embed_small
);

-- SQL Server 2025 (CU11'de denendi): komşu sayısı TOP_N parametresiyle verilir.
-- Azure SQL'deki yeni dizin sürümünde TOP_N kalkar, yerine
-- SELECT TOP (N) WITH APPROXIMATE yazılır. Orada TOP_N, Msg 42274 verir.
SELECT
    c.chunk_id,
    c.content,
    s.distance
FROM VECTOR_SEARCH(
    TABLE = ai.document_chunks AS c,
    COLUMN = embedding,
    SIMILAR_TO = @query_emb,
    METRIC = 'cosine',
    TOP_N = 10
) AS s
ORDER BY distance ASC;
GO

-- 2) Tablonun diğer sütunları: TABLE içindeki takma adla okunur, JOIN gerekmez
DECLARE @q VECTOR(1536) = AI_GENERATE_EMBEDDINGS(
    N'optimized locking nedir?' USE MODEL aoai_embed_small
);

SELECT
    c.chunk_id,
    c.source_doc,
    LEFT(c.content, 150) AS preview,
    s.distance
FROM VECTOR_SEARCH(
    TABLE = ai.document_chunks AS c,
    COLUMN = embedding,
    SIMILAR_TO = @q,
    METRIC = 'cosine',
    TOP_N = 5
) AS s
ORDER BY s.distance ASC;
GO

-- 3) Filtre + vector search
DECLARE @q2 VECTOR(1536) = AI_GENERATE_EMBEDDINGS(
    N'klavye' USE MODEL aoai_embed_small
);

SELECT
    c.chunk_id,
    c.content,
    s.distance
FROM VECTOR_SEARCH(
    TABLE = ai.document_chunks AS c,
    COLUMN = embedding,
    SIMILAR_TO = @q2,
    METRIC = 'cosine',
    TOP_N = 5
) AS s
WHERE c.source_doc = N'product-catalog'   -- post-filter
ORDER BY s.distance;
GO
