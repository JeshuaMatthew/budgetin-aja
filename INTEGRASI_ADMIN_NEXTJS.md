# Panduan Integrasi Fitur Admin Verifikasi Pembayaran ke Aplikasi Next.js

Dokumen ini menjelaskan langkah demi langkah cara membangun dan menghubungkan panel **Admin Verifikasi Pembayaran Budgetin Aja** ke aplikasi **Next.js** (App Router) agar terintegrasi langsung dengan aplikasi mobile/web Flutter **Budgetin Aja** melalui **Firebase Auth**, **Cloud Firestore**, dan **Vercel Blob**.

---

## Arsitektur Sinkronisasi

1. **Aplikasi Flutter (Pengguna)**
   * Pengguna login dengan Google (Firebase Auth), memilih paket (`MONTHLY` / `SEMESTER`), membayar via **QRIS** atau **Transfer DANA**, lalu mengunggah foto bukti transfer.
   * Jika Vercel Blob aktif, Flutter mengunggah gambar bukti ke endpoint Next.js (`/api/upload-proof`) atau Vercel Blob dan menyimpan URL `https://...` ke `paymentSubmissions/{docId}`.
   * Flutter berlangganan *real-time* (`onSnapshot`) pada dokumen `users/{uid}` dan `paymentSubmissions` miliknya sendiri.
2. **Aplikasi Next.js (Admin Terpisah)**
   * Admin login dengan akun Google yang terdaftar di `FIREBASE_ADMIN_EMAIL` (atau di koleksi Firestore `admins/{uid}`).
   * Halaman Admin membaca seluruh antrean `paymentSubmissions`, melihat gambar bukti transfer (`https://...` maupun `data:image/...`), lalu menekan **Setujui** atau **Tolak**.
   * Saat disetujui/ditolak, Next.js memperbarui `paymentSubmissions/{docId}`, `users/{uid}`, dan mencatat log ke `verificationLogs/{logId}` sesuai aturan `firestore.rules`.
   * Status Premium pengguna di aplikasi Flutter otomatis aktif secara *real-time* tanpa perlu login ulang.

---

## Langkah 1: Siapkan Package & Environment Variable di Next.js

Install dependency yang dibutuhkan di project Next.js:

```bash
npm install firebase @vercel/blob
```

Tambahkan environment variable berikut di `.env.local` (dan di Vercel Project Settings saat deploy):

```env
# Firebase Client SDK (gunakan project Firebase yang sama dengan Flutter)
NEXT_PUBLIC_FIREBASE_API_KEY=...
NEXT_PUBLIC_FIREBASE_AUTH_DOMAIN=...
NEXT_PUBLIC_FIREBASE_PROJECT_ID=...
NEXT_PUBLIC_FIREBASE_STORAGE_BUCKET=...
NEXT_PUBLIC_FIREBASE_MESSAGING_SENDER_ID=...
NEXT_PUBLIC_FIREBASE_APP_ID=...
NEXT_PUBLIC_FIREBASE_FIRESTORE_DATABASE_ID=

# Email Admin utama (sama dengan isBootstrappedAdmin di firestore.rules)
NEXT_PUBLIC_FIREBASE_ADMIN_EMAIL=admin@example.com

# Vercel Blob (server-side token, jangan diberi prefix NEXT_PUBLIC_)
BLOB_READ_WRITE_TOKEN=vercel_blob_rw_...
```

> **Catatan:** Jika aplikasi Flutter memakai database Firestore selain `(default)`, pastikan `NEXT_PUBLIC_FIREBASE_FIRESTORE_DATABASE_ID` diisi sama persis dengan `FIREBASE_FIRESTORE_DATABASE_ID` di `.env` Flutter.

---

## Langkah 2: Konfigurasi Firebase Client di Next.js

Buat file `lib/firebase.ts`:

