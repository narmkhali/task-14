DROP SCHEMA IF EXISTS magaza CASCADE;
CREATE SCHEMA IF NOT EXISTS magaza;
SET search_path TO magaza, public;
SET max_parallel_workers_per_gather = 0;

DROP TABLE IF EXISTS satis_log;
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

-- 1-ci tapşırıq
CREATE TABLE kateqoriya (
    id INT GENERATED ALWAYS AS IDENTITY,
    ad VARCHAR(50) NOT NULL,
    CONSTRAINT pk_kateqoriya PRIMARY KEY (id)
);

-- 2-ci tapşırıq
CREATE TABLE mehsul (
    id            INT,
    ad            VARCHAR(100)   NOT NULL,
    kateqoriya_id INT,
    qiymet        NUMERIC(10, 2) NOT NULL,
    anbarda_say   INT,
    aktiv         BOOLEAN,
    CONSTRAINT pk_mehsul PRIMARY KEY (id)
);

-- 3-cü tapşırıq
CREATE TABLE musteri (
    id               INT,
    ad               VARCHAR(50)  NOT NULL,
    soyad            VARCHAR(50)  NOT NULL,
    email            VARCHAR(120) NOT NULL,
    telefon          VARCHAR(20),
    qeydiyyat_tarixi DATE,
    CONSTRAINT pk_musteri PRIMARY KEY (id)
);

-- 4-cü tapşırıq
CREATE TABLE sifaris_detal (
    sifaris_id   INT,
    mehsul_id    INT,
    say          INT,
    vahid_qiymet NUMERIC(10, 2),
    CONSTRAINT pk_sifaris_detal PRIMARY KEY (sifaris_id, mehsul_id)
);

-- 5-ci tapşırıq
SELECT tablename, indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'magaza';
-- İzah: PRIMARY KEY təkrarsızlığı yoxlamaq üçün avtomatik unikal indeks yaradır, ona görə nəticə boş deyil.
-- Fərq: UNIQUE + NOT NULL eyni yoxlamanı edir, amma cədvəldə çox ola bilər; PRIMARY KEY isə yalnız birdir
-- və sətrin əsas kimliyidir (FK susmaya görə ona istinad edir).

-- 6-cı tapşırıq
ALTER TABLE musteri
    ADD CONSTRAINT uq_musteri_email UNIQUE (email);

INSERT INTO musteri (id, ad, soyad, email, telefon)
VALUES (1, 'Aysel', 'Əliyeva', 'aysel@mail.com', '0551112233');

-- INSERT INTO musteri (id, ad, soyad, email, telefon)
-- VALUES (2, 'Kamran', 'Həsənov', 'aysel@mail.com', '0502223344');
-- Xəta: duplicate key value violates unique constraint "uq_musteri_email"

-- 7-ci tapşırıq
INSERT INTO kateqoriya (ad) VALUES ('Texnika'), ('Mebel'), ('Kitab');

ALTER TABLE mehsul
    ADD CONSTRAINT uq_mehsul_kateqoriya_ad UNIQUE (kateqoriya_id, ad);

INSERT INTO mehsul VALUES (1, 'Klaviatura', 1, 45, 10, false);

INSERT INTO mehsul VALUES (2, 'Klaviatura', 2, 50, 5, false);

-- INSERT INTO mehsul VALUES (3, 'Klaviatura', 1, 60, 5, false);
-- Xəta: duplicate key value violates unique constraint "uq_mehsul_kateqoriya_ad"

-- 8-ci tapşırıq
ALTER TABLE musteri
    ADD CONSTRAINT uq_musteri_telefon UNIQUE (telefon);

INSERT INTO musteri (id, ad, soyad, email, telefon)
VALUES (2, 'Kamran', 'Həsənov', 'kamran@mail.com', NULL);
INSERT INTO musteri (id, ad, soyad, email, telefon)
VALUES (3, 'Nigar', 'Quliyeva', 'nigar@mail.com', NULL);
-- İzah: NULL "naməlum" deməkdir, NULL = NULL heç vaxt TRUE vermir, ona görə UNIQUE onları təkrar saymır.

