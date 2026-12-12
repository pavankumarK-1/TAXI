const fs = require('fs');
const path = require('path');
const { PGlite } = require('@electric-sql/pglite');

const DATA_DIR = path.join(__dirname, 'data', 'pgdata');
const SQL_DIR = path.join(__dirname, 'sql');

const SCHEMA_SCRIPTS = [
  '02_create_tables.sql',
  '03_indexes.sql',
  '04_functions_and_procedures.sql',
  '05_triggers.sql',
  '06_views.sql',
  '07_sample_data.sql',
];

let dbInstance = null;

async function getDb() {
  if (!dbInstance) {
    fs.mkdirSync(path.dirname(DATA_DIR), { recursive: true });
    dbInstance = new PGlite(DATA_DIR);
    await dbInstance.waitReady;
    await ensureInitialized(dbInstance);
  }
  return dbInstance;
}

async function runSqlFiles(db) {
  for (const filename of SCHEMA_SCRIPTS) {
    const filePath = path.join(SQL_DIR, filename);
    const sqlText = fs.readFileSync(filePath, 'utf8');
    await db.exec(sqlText);
  }
}

async function ensureInitialized(db) {
  const res = await db.query(`SELECT to_regclass('public.customers') AS tbl`);
  if (!res.rows[0].tbl) {
    console.log('Initializing PostgreSQL (PGlite) database from sql/02..07...');
    await runSqlFiles(db);
    console.log('Database initialized with 16 tables, indexes, procedures, triggers, views, and sample data.');
  }
}

async function resetDb() {
  const db = await getDb();
  console.log('Resetting database from sql/02..07...');
  await runSqlFiles(db);
  console.log('Database reset complete.');
}

async function query(text, params = []) {
  const db = await getDb();
  return db.query(text, params);
}

async function exec(sqlText) {
  const db = await getDb();
  return db.exec(sqlText);
}

async function transaction(callback) {
  const db = await getDb();
  return db.transaction(callback);
}

module.exports = {
  getDb,
  query,
  exec,
  transaction,
  resetDb,
};