```ts
import { initializeApp, getApps } from "firebase/app";
import { getAuth, GoogleAuthProvider } from "firebase/auth";
import { getFirestore } from "firebase/firestore";

const firebaseConfig = {
  apiKey: process.env.NEXT_PUBLIC_FIREBASE_API_KEY!,
  authDomain: process.env.NEXT_PUBLIC_FIREBASE_AUTH_DOMAIN!,
  projectId: process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID!,
  storageBucket: process.env.NEXT_PUBLIC_FIREBASE_STORAGE_BUCKET!,
  messagingSenderId: process.env.NEXT_PUBLIC_FIREBASE_MESSAGING_SENDER_ID!,
  appId: process.env.NEXT_PUBLIC_FIREBASE_APP_ID!,
};

const app = getApps().length ? getApps()[0] : initializeApp(firebaseConfig);
const auth = getAuth(app);

const databaseId = process.env.NEXT_PUBLIC_FIREBASE_FIRESTORE_DATABASE_ID?.trim();
const db = databaseId ? getFirestore(app, databaseId) : getFirestore(app);
const googleProvider = new GoogleAuthProvider();

export { app, auth, db, googleProvider };
```

---

## Langkah 3: Buat Endpoint Upload Vercel Blob (`/api/upload-proof`)

Di Flutter (`lib/services/storage/vercel_blob_service.dart`), jika `VERCEL_BLOB_UPLOAD_URL` diisi (misal `https://admin-kamu.vercel.app/api/upload-proof`), Flutter akan mengirim `POST` JSON berisi `{ fileName, mimeType, base64Data }` dan mengharapkan respons JSON `{ url }`.

Buat file `app/api/upload-proof/route.ts`:

```ts
import { NextResponse } from "next/server";
import { put } from "@vercel/blob";

const ALLOWED_MIME = new Set([
  "image/jpeg",
  "image/jpg",
  "image/png",
  "image/webp",
]);

export async function POST(req: Request) {
  try {
    const { fileName, mimeType, base64Data } = await req.json();

    if (!fileName || !mimeType || !base64Data) {
      return NextResponse.json(
        { error: "Payload tidak lengkap." },
        { status: 400 }
      );
    }

    if (!ALLOWED_MIME.has(String(mimeType).toLowerCase())) {
      return NextResponse.json(
        { error: "Format gambar harus JPG, PNG, atau WEBP." },
        { status: 400 }
      );
    }

    const buffer = Buffer.from(base64Data, "base64");
    // Batasi ukuran file (mis. maksimal 4 MB)
    if (buffer.byteLength === 0 || buffer.byteLength > 4 * 1024 * 1024) {
      return NextResponse.json(
        { error: "Ukuran gambar maksimal 4 MB." },
        { status: 400 }
      );
    }

    const safeName = String(fileName).replace(/[^a-zA-Z0-9._-]/g, "_");
    const blob = await put(
      `payment-proofs/${Date.now()}_${safeName}`,
      buffer,
      {
        access: "public",
        contentType: mimeType,
        addRandomSuffix: true,
      }
    );

    return NextResponse.json({ url: blob.url }, { status: 200 });
  } catch (err) {
    console.error("Upload proof error:", err);
    return NextResponse.json(
      { error: "Gagal mengunggah bukti pembayaran." },
      { status: 500 }
    );
  }
}
```

Setelah di-deploy ke Vercel, isi `VERCEL_BLOB_UPLOAD_URL=https://<domain-vercel-kamu>/api/upload-proof` pada `.env` aplikasi Flutter.

---

## Langkah 4: Cek Hak Akses Admin di Next.js

Sesuai `firestore.rules`, seorang user dianggap Admin jika:
1. `email_verified === true` dan `email === NEXT_PUBLIC_FIREBASE_ADMIN_EMAIL` (atau email yang tertulis di `isBootstrappedAdmin()` pada `firestore.rules`), **ATAU**
2. Dokumen `admins/{uid}` ada di Firestore.

Buat helper `lib/adminService.ts`:

```ts
import { doc, getDoc } from "firebase/firestore";
import { User } from "firebase/auth";
import { db } from "./firebase";

export async function checkIsAdmin(user: User | null): Promise<boolean> {
  if (!user) return false;

  const bootstrapEmail = process.env.NEXT_PUBLIC_FIREBASE_ADMIN_EMAIL?.trim();
  if (bootstrapEmail && user.emailVerified && user.email === bootstrapEmail) {
    return true;
  }

  const adminSnap = await getDoc(doc(db, "admins", user.uid));
  return adminSnap.exists();
}
```

---

## Langkah 5: Implementasi Approve, Reject, dan Tambah Admin

Pastikan field dan batas tipe data **persis** mengikuti `firestore.rules` dan `firebase-blueprint.json`, karena Firestore Rules memvalidasi setiap key yang diubah (`affectedKeys().hasOnly(...)`).

Tambahkan fungsi berikut ke `lib/adminService.ts`:

```ts
import {
  collection,
  doc,
  getDoc,
  onSnapshot,
  orderBy,
  query,
  setDoc,
  updateDoc,
} from "firebase/firestore";
import { db } from "./firebase";

export interface PaymentSubmission {
  docId: string;
  id: number;
  uid: string;
  userName: string;
  userEmail: string;
  planId: "MONTHLY" | "SEMESTER";
  planLabel: string;
  amount: number;
  paymentMethod: string;
  proofImageDataUrl: string; // Bisa berupa URL https:// (Vercel Blob) atau data:image/... (Base64)
  proofFileName: string;
  note?: string | null;
  status: "PENDING" | "APPROVED" | "REJECTED";
  rejectionReason?: string | null;
  submittedAt: string;
  reviewedAt?: string | null;
  reviewedBy?: string | null;
}

const PLAN_DURATION_DAYS: Record<string, number> = {
  MONTHLY: 30,
  SEMESTER: 180,
};

export function subscribeSubmissions(
  onData: (items: PaymentSubmission[]) => void,
  onError?: (err: Error) => void
) {
  const q = query(
    collection(db, "paymentSubmissions"),
    orderBy("submittedAt", "desc")
  );
  return onSnapshot(
    q,
    (snap) => {
      const items = snap.docs.map((d) => ({
        docId: d.id,
        ...(d.data() as Omit<PaymentSubmission, "docId">),
      }));
      onData(items);
    },
    (err) => onError?.(err)
  );
}

export async function approveSubmission(
  sub: PaymentSubmission,
  adminUid: string,
  adminLabel: string
) {
  const now = new Date();
  const nowIso = now.toISOString();
  const durationDays = PLAN_DURATION_DAYS[sub.planId] ?? 30;

  // 1. Update status pengajuan di paymentSubmissions
  await updateDoc(doc(db, "paymentSubmissions", sub.docId), {
    status: "APPROVED",
    rejectionReason: null,
    reviewedAt: nowIso,
    reviewedBy: adminLabel,
  });

  // 2. Hitung masa aktif Premium (perpanjang jika masih aktif)
  const userRef = doc(db, "users", sub.uid);
  const userSnap = await getDoc(userRef);
  const existingExpStr = userSnap.data()?.premiumExpiresAt as string | undefined;
  const existingExp = existingExpStr ? new Date(existingExpStr) : null;
  const baseDate =
    existingExp && existingExp.getTime() > now.getTime() ? existingExp : now;

  const nextExp = new Date(baseDate.getTime());
  nextExp.setDate(nextExp.getDate() + durationDays);

  // 3. Aktifkan tier PREMIUM di dokumen users/{uid}
  await updateDoc(userRef, {
    subscriptionTier: "PREMIUM",
    premiumExpiresAt: nextExp.toISOString(),
    rejectionReason: null,
    updatedAt: nowIso,
  });

  // 4. Catat audit log (immutable sesuai firestore.rules)
  const logId = Date.now();
  await setDoc(doc(db, "verificationLogs", `log_${logId}`), {
    id: logId,
    submissionId: sub.docId,
    uid: sub.uid,
    userName: sub.userName,
    action: "APPROVED",
    adminUid,
    adminLabel,
    reason: `Aktivasi ${sub.planLabel} (${sub.paymentMethod})`,
    createdAt: nowIso,
  });
}

export async function rejectSubmission(
  sub: PaymentSubmission,
  reason: string,
  adminUid: string,
  adminLabel: string
) {
  const nowIso = new Date().toISOString();
  const cleanReason =
    reason.trim() ||
    "Bukti pembayaran tidak jelas atau nominal tidak sesuai.";

  // 1. Update status pengajuan menjadi REJECTED
  await updateDoc(doc(db, "paymentSubmissions", sub.docId), {
    status: "REJECTED",
    rejectionReason: cleanReason,
    reviewedAt: nowIso,
    reviewedBy: adminLabel,
  });

  // 2. Update status user menjadi REJECTED agar tampil di aplikasi Flutter
  await updateDoc(doc(db, "users", sub.uid), {
    subscriptionTier: "REJECTED",
    rejectionReason: cleanReason,
    updatedAt: nowIso,
  });

  // 3. Catat audit log penolakan
  const logId = Date.now();
  await setDoc(doc(db, "verificationLogs", `log_${logId}`), {
    id: logId,
    submissionId: sub.docId,
    uid: sub.uid,
    userName: sub.userName,
    action: "REJECTED",
    adminUid,
    adminLabel,
    reason: cleanReason,
    createdAt: nowIso,
  });
}

export async function registerNewAdmin(
  uid: string,
  email: string,
  label: string
) {
  await setDoc(doc(db, "admins", uid.trim()), {
    uid: uid.trim(),
    email: email.trim(),
    label: label.trim() || "Tim Admin Budgetin Aja",
    createdAt: new Date().toISOString(),
  });
}
```