UPDATE musteri SET telefon = '0703334455' WHERE id = 3;
ALTER TABLE musteri DROP CONSTRAINT uq_musteri_telefon;
ALTER TABLE musteri
    ADD CONSTRAINT uq_musteri_telefon UNIQUE NULLS NOT DISTINCT (telefon);

-- INSERT INTO musteri (id, ad, soyad, email, telefon)
-- VALUES (4, 'Rauf', 'Məmmədov', 'rauf@mail.com', NULL);
-- Xəta: duplicate key value violates unique constraint "uq_musteri_telefon"

ALTER TABLE musteri DROP CONSTRAINT uq_musteri_telefon;
ALTER TABLE musteri ADD CONSTRAINT uq_musteri_telefon UNIQUE (telefon);

-- 9-cu tapşırıq
CREATE UNIQUE INDEX idx_mehsul_bir_aktiv ON mehsul (kateqoriya_id) WHERE aktiv;

INSERT INTO mehsul VALUES (3, 'Monitor', 1, 300, 4, true);
INSERT INTO mehsul VALUES (4, 'Siçan', 1, 20, 30, false);
-- INSERT INTO mehsul VALUES (5, 'Printer', 1, 250, 2, true);
-- Xəta: duplicate key value violates unique constraint "idx_mehsul_bir_aktiv"

-- 10-cu tapşırıq
ALTER TABLE mehsul
    ADD CONSTRAINT chk_mehsul_qiymet CHECK (qiymet > 0),
    ADD CONSTRAINT chk_mehsul_anbar  CHECK (anbarda_say >= 0);

-- INSERT INTO mehsul VALUES (5, 'Printer', 1, 0, 2, false);
-- Xəta: new row for relation "mehsul" violates check constraint "chk_mehsul_qiymet"
-- INSERT INTO mehsul VALUES (5, 'Printer', 1, 250, -1, false);
-- Xəta: new row for relation "mehsul" violates check constraint "chk_mehsul_anbar"

-- 11-ci tapşırıq
ALTER TABLE musteri
    ADD CONSTRAINT chk_musteri_email CHECK (
            email LIKE '%@%'
        AND email LIKE '%.%'
        AND email NOT LIKE '% %'
        AND LENGTH(email) > 5
    );

-- INSERT INTO musteri (id, ad, soyad, email) VALUES (4, 'Rauf', 'Məmmədov', 'rauf mail.com');
-- Xəta: new row for relation "musteri" violates check constraint "chk_musteri_email"

-- 12-ci tapşırıq
ALTER TABLE mehsul ADD COLUMN endirimli_qiymet NUMERIC(10, 2);
ALTER TABLE mehsul
    ADD CONSTRAINT chk_mehsul_endirim
        CHECK (endirimli_qiymet <= qiymet AND endirimli_qiymet >= 0);

UPDATE mehsul SET endirimli_qiymet = 40 WHERE id = 1;
-- UPDATE mehsul SET endirimli_qiymet = 100 WHERE id = 1;
-- Xəta: new row for relation "mehsul" violates check constraint "chk_mehsul_endirim"

-- 13-cü tapşırıq
CREATE TABLE sifaris (
    id          INT,
    musteri_id  INT NOT NULL,
    status      VARCHAR(20) NOT NULL,
    legv_sebebi VARCHAR(200),
    CONSTRAINT pk_sifaris PRIMARY KEY (id),
    CONSTRAINT chk_sifaris_status
        CHECK (status IN ('gozleyir', 'gonderilib', 'catdirilib', 'legv')),
    CONSTRAINT chk_sifaris_legv
        CHECK (status <> 'legv' OR legv_sebebi IS NOT NULL)
);

INSERT INTO sifaris VALUES (1, 1, 'gozleyir', NULL);
INSERT INTO sifaris VALUES (2, 1, 'legv', 'Müştəri imtina etdi');
-- INSERT INTO sifaris VALUES (3, 1, 'yoldadir', NULL);
-- Xəta: new row for relation "sifaris" violates check constraint "chk_sifaris_status"
-- INSERT INTO sifaris VALUES (3, 1, 'legv', NULL);
-- Xəta: new row for relation "sifaris" violates check constraint "chk_sifaris_legv"

