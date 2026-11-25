import { initializeApp } from 'https://www.gstatic.com/firebasejs/11.4.0/firebase-app.js';
import {
  getAuth,
  GoogleAuthProvider,
  signInWithPopup,
  signInWithRedirect,
  getRedirectResult,
  signOut as fbSignOut,
  onAuthStateChanged,
} from 'https://www.gstatic.com/firebasejs/11.4.0/firebase-auth.js';
import {
  getFirestore,
  doc,
  collection,
  getDoc,
  getDocFromServer,
  getDocs,
  setDoc,
  updateDoc,
  deleteDoc,
  query,
  where,
  onSnapshot,
} from 'https://www.gstatic.com/firebasejs/11.4.0/firebase-firestore.js';

const firebaseConfig = {
  projectId: 'bold-notch-rg33w',
  appId: '1:995195703798:web:5c373e4cef599f933e77d7',
  apiKey: 'AIzaSyA5WZwT7AVYLsbjrM4M1CT8Ui1VswWAemU',
  authDomain: 'bold-notch-rg33w.firebaseapp.com',
  firestoreDatabaseId: 'ai-studio-budgetinaja-c01ccc24-5757-4d39-a3a4-7b4a609c94d0',
  storageBucket: 'bold-notch-rg33w.firebasestorage.app',
  messagingSenderId: '995195703798',
  measurementId: '',
  oAuthClientId: '995195703798-o3qe0g9b4gkh16tfernoed22u8h684k0.apps.googleusercontent.com',
  recaptchaSiteKey: '',
};

const app = initializeApp(firebaseConfig);
const auth = getAuth(app);
const db = firebaseConfig.firestoreDatabaseId
  ? getFirestore(app, firebaseConfig.firestoreDatabaseId)
  : getFirestore(app);

const OperationType = {
  CREATE: 'create',
  UPDATE: 'update',
  DELETE: 'delete',
  LIST: 'list',
  GET: 'get',
  WRITE: 'write',
};

function handleFirestoreError(error, operationType, path) {
  const user = auth.currentUser;
  const errInfo = {
    error: error instanceof Error ? error.message : String(error),
    operationType,
    path,
    authInfo: {
      userId: user ? user.uid : null,
      email: user ? user.email : null,
      emailVerified: user ? user.emailVerified : null,
      isAnonymous: user ? user.isAnonymous : null,
      tenantId: user ? user.tenantId : null,
      providerInfo:
        user && Array.isArray(user.providerData)
          ? user.providerData.map((p) => ({
              providerId: p.providerId || null,
              email: p.email || null,
            }))
          : [],
    },
  };
  console.error('Firestore Error: ', JSON.stringify(errInfo));
  throw new Error(JSON.stringify(errInfo));
}

async function testConnection() {
  try {
    await getDocFromServer(doc(db, 'test', 'connection'));
  } catch (error) {
    if (error instanceof Error && error.message.includes('the client is offline')) {
      console.error('Please check your Firebase configuration.');
    }
  }
}
testConnection();

const unsubMap = new Map();
let authListeners = new Set();

function serializeAuthUser(user) {
  if (!user) return null;
  return {
    uid: user.uid,
    email: user.email || '',
    displayName: user.displayName || (user.email ? user.email.split('@')[0] : 'Pengguna Budgetin Aja'),
    emailVerified: !!user.emailVerified,
  };
}

let initialAuthResolved = false;
let initialAuthPromiseResolvers = [];

onAuthStateChanged(auth, (user) => {
  initialAuthResolved = true;
  for (const r of initialAuthPromiseResolvers) {
    r(user);
  }
  initialAuthPromiseResolvers = [];
  const payload = JSON.stringify(serializeAuthUser(user));
  for (const cb of authListeners) {
    try {
      cb(payload);
    } catch (_) {}
  }
});

// Handle redirect sign-in result if popup fell back to redirect
getRedirectResult(auth).catch(() => null);

function waitForInitialAuth() {
  if (initialAuthResolved) return Promise.resolve(auth.currentUser);
  return new Promise((resolve) => {
    initialAuthPromiseResolvers.push(resolve);
    setTimeout(() => resolve(auth.currentUser), 1500);
  });
}

function docRefFromPath(path) {
  const parts = String(path).split('/').filter(Boolean);
  return doc(db, ...parts);
}

function colRefFromPath(path) {
  const parts = String(path).split('/').filter(Boolean);
  return collection(db, ...parts);
}

