import { initializeApp, getApp, getApps } from 'firebase/app';
import { getAuth } from 'firebase/auth';
import { getFirestore } from 'firebase/firestore';

function readEnv(key) {
  const raw = import.meta.env[key];
  if (raw === undefined || raw === null) return '';
  return String(raw)
    .replace(/^\uFEFF/, '')
    .trim()
    .replace(/^['"]|['"]$/g, '')
    .trim();
}

const apiKey = readEnv('VITE_FIREBASE_API_KEY');
const authDomain = readEnv('VITE_FIREBASE_AUTH_DOMAIN');
const databaseURL = readEnv('VITE_FIREBASE_DATABASE_URL');
const projectId = readEnv('VITE_FIREBASE_PROJECT_ID');
const storageBucket = readEnv('VITE_FIREBASE_STORAGE_BUCKET');
const messagingSenderId = readEnv('VITE_FIREBASE_MESSAGING_SENDER_ID');
const appId = readEnv('VITE_FIREBASE_APP_ID');
const measurementId = readEnv('VITE_FIREBASE_MEASUREMENT_ID');

const firebaseConfig = {
  apiKey,
  authDomain,
  ...(databaseURL ? { databaseURL } : {}),
  projectId,
  storageBucket,
  messagingSenderId,
  appId,
  ...(measurementId ? { measurementId } : {}),
};

export const isFirebaseConfigured = Boolean(
  apiKey &&
    projectId &&
    appId &&
    !apiKey.startsWith('your_') &&
    !appId.startsWith('your_')
);

let app = null;
let auth = null;
let db = null;

if (isFirebaseConfigured) {
  app = getApps().length > 0 ? getApp() : initializeApp(firebaseConfig);
  auth = getAuth(app);
  db = getFirestore(app);
}

export { app, auth, db, firebaseConfig };