-- 14-cü tapşırıq
UPDATE mehsul SET endirimli_qiymet = NULL WHERE id = 1;
-- İzah: NULL <= qiymet nəticəsi UNKNOWN-dur. CHECK sətri yalnız FALSE olanda rədd edir,
-- TRUE və UNKNOWN isə keçir.

UPDATE mehsul SET endirimli_qiymet = qiymet WHERE endirimli_qiymet IS NULL;
ALTER TABLE mehsul DROP CONSTRAINT chk_mehsul_endirim;
ALTER TABLE mehsul
    ADD CONSTRAINT chk_mehsul_endirim
        CHECK (endirimli_qiymet IS NOT NULL
               AND endirimli_qiymet <= qiymet
               AND endirimli_qiymet >= 0);

-- UPDATE mehsul SET endirimli_qiymet = NULL WHERE id = 1;
-- Xəta: new row for relation "mehsul" violates check constraint "chk_mehsul_endirim"

-- 15-ci tapşırıq
ALTER TABLE musteri ALTER COLUMN qeydiyyat_tarixi SET DEFAULT CURRENT_DATE;
ALTER TABLE mehsul  ALTER COLUMN anbarda_say      SET DEFAULT 0;
ALTER TABLE mehsul  ALTER COLUMN aktiv            SET DEFAULT true;
ALTER TABLE sifaris ALTER COLUMN status           SET DEFAULT 'gozleyir';

-- 16-cı tapşırıq
INSERT INTO musteri (id, ad, soyad, email)
VALUES (4, 'Rauf', 'Məmmədov', 'rauf@mail.com');
INSERT INTO musteri (id, ad, soyad, email, qeydiyyat_tarixi)
VALUES (5, 'Leyla', 'İsmayılova', 'leyla@mail.com', NULL);

SELECT id, ad, qeydiyyat_tarixi FROM musteri WHERE id IN (4, 5);
-- İzah: DEFAULT yalnız sütun INSERT-də yazılmayanda işləyir. Açıq NULL da verilmiş dəyərdir, ona görə NULL qalır.

-- 17-ci tapşırıq
ALTER TABLE sifaris_detal
    ADD COLUMN cemi NUMERIC(12, 2) GENERATED ALWAYS AS (say * vahid_qiymet) STORED;

INSERT INTO sifaris_detal (sifaris_id, mehsul_id, say, vahid_qiymet)
VALUES (1, 1, 2, 45), (1, 2, 1, 50), (2, 1, 3, 45);
SELECT * FROM sifaris_detal;

-- Nəticə: cemi sütununu baza özü hesablayır, əl ilə dəyişmək olmur.
-- UPDATE sifaris_detal SET cemi = 500 WHERE sifaris_id = 1;
-- Xəta: column "cemi" can only be updated to DEFAULT

-- 18-ci tapşırıq
ALTER TABLE mehsul
    ADD CONSTRAINT fk_mehsul_kateqoriya
        FOREIGN KEY (kateqoriya_id) REFERENCES kateqoriya (id);
ALTER TABLE sifaris
    ADD CONSTRAINT fk_sifaris_musteri
        FOREIGN KEY (musteri_id) REFERENCES musteri (id);

-- INSERT INTO mehsul (id, ad, kateqoriya_id, qiymet, endirimli_qiymet)
-- VALUES (5, 'Printer', 999, 250, 250);
-- Xəta: insert or update on table "mehsul" violates foreign key constraint "fk_mehsul_kateqoriya"

-- 19-cu tapşırıq
ALTER TABLE sifaris_detal
    ADD CONSTRAINT fk_detal_sifaris
        FOREIGN KEY (sifaris_id) REFERENCES sifaris (id) ON DELETE CASCADE,
    ADD CONSTRAINT fk_detal_mehsul
        FOREIGN KEY (mehsul_id) REFERENCES mehsul (id) ON DELETE RESTRICT;

