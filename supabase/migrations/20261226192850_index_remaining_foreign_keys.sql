-- Add covering indexes for every remaining public foreign key.
-- These reduce the cost of joins and parent-row updates/deletes as household data grows.
DO $$
DECLARE
  fk record;
  idx_name text;
BEGIN
  FOR fk IN
    SELECT
      c.conrelid,
      rel.relname AS table_name,
      c.conkey,
      string_agg(format('%I', a.attname), ', ' ORDER BY k.ord) AS cols_sql,
      string_agg(a.attname, '_' ORDER BY k.ord) AS cols_name
    FROM pg_constraint c
    JOIN pg_class rel ON rel.oid = c.conrelid
    JOIN pg_namespace ns ON ns.oid = rel.relnamespace
    CROSS JOIN LATERAL unnest(c.conkey) WITH ORDINALITY AS k(attnum, ord)
    JOIN pg_attribute a ON a.attrelid = c.conrelid AND a.attnum = k.attnum
    WHERE c.contype = 'f'
      AND ns.nspname = 'public'
    GROUP BY c.oid, c.conrelid, rel.relname, c.conkey
    HAVING NOT EXISTS (
      SELECT 1
      FROM pg_index i
      WHERE i.indrelid = c.conrelid
        AND i.indisvalid
        AND i.indisready
        AND i.indpred IS NULL
        AND i.indexprs IS NULL
        AND (
          SELECT array_agg(ix.attnum::smallint ORDER BY ix.ord)
          FROM unnest(i.indkey) WITH ORDINALITY AS ix(attnum, ord)
          WHERE ix.ord <= cardinality(c.conkey)
        ) = c.conkey
    )
  LOOP
    idx_name := left('idx_' || fk.table_name || '_' || fk.cols_name || '_fk', 63);
    EXECUTE format('CREATE INDEX IF NOT EXISTS %I ON %s (%s)', idx_name, fk.conrelid::regclass, fk.cols_sql);
  END LOOP;
END $$;