window.budgetinFirebase = {
  isConfigured() {
    return true;
  },

  async getCurrentUserJson() {
    const user = await waitForInitialAuth();
    return JSON.stringify(serializeAuthUser(user));
  },

  subscribeAuth(cb) {
    authListeners.add(cb);
    if (initialAuthResolved) {
      cb(JSON.stringify(serializeAuthUser(auth.currentUser)));
    }
    return () => authListeners.delete(cb);
  },

  async signInWithGoogleJson() {
    const provider = new GoogleAuthProvider();
    provider.setCustomParameters({ prompt: 'select_account' });
    try {
      const cred = await signInWithPopup(auth, provider);
      return JSON.stringify(serializeAuthUser(cred.user));
    } catch (err) {
      const code = err && err.code ? String(err.code) : '';
      if (code === 'auth/popup-blocked' || code === 'auth/operation-not-supported-in-this-environment') {
        await signInWithRedirect(auth, provider);
        return JSON.stringify(null);
      }
      throw new Error(err && err.message ? err.message : String(err));
    }
  },

  async signOut() {
    await fbSignOut(auth);
  },

  async checkIsAdmin() {
    const user = auth.currentUser;
    if (!user) return false;
    if (user.emailVerified && user.email === 'jeshuamatthewhsgl@gmail.com') {
      return true;
    }
    const path = `admins/${user.uid}`;
    try {
      const snap = await getDoc(doc(db, 'admins', user.uid));
      return snap.exists();
    } catch (_) {
      return false;
    }
  },

  async getDocumentJson(path) {
    try {
      const snap = await getDoc(docRefFromPath(path));
      if (!snap.exists()) return JSON.stringify(null);
      return JSON.stringify({ _docId: snap.id, ...snap.data() });
    } catch (error) {
      handleFirestoreError(error, OperationType.GET, path);
    }
  },

  async setDocumentJson(path, jsonPayload, merge = true) {
    try {
      const data = JSON.parse(jsonPayload);
      await setDoc(docRefFromPath(path), data, { merge: !!merge });
      return true;
    } catch (error) {
      handleFirestoreError(error, OperationType.WRITE, path);
    }
  },

  async updateDocumentJson(path, jsonPayload) {
    try {
      const data = JSON.parse(jsonPayload);
      await updateDoc(docRefFromPath(path), data);
      return true;
    } catch (error) {
      handleFirestoreError(error, OperationType.UPDATE, path);
    }
  },

  async deleteDocument(path) {
    try {
      await deleteDoc(docRefFromPath(path));
      return true;
    } catch (error) {
      handleFirestoreError(error, OperationType.DELETE, path);
    }
  },

  async queryCollectionJson(collectionPath, whereField, whereValue) {
    try {
      const colRef = colRefFromPath(collectionPath);
      const q =
        whereField && String(whereField).length > 0
          ? query(colRef, where(whereField, '==', whereValue))
          : colRef;
      const snap = await getDocs(q);
      const rows = [];
      snap.forEach((d) => rows.push({ _docId: d.id, ...d.data() }));
      return JSON.stringify(rows);
    } catch (error) {
      handleFirestoreError(error, OperationType.LIST, collectionPath);
    }
  },

  subscribeCollectionJson(key, collectionPath, whereField, whereValue, onData, onErr) {
    this.unsubscribe(key);
    try {
      const colRef = colRefFromPath(collectionPath);
      const q =
        whereField && String(whereField).length > 0
          ? query(colRef, where(whereField, '==', whereValue))
          : colRef;
      const unsub = onSnapshot(
        q,
        (snap) => {
          const rows = [];
          snap.forEach((d) => rows.push({ _docId: d.id, ...d.data() }));
          onData(JSON.stringify(rows));
        },
        (error) => {
          try {
            handleFirestoreError(error, OperationType.LIST, collectionPath);
          } catch (formatted) {
            if (onErr) onErr(String(formatted.message || formatted));
          }
        },
      );
      unsubMap.set(key, unsub);
    } catch (error) {
      handleFirestoreError(error, OperationType.LIST, collectionPath);
    }
  },

  subscribeDocumentJson(key, docPath, onData, onErr) {
    this.unsubscribe(key);
    try {
      const unsub = onSnapshot(
        docRefFromPath(docPath),
        (snap) => {
          onData(snap.exists() ? JSON.stringify({ _docId: snap.id, ...snap.data() }) : JSON.stringify(null));
        },
        (error) => {
          try {
            handleFirestoreError(error, OperationType.GET, docPath);
          } catch (formatted) {
            if (onErr) onErr(String(formatted.message || formatted));
          }
        },
      );
      unsubMap.set(key, unsub);
    } catch (error) {
      handleFirestoreError(error, OperationType.GET, docPath);
    }
  },

  unsubscribe(key) {
    const existing = unsubMap.get(key);
    if (existing) {
      try {
        existing();
      } catch (_) {}
      unsubMap.delete(key);
    }
  },
};