ALTER TABLE mehsul DROP CONSTRAINT fk_mehsul_kateqoriya;
ALTER TABLE mehsul
    ADD CONSTRAINT fk_mehsul_kateqoriya
        FOREIGN KEY (kateqoriya_id) REFERENCES kateqoriya (id) ON DELETE SET NULL;

DELETE FROM sifaris WHERE id = 2;
SELECT * FROM sifaris_detal WHERE sifaris_id = 2;
-- Sifariş silindi, detalları da silindi, 0 sətir qaldı.
-- Detalda istifadə olunan məhsul silinmir.
-- DELETE FROM mehsul WHERE id = 1;
-- Xəta: update or delete on table "mehsul" violates foreign key constraint "fk_detal_mehsul" on table "sifaris_detal"

INSERT INTO mehsul (id, ad, kateqoriya_id, qiymet, endirimli_qiymet)
VALUES (5, 'SQL kitabı', 3, 25, 20);
DELETE FROM kateqoriya WHERE id = 3;
SELECT id, ad, kateqoriya_id FROM mehsul WHERE id = 5;
-- Kateqoriya silindi, məhsul qaldı, kateqoriya_id NULL oldu.

-- 20-ci tapşırıq
ALTER TABLE musteri ADD COLUMN devet_eden_id INT;
ALTER TABLE musteri
    ADD CONSTRAINT fk_musteri_devet
        FOREIGN KEY (devet_eden_id) REFERENCES musteri (id)
        DEFERRABLE INITIALLY DEFERRED;

BEGIN;
INSERT INTO musteri (id, ad, soyad, email, devet_eden_id)
VALUES (6, 'Orxan', 'Səfərov', 'orxan@mail.com', 7);
INSERT INTO musteri (id, ad, soyad, email, devet_eden_id)
VALUES (7, 'Günel', 'Rzayeva', 'gunel@mail.com', 6);
COMMIT;

SELECT id, ad, devet_eden_id FROM musteri WHERE id IN (6, 7);

-- 21-ci tapşırıq
INSERT INTO mehsul (id, ad, kateqoriya_id, qiymet, endirimli_qiymet, anbarda_say, aktiv)
VALUES (6, 'Stol', 2, 180, 150, NULL, false);

-- ALTER TABLE mehsul ALTER COLUMN anbarda_say SET NOT NULL;
-- Xəta: column "anbarda_say" of relation "mehsul" contains null values

SELECT id, ad FROM mehsul WHERE anbarda_say IS NULL;
UPDATE mehsul SET anbarda_say = 0 WHERE anbarda_say IS NULL;
ALTER TABLE mehsul ALTER COLUMN anbarda_say SET NOT NULL;

-- 22-ci tapşırıq
ALTER TABLE mehsul
    DROP CONSTRAINT chk_mehsul_qiymet,
    ADD CONSTRAINT chk_mehsul_qiymet CHECK (qiymet > 0 AND qiymet < 100000);
-- Silmə və əlavə etmə eyni ALTER TABLE-da yazılır.

-- UPDATE mehsul SET qiymet = 100000 WHERE id = 1;
-- Xəta: new row for relation "mehsul" violates check constraint "chk_mehsul_qiymet"

-- 23-cü tapşırıq
ALTER TABLE musteri
    ADD CONSTRAINT chk_musteri_telefon CHECK (telefon LIKE '+994%') NOT VALID;

-- INSERT INTO musteri (id, ad, soyad, email, telefon)
-- VALUES (8, 'Tural', 'Babayev', 'tural@mail.com', '0554445566');
-- Xəta: new row for relation "musteri" violates check constraint "chk_musteri_telefon"
-- INSERT INTO musteri (id, ad, soyad, email, telefon)
-- VALUES (8, 'Tural', 'Babayev', 'tural@mail.com', '12345');
-- Xəta: new row for relation "musteri" violates check constraint "chk_musteri_telefon"

UPDATE musteri SET telefon = '+994' || SUBSTRING(telefon FROM 2)
WHERE telefon NOT LIKE '+994%';
ALTER TABLE musteri VALIDATE CONSTRAINT chk_musteri_telefon;
-- NOT VALID yalnız yeni və dəyişən sətirləri yoxlayır, VALIDATE isə köhnə sətirləri də yoxlayıb təsdiqləyir.

