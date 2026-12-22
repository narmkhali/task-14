
DROP SCHEMA IF EXISTS olcme CASCADE;
CREATE SCHEMA olcme;
SET search_path TO olcme, public;
SET max_parallel_workers_per_gather = 0;

CREATE TABLE netice (sira INT GENERATED ALWAYS AS IDENTITY, ad TEXT, metn TEXT);

CREATE FUNCTION olc(p_ad TEXT, p_sorgu TEXT) RETURNS VOID LANGUAGE plpgsql AS $$
DECLARE r RECORD; m TEXT := '';
BEGIN
    FOR r IN EXECUTE 'EXPLAIN (ANALYZE, BUFFERS) ' || p_sorgu LOOP
        m := m || r."QUERY PLAN" || E'\n';
    END LOOP;
    INSERT INTO netice (ad, metn) VALUES (p_ad, m);
END $$;

CREATE FUNCTION olcu(p_ad TEXT, p_indeks TEXT) RETURNS VOID LANGUAGE sql AS $$
    INSERT INTO netice (ad, metn) VALUES (p_ad, pg_size_pretty(pg_relation_size(p_indeks::regclass)));
$$;

CREATE TABLE satis_log
(
    id            INT,
    musteri_kodu  INT,
    mehsul_adi    VARCHAR(80),
    kateqoriya    VARCHAR(30),
    seher         VARCHAR(30),
    status        VARCHAR(20),
    miqdar        INT,
    mebleg        NUMERIC(12, 2),
    tarix         DATE
);

INSERT INTO satis_log
SELECT i,
       (random() * 20000)::int + 1,
       'Mehsul ' || (i % 5000),
       (ARRAY['Texnika','Aksesuar','Ofis','Mebel','Kitab'])[(i % 5) + 1],
       (ARRAY['Bakı','Gəncə','Sumqayıt','Şəki','Lənkəran'])[(i % 5) + 1],
       CASE WHEN i % 97 = 0 THEN 'legv' ELSE 'tamam' END,
       (random() * 10)::int + 1,
       (random() * 5000 + 10)::numeric(12, 2),
       DATE '2022-01-01' + (i % 1000)
FROM generate_series(1, 300000) AS i;

ANALYZE satis_log;

SELECT olc('26 indekssiz', $$SELECT * FROM satis_log WHERE mehsul_adi = 'Mehsul 4321'$$);
CREATE INDEX idx_satis_mehsul_adi ON satis_log (mehsul_adi);
ANALYZE satis_log;
SELECT olc('26 indeksle', $$SELECT * FROM satis_log WHERE mehsul_adi = 'Mehsul 4321'$$);

CREATE INDEX idx_satis_kat_tarix ON satis_log (kateqoriya, tarix);
ANALYZE satis_log;
SELECT olc('27 a', $$SELECT * FROM satis_log WHERE kateqoriya = 'Ofis'$$);
SELECT olc('27 b', $$SELECT * FROM satis_log WHERE tarix = DATE '2022-06-02'$$);
SELECT olc('27 c', $$SELECT * FROM satis_log WHERE kateqoriya = 'Ofis' AND tarix = DATE '2022-06-02'$$);

CREATE INDEX idx_satis_status_tam ON satis_log (status);
ANALYZE satis_log;
SELECT olc('29 tam', $$SELECT * FROM satis_log WHERE status = 'legv'$$);
SELECT olcu('29 tam olcu', 'idx_satis_status_tam');
DROP INDEX idx_satis_status_tam;
CREATE INDEX idx_satis_status_legv ON satis_log (status) WHERE status = 'legv';
ANALYZE satis_log;
SELECT olc('29 partial', $$SELECT * FROM satis_log WHERE status = 'legv'$$);
SELECT olcu('29 partial olcu', 'idx_satis_status_legv');

SELECT olc('30 hellsiz', $$SELECT * FROM satis_log WHERE UPPER(mehsul_adi) = 'MEHSUL 100'$$);
CREATE INDEX idx_satis_mehsul_upper ON satis_log (UPPER(mehsul_adi));
ANALYZE satis_log;
SELECT olc('30 hell 1', $$SELECT * FROM satis_log WHERE UPPER(mehsul_adi) = 'MEHSUL 100'$$);
SELECT olc('30 hell 2', $$SELECT * FROM satis_log WHERE mehsul_adi = INITCAP('MEHSUL 100')$$);

CREATE INDEX idx_satis_seher_tarix ON satis_log (seher) INCLUDE (tarix);
VACUUM ANALYZE satis_log;
SELECT olc('31', $$SELECT seher, tarix FROM satis_log WHERE seher = 'Gəncə'$$);

CREATE INDEX idx_satis_mebleg_desc ON satis_log (mebleg DESC);
ANALYZE satis_log;
SELECT olc('32 desc', $$SELECT * FROM satis_log ORDER BY mebleg DESC LIMIT 20$$);
SELECT olc('32 nulls last indekssiz', $$SELECT * FROM satis_log ORDER BY mebleg DESC NULLS LAST LIMIT 20$$);
CREATE INDEX idx_satis_mebleg_nl ON satis_log (mebleg DESC NULLS LAST);
SELECT olc('32 nulls last indeksle', $$SELECT * FROM satis_log ORDER BY mebleg DESC NULLS LAST LIMIT 20$$);