---

## Langkah 6: Contoh Halaman Admin di Next.js (`app/admin/page.tsx`)

```tsx
"use client";

import { useEffect, useState } from "react";
import { onAuthStateChanged, signInWithPopup, signOut, User } from "firebase/auth";
import { auth, googleProvider } from "@/lib/firebase";
import {
  approveSubmission,
  checkIsAdmin,
  PaymentSubmission,
  rejectSubmission,
  subscribeSubmissions,
} from "@/lib/adminService";

export default function AdminPage() {
  const [user, setUser] = useState<User | null>(null);
  const [isAdmin, setIsAdmin] = useState<boolean>(false);
  const [loading, setLoading] = useState<boolean>(true);
  const [submissions, setSubmissions] = useState<PaymentSubmission[]>([]);
  const [busyId, setBusyId] = useState<string | null>(null);

  useEffect(() => {
    return onAuthStateChanged(auth, async (fbUser) => {
      setUser(fbUser);
      if (fbUser) {
        const ok = await checkIsAdmin(fbUser);
        setIsAdmin(ok);
      } else {
        setIsAdmin(false);
      }
      setLoading(false);
    });
  }, []);

  useEffect(() => {
    if (!user || !isAdmin) return;
    return subscribeSubmissions(setSubmissions);
  }, [user, isAdmin]);

  if (loading) return <p className="p-8">Memuat...</p>;

  if (!user) {
    return (
      <main className="p-8">
        <h1 className="text-xl font-bold mb-4">Admin Verifikasi Budgetin Aja</h1>
        <button
          onClick={() => signInWithPopup(auth, googleProvider)}
          className="px-4 py-2 rounded-lg bg-blue-600 text-white font-semibold"
        >
          Masuk dengan Google Admin
        </button>
      </main>
    );
  }

  if (!isAdmin) {
    return (
      <main className="p-8 space-y-3">
        <h1 className="text-xl font-bold text-red-600">Akses Ditolak</h1>
        <p>Akun {user.email} (UID: {user.uid}) belum terdaftar sebagai admin.</p>
        <button onClick={() => signOut(auth)} className="underline">
          Keluar
        </button>
      </main>
    );
  }

  const pending = submissions.filter((s) => s.status === "PENDING");

  return (
    <main className="max-w-4xl mx-auto p-6 space-y-6">
      <header className="flex justify-between items-center">
        <div>
          <h1 className="text-2xl font-bold">Verifikasi Pembayaran</h1>
          <p className="text-sm text-gray-500">
            Admin: {user.email} · Antrean menunggu: {pending.length}
          </p>
        </div>
        <button onClick={() => signOut(auth)} className="text-sm underline">
          Keluar
        </button>
      </header>

      <section className="space-y-4">
        {submissions.map((sub) => (
          <div key={sub.docId} className="border rounded-xl p-4 space-y-3 bg-white">
            <div className="flex justify-between items-start">
              <div>
                <h2 className="font-bold">{sub.userName}</h2>
                <p className="text-sm text-gray-500">{sub.userEmail}</p>
                <p className="text-sm mt-1">
                  {sub.planLabel} · Rp{sub.amount.toLocaleString("id-ID")} · {sub.paymentMethod}
                </p>
                {sub.note && <p className="text-xs text-gray-600 mt-1">Catatan: {sub.note}</p>}
              </div>
              <span className="text-xs font-bold px-2.5 py-1 rounded-full bg-gray-100">
                {sub.status}
              </span>
            </div>

            {sub.proofImageDataUrl && (
              <img
                src={sub.proofImageDataUrl}
                alt={sub.proofFileName}
                className="max-h-64 rounded-lg border object-contain"
              />
            )}

            {sub.status === "PENDING" && (
              <div className="flex gap-2">
                <button
                  disabled={busyId === sub.docId}
                  onClick={async () => {
                    setBusyId(sub.docId);
                    try {
                      await approveSubmission(sub, user.uid, user.email || "Admin");
                    } finally {
                      setBusyId(null);
                    }
                  }}
                  className="px-4 py-2 rounded-lg bg-emerald-600 text-white text-sm font-semibold"
                >
                  Setujui & Aktifkan
                </button>
                <button
                  disabled={busyId === sub.docId}
                  onClick={async () => {
                    const reason = window.prompt("Alasan penolakan:");
                    if (reason === null) return;
                    setBusyId(sub.docId);
                    try {
                      await rejectSubmission(sub, reason, user.uid, user.email || "Admin");
                    } finally {
                      setBusyId(null);
                    }
                  }}
                  className="px-4 py-2 rounded-lg bg-rose-100 text-rose-700 text-sm font-semibold"
                >
                  Tolak
                </button>
              </div>
            )}
          </div>
        ))}
      </section>
    </main>
  );
}
```

---

## Langkah 7: Checklist Verifikasi Keamanan & Pengujian

1. **Authorized Domains di Firebase Auth**: Tambahkan domain Next.js kamu (misal `localhost` dan `<app>.vercel.app`) di *Firebase Console → Authentication → Settings → Authorized domains*.
2. **Email Admin di `firestore.rules`**: Cek baris `isBootstrappedAdmin()` di `firestore.rules` agar sesuai dengan email Google Admin yang dipakai di Next.js (atau daftarkan UID admin di koleksi `admins/{uid}`).
3. **Rule `paymentSubmissions.proofImageDataUrl`**: Karena Vercel Blob mengembalikan URL `https://...` (~90 karakter), nilainya otomatis lolos aturan `size() <= 500000` di `firestore.rules`.
4. **Tes End-to-End**:
   * Login Google di aplikasi Flutter → buka **Paket & Kuota** → pilih **QRIS** atau **Transfer DANA** (`089656000791`) → unggah bukti → kirim.
   * Buka halaman `/admin` di Next.js → cek bukti tampil → klik **Setujui & Aktifkan**.
   * Periksa aplikasi Flutter: status otomatis berubah menjadi **Premium**, kuota AI naik menjadi **50/hari**, dan Cloud Sync aktif.