-- 24-cü tapşırıq
ALTER TABLE sifaris_detal DROP CONSTRAINT fk_detal_sifaris;
INSERT INTO sifaris_detal (sifaris_id, mehsul_id, say, vahid_qiymet) VALUES (10, 1, 1, 45);
INSERT INTO sifaris (id, musteri_id) VALUES (10, 1);
ALTER TABLE sifaris_detal
    ADD CONSTRAINT fk_detal_sifaris
        FOREIGN KEY (sifaris_id) REFERENCES sifaris (id)
        ON DELETE CASCADE
        DEFERRABLE INITIALLY IMMEDIATE;

BEGIN;
SET CONSTRAINTS ALL DEFERRED;
INSERT INTO sifaris_detal (sifaris_id, mehsul_id, say, vahid_qiymet) VALUES (11, 1, 1, 45);
INSERT INTO sifaris (id, musteri_id) VALUES (11, 1);
COMMIT;
-- 1-ci yolda FK olmayan müddətdə hər kəs yetim sətir yaza bilər və FK geri qayıtmaya bilər;
-- 2-ci yol daha təhlükəsizdir, amma bir səhv sətir COMMIT-də bütün yükləməni geri qaytarır.

-- 25-ci tapşırıq
SELECT conrelid::regclass::text AS cedvel,
       conname                  AS mehdudiyyet,
       CASE contype
           WHEN 'p' THEN 'Esas acar'
           WHEN 'u' THEN 'Tekrarsiz'
           WHEN 'c' THEN 'Yoxlama'
           WHEN 'f' THEN 'Xarici acar'
       END                      AS tip,
       pg_get_constraintdef(oid) AS terif
FROM pg_constraint
WHERE connamespace = 'magaza'::regnamespace
  AND contype IN ('p', 'u', 'c', 'f')
ORDER BY cedvel, tip;

-- 26-cı tapşırıq
ANALYZE satis_log;
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM satis_log WHERE mehsul_adi = 'Mehsul 4321';

CREATE INDEX idx_satis_mehsul_adi ON satis_log (mehsul_adi);
ANALYZE satis_log;

EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM satis_log WHERE mehsul_adi = 'Mehsul 4321';
-- İndekssiz bütün cədvəl oxunur, indekslə yalnız 60 uyğun sətrin blokları.

-- 27-ci tapşırıq
CREATE INDEX idx_satis_kat_tarix ON satis_log (kateqoriya, tarix);
ANALYZE satis_log;

-- (a) kateqoriya
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM satis_log WHERE kateqoriya = 'Ofis';
-- (b) tarix
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM satis_log WHERE tarix = DATE '2022-06-02';
-- (c) hər ikisi
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM satis_log WHERE kateqoriya = 'Ofis' AND tarix = DATE '2022-06-02';
-- (a) və (c) indeksin sol sütunundan (kateqoriya) başlayır, ona görə səmərəlidir. (b)-də sol sütun yoxdur:
-- plan indeksi göstərsə də, lazımi yerə enmir, indeksi başdan-başa oxuyur (Buffers rəqəminə baxın).
-- Sütun sırası buna görə vacibdir: indeks əvvəl kateqoriyaya, sonra onun daxilində tarixə görə sıralanır.

-- 28-ci tapşırıq
ALTER TABLE satis_log ADD CONSTRAINT uq_satis_id UNIQUE (id);
CREATE UNIQUE INDEX idx_satis_id_unikal ON satis_log (id);

SELECT conname FROM pg_constraint WHERE conrelid = 'satis_log'::regclass;
SELECT indexname FROM pg_indexes
WHERE schemaname = 'magaza' AND indexname IN ('uq_satis_id', 'idx_satis_id_unikal');

ALTER TABLE satis_log DROP CONSTRAINT uq_satis_id;
-- ALTER TABLE satis_log DROP CONSTRAINT idx_satis_id_unikal;
-- Constraint "idx_satis_id_unikal" of relation "satis_log" does not exist
DROP INDEX idx_satis_id_unikal;
-- UNIQUE məhdudiyyət qaydadır və özü üçün indeks yaradır; UNIQUE INDEX isə yalnız indeksdir.

