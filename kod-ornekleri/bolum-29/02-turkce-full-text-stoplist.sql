-- ============================================================================
-- 02-turkce-full-text-stoplist.sql
-- ----------------------------------------------------------------------------
-- Türkçe Full-Text Search + custom stoplist (kurum jargonu için).
-- Hukuk / tıp / bankacılık domain-spesifik stop word'leri.
-- ============================================================================

USE demo;
GO

-- Full-text catalog
IF NOT EXISTS (SELECT 1 FROM sys.fulltext_catalogs WHERE name = N'TurkceFTCatalog')
    CREATE FULLTEXT CATALOG TurkceFTCatalog AS DEFAULT;
GO

-- Türkçe stoplist'i sistemden kopyala + genişlet
IF NOT EXISTS (SELECT 1 FROM sys.fulltext_stoplists WHERE name = N'TurkceHukukStoplist')
    CREATE FULLTEXT STOPLIST TurkceHukukStoplist FROM SYSTEM STOPLIST;
GO

-- Hukuk jargonu eklemeleri (Türkçe LCID = 1055)
-- Betik tekrar koşulursa aynı kelime ikinci kez eklenmez (Msg 30033)
IF NOT EXISTS (SELECT 1 FROM sys.fulltext_stopwords sw
               JOIN sys.fulltext_stoplists sl ON sl.stoplist_id = sw.stoplist_id
               WHERE sl.name = N'TurkceHukukStoplist' AND sw.stopword = N'mezkûr')
BEGIN
    ALTER FULLTEXT STOPLIST TurkceHukukStoplist ADD N'sayın'    LANGUAGE 1055;
    ALTER FULLTEXT STOPLIST TurkceHukukStoplist ADD N'mer''i'   LANGUAGE 1055;
    ALTER FULLTEXT STOPLIST TurkceHukukStoplist ADD N'mezkûr'   LANGUAGE 1055;
    ALTER FULLTEXT STOPLIST TurkceHukukStoplist ADD N'işbu'     LANGUAGE 1055;
    ALTER FULLTEXT STOPLIST TurkceHukukStoplist ADD N'müteakip' LANGUAGE 1055;
    ALTER FULLTEXT STOPLIST TurkceHukukStoplist ADD N'mahalli'  LANGUAGE 1055;
END
GO

-- Demo: belgeler tablosu üzerinde full-text index
IF OBJECT_ID('ai.belgeler','U') IS NULL
BEGIN
    CREATE TABLE ai.belgeler (
        -- Full-text index anahtar indeksin adını ister, bu yüzden PK'ye ad verilir
        belge_id  INT IDENTITY CONSTRAINT PK_ai_belgeler PRIMARY KEY,
        baslik    NVARCHAR(400) NOT NULL,
        icerik    NVARCHAR(MAX) NOT NULL,
        dil       CHAR(2) NOT NULL DEFAULT 'tr',
        embedding VECTOR(1024) NULL      -- BGE-M3 boyutu (03 numaralı örnek doldurur)
    );
END
GO

-- Full-text index (Türkçe LCID + custom stoplist)
IF NOT EXISTS (SELECT 1 FROM sys.fulltext_indexes WHERE object_id = OBJECT_ID('ai.belgeler'))
    CREATE FULLTEXT INDEX ON ai.belgeler (icerik LANGUAGE 1055)
    KEY INDEX PK_ai_belgeler
    ON TurkceFTCatalog
    WITH STOPLIST = TurkceHukukStoplist;
GO

-- Örnek arama
IF NOT EXISTS (SELECT 1 FROM ai.belgeler)
    INSERT INTO ai.belgeler (baslik, icerik) VALUES
    (N'Sözleşme Madde 1', N'İşbu sözleşme tarafların mutabakatıyla imzalanmıştır.'),
    (N'Karar 2026/45', N'Sayın mahkeme mer''i mevzuat çerçevesinde değerlendirme yapmıştır.');
GO

-- Full-text index arka planda dolar, aramadan önce bitmesini bekle
WAITFOR DELAY '00:00:02';
WHILE OBJECTPROPERTYEX(OBJECT_ID('ai.belgeler'), 'TableFulltextPopulateStatus') <> 0
   OR OBJECTPROPERTYEX(OBJECT_ID('ai.belgeler'), 'TableFulltextPendingChanges') > 0
    WAITFOR DELAY '00:00:01';
GO

-- CONTAINS + Türkçe sözcükler
SELECT belge_id, baslik
FROM ai.belgeler
WHERE CONTAINS(icerik, N'"sözleşme" OR "mahkeme"');
GO