INSERT INTO netice (ad, metn)
SELECT '33', string_agg(indexname || ' ' || pg_size_pretty(pg_relation_size(indexname::regclass)) || ' '
       || ROUND(100.0 * pg_relation_size(indexname::regclass) / pg_relation_size('satis_log'), 1) || '%',
       E'\n' ORDER BY pg_relation_size(indexname::regclass) DESC)
FROM pg_indexes WHERE schemaname = 'olcme' AND tablename = 'satis_log';

SELECT olc('35 GIN olmadan', $$SELECT * FROM satis_log WHERE mehsul_adi LIKE '%hsul 4321%'$$);
CREATE EXTENSION IF NOT EXISTS pg_trgm SCHEMA public;
SELECT set_config('search_path', 'olcme, public, magaza', false);
CREATE INDEX idx_satis_mehsul_trgm ON satis_log USING GIN (mehsul_adi gin_trgm_ops);
ANALYZE satis_log;
SELECT olc('35 GIN ile', $$SELECT * FROM satis_log WHERE mehsul_adi LIKE '%hsul 4321%'$$);

DROP INDEX idx_satis_mehsul_adi, idx_satis_kat_tarix, idx_satis_status_legv, idx_satis_mehsul_upper,
           idx_satis_seher_tarix, idx_satis_mebleg_desc, idx_satis_mebleg_nl, idx_satis_mehsul_trgm;
SELECT olc('36 T1', $$INSERT INTO satis_log
SELECT 300000 + i, i % 20000 + 1, 'Mehsul ' || (i % 5000), 'Ofis', 'Bakı', 'tamam', 1, i % 5000 + 10,
       DATE '2022-01-01' + (i % 1000) FROM generate_series(1, 100000) AS i$$);
DELETE FROM satis_log WHERE id > 300000;
VACUUM satis_log;
CREATE INDEX idx_satis_id         ON satis_log (id);
CREATE INDEX idx_satis_mehsul_adi ON satis_log (mehsul_adi);
CREATE INDEX idx_satis_kateqoriya ON satis_log (kateqoriya);
CREATE INDEX idx_satis_mebleg     ON satis_log (mebleg);
CREATE INDEX idx_satis_tarix      ON satis_log (tarix);
SELECT olc('36 T2', $$INSERT INTO satis_log
SELECT 300000 + i, i % 20000 + 1, 'Mehsul ' || (i % 5000), 'Ofis', 'Bakı', 'tamam', 1, i % 5000 + 10,
       DATE '2022-01-01' + (i % 1000) FROM generate_series(1, 100000) AS i$$);
DELETE FROM satis_log WHERE id > 300000;
DROP INDEX idx_satis_id, idx_satis_mehsul_adi, idx_satis_kateqoriya, idx_satis_mebleg, idx_satis_tarix;
VACUUM ANALYZE satis_log;

ALTER TABLE satis_log ADD CONSTRAINT pk_satis_log PRIMARY KEY (id);
CREATE TABLE satis_qeyd (
    id       INT GENERATED ALWAYS AS IDENTITY,
    satis_id INT NOT NULL,
    qeyd     VARCHAR(100),
    CONSTRAINT pk_satis_qeyd PRIMARY KEY (id),
    CONSTRAINT fk_qeyd_satis FOREIGN KEY (satis_id) REFERENCES satis_log (id)
);
INSERT INTO satis_qeyd (satis_id, qeyd) SELECT i, 'Qeyd ' || i FROM generate_series(1, 200000) AS i;
ANALYZE satis_qeyd;
SELECT olc('37 indekssiz', $$DELETE FROM satis_log WHERE id BETWEEN 250001 AND 250020$$);
CREATE INDEX idx_qeyd_satis_id ON satis_qeyd (satis_id);
-- FK yoxlamasının saxlanmış planı yenilənsin deyə
DISCARD PLANS;
SELECT olc('37 indeksle', $$DELETE FROM satis_log WHERE id BETWEEN 250021 AND 250040$$);

CREATE INDEX idx_satis_kateqoriya ON satis_log (kateqoriya);
CREATE INDEX idx_satis_seher      ON satis_log (seher);
ANALYZE satis_log;
SELECT olc('38 a', $$SELECT * FROM satis_log WHERE kateqoriya = 'Ofis' AND seher = 'Bakı'$$);
DROP INDEX idx_satis_kateqoriya, idx_satis_seher;
CREATE INDEX idx_satis_kat_seher ON satis_log (kateqoriya, seher);
ANALYZE satis_log;
SELECT olc('38 b', $$SELECT * FROM satis_log WHERE kateqoriya = 'Ofis' AND seher = 'Bakı'$$);

SELECT olcu('39 evvel', 'pk_satis_log');
UPDATE satis_log SET miqdar = miqdar + 1 WHERE id % 5 < 2;
SELECT pg_stat_force_next_flush();
SELECT olcu('39 update sonra', 'pk_satis_log');
INSERT INTO netice (ad, metn)
SELECT '39 n_dead_tup', n_dead_tup::text FROM pg_stat_user_tables
WHERE schemaname = 'olcme' AND relname = 'satis_log';
REINDEX INDEX pk_satis_log;
SELECT olcu('39 reindex sonra', 'pk_satis_log');

SELECT version();
SELECT string_agg('### ' || ad || E'\n' || metn, E'\n' ORDER BY sira) AS hesabat FROM netice;