-- 29-cu tapşırıq
CREATE INDEX idx_satis_status_tam ON satis_log (status);
ANALYZE satis_log;
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM satis_log WHERE status = 'legv';
SELECT pg_size_pretty(pg_relation_size('idx_satis_status_tam')) AS tam_olcu;
DROP INDEX idx_satis_status_tam;

CREATE INDEX idx_satis_status_legv ON satis_log (status) WHERE status = 'legv';
ANALYZE satis_log;
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM satis_log WHERE status = 'legv';
SELECT pg_size_pretty(pg_relation_size('idx_satis_status_legv')) AS partial_olcu;
-- Partial indeks yalnız ~1% sətri saxlayır, ona görə çox kiçikdir. Sorğular həmişə status = 'legv' şərti ilə gəlirsə, partial indeks daha sərfəlidir.

-- 30-cu tapşırıq
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM satis_log WHERE UPPER(mehsul_adi) = 'MEHSUL 100';
-- İndeksdə mehsul_adi saxlanılır, UPPER(mehsul_adi) yox.

-- 1-ci həll: ifadə üzrə indeks
CREATE INDEX idx_satis_mehsul_upper ON satis_log (UPPER(mehsul_adi));
ANALYZE satis_log;
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM satis_log WHERE UPPER(mehsul_adi) = 'MEHSUL 100';

-- 2-ci həll: sütunu funksiyaya salmamaq, axtarılan dəyəri çevirmək (26-cı tapşırığın indeksi işləyir)
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM satis_log WHERE mehsul_adi = INITCAP('MEHSUL 100');

-- 31-ci tapşırıq
CREATE INDEX idx_satis_seher_tarix ON satis_log (seher) INCLUDE (tarix);
VACUUM ANALYZE satis_log;
EXPLAIN (ANALYZE, BUFFERS)
SELECT seher, tarix FROM satis_log WHERE seher = 'Gəncə';
-- Bütün lazımi sütunlar indeksdədir. Heap Fetches = 0 o deməkdir ki, cədvələ heç müraciət olunmayıb;
-- VACUUM görünürlük xəritəsini yenilədiyi üçün sətirləri cədvəldə yoxlamağa ehtiyac qalmır.

-- 32-ci tapşırıq
CREATE INDEX idx_satis_mebleg_desc ON satis_log (mebleg DESC);
ANALYZE satis_log;
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM satis_log ORDER BY mebleg DESC LIMIT 20;

EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM satis_log ORDER BY mebleg DESC NULLS LAST LIMIT 20;

CREATE INDEX idx_satis_mebleg_nl ON satis_log (mebleg DESC NULLS LAST);
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM satis_log ORDER BY mebleg DESC NULLS LAST LIMIT 20;
--
-- İndeks artıq sıralıdır, ilk 20 sətri oxumaq bəsdir. DESC susmaya görə NULLS FIRST-dür,
-- NULLS LAST üçün eyni sıralama ilə ayrıca indeks lazımdır.

-- 33-cü tapşırıq
SELECT indexname,
       pg_size_pretty(pg_relation_size(indexname::regclass)) AS olcu,
       ROUND(100.0 * pg_relation_size(indexname::regclass)
                   / pg_relation_size('satis_log'), 1)       AS cedvele_nisbet_faiz,
       indexdef
FROM pg_indexes
WHERE schemaname = 'magaza' AND tablename = 'satis_log'
ORDER BY pg_relation_size(indexname::regclass) DESC;
-- Ən "bahalı" indeks siyahıda birincidir: idx_satis_seher_tarix.

-- 34-cü tapşırıq
SELECT pg_stat_force_next_flush();
SELECT pg_stat_reset();

