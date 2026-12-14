-- ============================================================================
-- 01-turkce-external-model.sql
-- ----------------------------------------------------------------------------
-- Türkçe embedding modellerinin SQL Server'a CREATE EXTERNAL MODEL ile
-- tanıtılması. Üç senaryo: Azure ML hosted BGE-M3, self-hosted Ollama,
-- Azure OpenAI (Türkiye/AB bölgesi).
-- ============================================================================

USE demo;
GO

-- Database scoped credential için veritabanında master key gerekir (Msg 15581)
IF NOT EXISTS (SELECT 1 FROM sys.symmetric_keys WHERE name = N'##MS_DatabaseMasterKey##')
    CREATE MASTER KEY ENCRYPTION BY PASSWORD = N'<karmasik-master-parola>';
GO

-- Senaryo 1: Azure ML üzerinde host edilmiş BGE-M3 (BAAI multilingual, 1024 boyut)
-- Önkoşul: BAAI/bge-m3 modeli, OpenAI uyumlu embeddings ucu sunan bir sunucuyla
-- (ör. vLLM ya da Text Embeddings Inference) deploy edilmiş.
-- Not: API_FORMAT için 'Azure ML' diye bir değer yoktur (Msg 46508).

-- Credential
CREATE DATABASE SCOPED CREDENTIAL [https://bge-m3-tr.eastus.inference.ml.azure.com/]
WITH IDENTITY = 'HTTPEndpointHeaders',
     SECRET = '{"Authorization":"Bearer <endpoint-key>"}';
GO

CREATE EXTERNAL MODEL TurkceEmbeddingsAzureML
WITH (
    LOCATION = 'https://bge-m3-tr.eastus.inference.ml.azure.com/v1/embeddings',
    API_FORMAT = 'OpenAI',
    MODEL_TYPE = EMBEDDINGS,
    MODEL = 'bge-m3',
    CREDENTIAL = [https://bge-m3-tr.eastus.inference.ml.azure.com/]
);
GO

-- Senaryo 2: Self-hosted Ollama (KVKK için — veri yurt içinde kalır)
-- Not: SQL Server dış uca yalnız HTTPS ile gider (Msg 31610). Ollama'nın önüne
-- TLS sonlandıran bir ters vekil (nginx, Caddy) koyun.
CREATE EXTERNAL MODEL LocalOllamaBge
WITH (
    LOCATION = 'https://ollama-server.local/api/embed',
    API_FORMAT = 'Ollama',
    MODEL_TYPE = EMBEDDINGS,
    MODEL = 'bge-m3'
);
GO

-- Senaryo 3: Azure OpenAI Avrupa (text-embedding-3-small — Türkçe destekler)
CREATE DATABASE SCOPED CREDENTIAL
  [https://azopenai-westeurope.cognitiveservices.azure.com/]
WITH IDENTITY = 'Managed Identity',
     SECRET = '{"resourceid":"https://cognitiveservices.azure.com"}';
GO

CREATE EXTERNAL MODEL AzOpenAITurkce
WITH (
    LOCATION = 'https://azopenai-westeurope.cognitiveservices.azure.com/openai/deployments/text-embedding-3-small/embeddings?api-version=2024-02-01',
    API_FORMAT = 'Azure OpenAI',
    MODEL_TYPE = EMBEDDINGS,
    MODEL = 'text-embedding-3-small',
    CREDENTIAL = [https://azopenai-westeurope.cognitiveservices.azure.com/]
);
GO

-- Doğrulama: tanımlı modeller
SELECT name, model_type_desc, location, api_format FROM sys.external_models;
GO
