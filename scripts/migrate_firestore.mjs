// Copies every Firestore document (including all nested subcollections)
// from one Firebase project to another. Works on the free Spark plan because
// it only uses normal reads/writes through the Admin SDK — no managed
// export/import or Cloud Storage bucket is needed.
//
// Usage (PowerShell):
//   $env:SOURCE_CREDENTIALS = "C:\keys\old-project-sa.json"
//   $env:TARGET_CREDENTIALS = "C:\keys\new-project-sa.json"
//   $env:DRY_RUN = "yes"            # optional: only count documents
//   $env:COLLECTIONS = "users,quizzes"  # optional: copy only these top-level collections
//   node scripts/migrate_firestore.mjs
//
// Spark plan quotas are 50,000 reads and 20,000 writes per day per project.
// Run with DRY_RUN=yes first to see the total. If it exceeds 20,000 documents,
// split the work across days with COLLECTIONS. Re-running is safe: documents
// are overwritten with set(), never duplicated.

import { readFileSync } from 'node:fs';
import { cert, initializeApp } from 'firebase-admin/app';
import {
  DocumentReference,
  getFirestore,
} from 'firebase-admin/firestore';

function loadCredentials(envName) {
  const path = process.env[envName];
  if (!path) throw new Error(`${envName} is required (path to a service account JSON).`);
  return JSON.parse(readFileSync(path, 'utf8'));
}

const sourceCredentials = loadCredentials('SOURCE_CREDENTIALS');
const targetCredentials = loadCredentials('TARGET_CREDENTIALS');

if (sourceCredentials.project_id === targetCredentials.project_id) {
  throw new Error('Source and target service accounts belong to the same project.');
}

const dryRun = process.env.DRY_RUN === 'yes';
const onlyCollections = (process.env.COLLECTIONS || '')
  .split(',')
  .map((name) => name.trim())
  .filter(Boolean);

const source = getFirestore(initializeApp({ credential: cert(sourceCredentials) }, 'source'));
const target = getFirestore(initializeApp({ credential: cert(targetCredentials) }, 'target'));

// DocumentReference values point at the source project; rebuild them so they
// point at the same path in the target project. Timestamps, GeoPoints, Bytes,
// numbers, strings, etc. are copied as-is.
function remap(value) {
  if (value instanceof DocumentReference) return target.doc(value.path);
  if (Array.isArray(value)) return value.map(remap);
  if (value && typeof value === 'object' && value.constructor === Object) {
    return Object.fromEntries(Object.entries(value).map(([key, inner]) => [key, remap(inner)]));
  }
  return value;
}

const writer = dryRun ? null : target.bulkWriter();
writer?.onWriteError((error) => {
  if (error.failedAttempts < 5) return true; // retry transient errors
  console.error(`FAILED ${error.documentRef.path}: ${error.message}`);
  stats.failed += 1;
  return false;
});

const stats = { documents: 0, failed: 0 };

async function copyCollection(collectionRef) {
  // listDocuments() also returns "phantom" parent docs that have no data but
  // do have subcollections, so nested data is never skipped.
  const refs = await collectionRef.listDocuments();
  for (const ref of refs) {
    const snapshot = await ref.get();
    if (snapshot.exists) {
      stats.documents += 1;
      if (!dryRun) writer.set(target.doc(ref.path), remap(snapshot.data()));
      if (stats.documents % 500 === 0) console.log(`... ${stats.documents} documents`);
    }
    for (const sub of await ref.listCollections()) {
      await copyCollection(sub);
    }
  }
}

const topLevel = await source.listCollections();
const selected = onlyCollections.length
  ? topLevel.filter((collection) => onlyCollections.includes(collection.id))
  : topLevel;

console.log(
  `${dryRun ? '[DRY RUN] Counting' : 'Copying'} ${sourceCredentials.project_id} -> ${targetCredentials.project_id}`,
);
console.log(`Collections: ${selected.map((collection) => collection.id).join(', ') || '(none)'}`);

for (const collection of selected) {
  const before = stats.documents;
  await copyCollection(collection);
  console.log(`  ${collection.id}: ${stats.documents - before} documents (incl. subcollections)`);
}

await writer?.close();
console.log(JSON.stringify({ dryRun, ...stats }));
if (stats.failed > 0) process.exitCode = 1;
