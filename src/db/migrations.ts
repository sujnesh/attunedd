import type { SQLiteDatabase } from 'react-native-sqlite-storage';
import { ALL_TABLES, CREATE_INDEXES, SCHEMA_VERSION } from './schema';

export async function runMigrations(db: SQLiteDatabase): Promise<void> {
  const currentVersion = await getSchemaVersion(db);

  if (currentVersion >= SCHEMA_VERSION) {
    return;
  }

  await db.transaction(async (tx) => {
    for (const ddl of ALL_TABLES) {
      await tx.executeSql(ddl);
    }

    for (const idx of CREATE_INDEXES) {
      await tx.executeSql(idx);
    }

    await tx.executeSql(
      `INSERT OR REPLACE INTO meta_state (key, value) VALUES ('schema_version', ?);`,
      [String(SCHEMA_VERSION)]
    );
  });
}

async function getSchemaVersion(db: SQLiteDatabase): Promise<number> {
  try {
    const [results] = await db.executeSql(
      `SELECT value FROM meta_state WHERE key = 'schema_version';`
    );
    if (results.rows.length > 0) {
      return parseInt(results.rows.item(0).value, 10) || 0;
    }
  } catch {
    // Table doesn't exist yet
  }
  return 0;
}