SELECT COUNT(*) FROM satis_log WHERE mehsul_adi = 'Mehsul 10';
SELECT COUNT(*) FROM satis_log WHERE kateqoriya = 'Kitab' AND tarix = DATE '2022-01-05';
SELECT COUNT(*) FROM satis_log WHERE status = 'legv';
SELECT COUNT(*) FROM satis_log WHERE UPPER(mehsul_adi) = 'MEHSUL 20';
SELECT seher, tarix FROM satis_log WHERE seher = 'Şəki' LIMIT 5;
SELECT id, mebleg FROM satis_log ORDER BY mebleg DESC LIMIT 5;

SELECT pg_stat_force_next_flush();
SELECT indexrelname AS indeks,
       idx_scan     AS skan_sayi,
       CASE WHEN idx_scan = 0 THEN 'Istifade olunmur' ELSE 'Istifade olunur' END AS veziyyet
FROM pg_stat_user_indexes
WHERE schemaname = 'magaza' AND relname = 'satis_log'
ORDER BY idx_scan;
-- idx_scan = 0 olan indeks bu sorğularda lazım olmayıb, amma yer tutur və yazmanı yavaşladır.

-- 35-ci tapşırıq
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM satis_log WHERE mehsul_adi LIKE '%hsul 4321%';

CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE INDEX idx_satis_mehsul_trgm ON satis_log USING GIN (mehsul_adi gin_trgm_ops);
ANALYZE satis_log;

EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM satis_log WHERE mehsul_adi LIKE '%hsul 4321%';
-- B-tree mətnin əvvəlinə görə sıralanır, "%" ilə başlayan axtarışda əvvəl məlum deyil.
-- pg_trgm mətni üçhərfli hissələrə bölür, GIN isə bu hissələri indeksləyir.

-- 36-cı tapşırıq
-- (a) indekssiz
DROP INDEX idx_satis_mehsul_adi, idx_satis_kat_tarix, idx_satis_status_legv,
           idx_satis_mehsul_upper, idx_satis_seher_tarix, idx_satis_mebleg_desc,
           idx_satis_mebleg_nl, idx_satis_mehsul_trgm;

EXPLAIN ANALYZE
INSERT INTO satis_log
SELECT 300000 + i, i % 20000 + 1, 'Mehsul ' || (i % 5000), 'Ofis', 'Bakı', 'tamam', 1, i % 5000 + 10,
       DATE '2022-01-01' + (i % 1000)
FROM generate_series(1, 100000) AS i;

-- (b) 5 indekslə
DELETE FROM satis_log WHERE id > 300000;
VACUUM satis_log;
CREATE INDEX idx_satis_id         ON satis_log (id);
CREATE INDEX idx_satis_mehsul_adi ON satis_log (mehsul_adi);
CREATE INDEX idx_satis_kateqoriya ON satis_log (kateqoriya);
CREATE INDEX idx_satis_mebleg     ON satis_log (mebleg);
CREATE INDEX idx_satis_tarix      ON satis_log (tarix);

EXPLAIN ANALYZE
INSERT INTO satis_log
SELECT 300000 + i, i % 20000 + 1, 'Mehsul ' || (i % 5000), 'Ofis', 'Bakı', 'tamam', 1, i % 5000 + 10,
       DATE '2022-01-01' + (i % 1000)
FROM generate_series(1, 100000) AS i;
-- Fərq (%) = (T2 - T1) / T1 * 100
-- Hər INSERT 5 indeksi də yeniləyir, ona görə artıq indekslər yazmanı xeyli yavaşladır.

DELETE FROM satis_log WHERE id > 300000;
DROP INDEX idx_satis_id, idx_satis_mehsul_adi, idx_satis_kateqoriya, idx_satis_mebleg, idx_satis_tarix;
VACUUM ANALYZE satis_log;

-- 37-ci tapşırıq
ALTER TABLE satis_log ADD CONSTRAINT pk_satis_log PRIMARY KEY (id);

CREATE TABLE satis_qeyd (
    id       INT GENERATED ALWAYS AS IDENTITY,
    satis_id INT NOT NULL,
    qeyd     VARCHAR(100),
    CONSTRAINT pk_satis_qeyd PRIMARY KEY (id),
    CONSTRAINT fk_qeyd_satis FOREIGN KEY (satis_id) REFERENCES satis_log (id)
);
INSERT INTO satis_qeyd (satis_id, qeyd)
SELECT i, 'Qeyd ' || i FROM generate_series(1, 200000) AS i;
ANALYZE satis_qeyd;

EXPLAIN ANALYZE DELETE FROM satis_log WHERE id BETWEEN 250001 AND 250020;

CREATE INDEX idx_qeyd_satis_id ON satis_qeyd (satis_id);
EXPLAIN ANALYZE DELETE FROM satis_log WHERE id BETWEEN 250021 AND 250040;
-- PostgreSQL FK sütununa avtomatik indeks yaratmır (yalnız PRIMARY KEY və UNIQUE üçün yaradır).
-- İndeks olmayanda hər silinən sətir üçün uşaq cədvəl başdan-başa oxunur, ona görə silmə yavaşdır.

-- 38-ci tapşırıq
-- (a) iki ayrı indeks
CREATE INDEX idx_satis_kateqoriya ON satis_log (kateqoriya);
CREATE INDEX idx_satis_seher      ON satis_log (seher);
ANALYZE satis_log;
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM satis_log WHERE kateqoriya = 'Ofis' AND seher = 'Bakı';
DROP INDEX idx_satis_kateqoriya, idx_satis_seher;

-- (b) bir kompozit indeks
CREATE INDEX idx_satis_kat_seher ON satis_log (kateqoriya, seher);
ANALYZE satis_log;
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM satis_log WHERE kateqoriya = 'Ofis' AND seher = 'Bakı';
-- (a)-da iki indeks ayrı oxunur və BitmapAnd ilə kəsişdirilir. (b) daha sürətlidir.

-- 39-cu tapşırıq
SELECT pg_size_pretty(pg_relation_size('pk_satis_log')) AS evvel;

UPDATE satis_log SET miqdar = miqdar + 1 WHERE id % 5 < 2;
SELECT pg_stat_force_next_flush();

SELECT pg_size_pretty(pg_relation_size('pk_satis_log')) AS update_sonra;
SELECT relname, n_live_tup, n_dead_tup
FROM pg_stat_user_tables
WHERE schemaname = 'magaza' AND relname = 'satis_log';

REINDEX INDEX pk_satis_log;
SELECT pg_size_pretty(pg_relation_size('pk_satis_log')) AS reindex_sonra;
-- MVCC-də UPDATE köhnə sətri silmir, yeni versiya yazır; indeksə də yeni qeydlər düşür (bloat).
-- REINDEX indeksi yenidən qurur və ölü qeydləri atır.

-- 40-cı tapşırıq
ANALYZE;
SELECT t.cedvel,
       t.setir_sayi,
       pg_size_pretty(t.cedvel_olcusu) AS cedvel_olcusu,
       t.indeks_sayi,
       pg_size_pretty(t.indeks_olcusu) AS indeks_olcusu,
       CASE WHEN t.pk_var THEN 'Var' ELSE 'Yoxdur' END AS primary_key,
       CASE
           WHEN NOT t.pk_var THEN 'Problemli'
           WHEN t.indeks_olcusu > t.cedvel_olcusu * 0.5 THEN 'Nezaret lazimdir'
           ELSE 'Normal'
       END AS status
FROM (
    SELECT c.relname               AS cedvel,
           c.reltuples::bigint     AS setir_sayi,
           pg_table_size(c.oid)    AS cedvel_olcusu,
           pg_indexes_size(c.oid)  AS indeks_olcusu,
           (SELECT COUNT(*) FROM pg_index i WHERE i.indrelid = c.oid) AS indeks_sayi,
           EXISTS (SELECT 1 FROM pg_constraint k
                   WHERE k.conrelid = c.oid AND k.contype = 'p')      AS pk_var
    FROM pg_class c
    WHERE c.relnamespace = 'magaza'::regnamespace
      AND c.relkind = 'r'
) AS t
ORDER BY t.cedvel_olcusu DESC;
-- Hər cədvəlin PK-sı var. Kiçik cədvəllərdə indeks cədvəlin özündən böyük görünür, ona görə status Nezaret lazimdir çıxır.
