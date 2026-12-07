/**
 * Pure domain helpers mirroring Flutter `lib/models/farm_models.dart`
 * and `lib/models/equity_models.dart` 100% identically.
 */

export function parseDate(value) {
  if (!value) return null;
  if (typeof value?.toDate === 'function') return value.toDate();
  if (value instanceof Date) return value;
  if (typeof value === 'number') return new Date(value);
  if (typeof value === 'string') {
    const parsed = new Date(value);
    return Number.isNaN(parsed.getTime()) ? null : parsed;
  }
  return null;
}

export function formatDateTime(value) {
  const d = parseDate(value);
  if (!d) return '—';
  return d.toLocaleString('en-US', {
    month: 'short',
    day: 'numeric',
    year: 'numeric',
    hour: 'numeric',
    minute: '2-digit',
  });
}

export function formatDate(value) {
  const d = parseDate(value);
  if (!d) return '—';
  return d.toLocaleDateString('en-US', {
    month: 'short',
    day: 'numeric',
    year: 'numeric',
  });
}

export function formatLkr(amount, decimals = 2) {
  const num = Number(amount || 0);
  return `LKR ${num.toLocaleString('en-US', {
    minimumFractionDigits: decimals,
    maximumFractionDigits: decimals,
  })}`;
}

export function formatInt(val) {
  return Math.round(Number(val || 0)).toLocaleString('en-US');
}

export function calculateLoyaltyTier(lifetimeEggs) {
  const eggs = Number(lifetimeEggs || 0);
  if (eggs >= 15000) return 'Platinum';
  if (eggs >= 5000) return 'Gold';
  if (eggs >= 1000) return 'Silver';
  if (eggs >= 1) return 'Bronze';
  return 'None';
}

export function computeEggBagDelta(currentCarryOver, purchasedEggs) {
  const safeCarry = Math.max(0, Number(currentCarryOver || 0));
  const safePurchased = Math.max(0, Number(purchasedEggs || 0));
  const totalEligible = safeCarry + safePurchased;
  return {
    earnedBagEggs: Math.floor(totalEligible / 100),
    newCarryOver: totalEligible % 100,
  };
}

export const LOYALTY_TIERS = [
  {
    name: 'Bronze',
    subtitle: 'Valued Member',
    minEggs: 1,
    color: '#CD7F32',
    badgeBg: 'bg-amber-900/30 text-amber-300 border-amber-600/40',
  },
  {
    name: 'Silver',
    subtitle: 'Regular Buyer',
    minEggs: 1000,
    color: '#CBD5E1',
    badgeBg: 'bg-slate-700/40 text-slate-200 border-slate-400/40',
  },
  {
    name: 'Gold',
    subtitle: 'Trusted Partner',
    minEggs: 5000,
    color: '#E5B842',
    badgeBg: 'bg-yellow-900/30 text-yellow-300 border-yellow-500/40',
  },
  {
    name: 'Platinum',
    subtitle: 'Elite Farm VIP',
    minEggs: 15000,
    color: '#38BDF8',
    badgeBg: 'bg-sky-900/30 text-sky-300 border-sky-400/40',
  },
];

export function detectRoleType(roleStr) {
  const r = String(roleStr || '').toLowerCase();
  if (r.includes('admin') || r.includes('manager') || r.includes('owner')) {
    return 'admin';
  }
  if (r.includes('shareholder') || r.includes('investor')) {
    return 'shareholder';
  }
  if (r.includes('customer')) {
    return 'customer';
  }
  return 'guest';
}

export function dashboardPathForRole(roleStr) {
  const t = detectRoleType(roleStr);
  if (t === 'admin') return '/admin';
  if (t === 'shareholder') return '/shareholder';
  if (t === 'customer') return '/customer';
  return '/';
}

export function exportCsv(filename, headers, rows) {
  const escape = (val) => {
    const s = String(val ?? '');
    if (s.includes(',') || s.includes('"') || s.includes('\n')) {
      return `"${s.replace(/"/g, '""')}"`;
    }
    return s;
  };
  const csv = [headers.map(escape).join(','), ...rows.map((r) => r.map(escape).join(','))].join(
    '\n'
  );
  const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  document.body.removeChild(a);
  URL.revokeObjectURL(url);
}

export function mapFirestoreError(err) {
  const code = err?.code || '';
  if (code === 'permission-denied') {
    return 'Permission denied by Firestore rules. Verify your account role or sign in again.';
  }
  if (code === 'unavailable') {
    return 'Network unavailable. Please check your internet connection and retry.';
  }
  if (code === 'failed-precondition') {
    return 'A Firestore index or precondition is missing. Please retry or contact Admin.';
  }
  return err?.message?.replace(/^Firebase:\s*/i, '') || 'An unexpected error occurred.';
}

export function mapAuthError(err) {
  const code = err?.code || '';
  switch (code) {
    case 'auth/invalid-credential':
    case 'auth/user-not-found':
    case 'auth/wrong-password':
      return 'Invalid email or password. Please check your credentials and try again.';
    case 'auth/email-already-in-use':
      return 'An account with this email already exists. Try signing in instead.';
    case 'auth/weak-password':
      return 'Password is too weak. Use at least 6 characters.';
    case 'auth/invalid-email':
      return 'Please enter a valid email address.';
    case 'auth/too-many-requests':
      return 'Too many attempts. Please wait a few minutes and try again.';
    case 'auth/network-request-failed':
      return 'Network error while connecting to Firebase Auth. Check your internet connection.';
    case 'auth/user-disabled':
      return 'This account has been disabled. Contact Wimalasooriya Farms administration.';
    default:
      return err?.message?.replace(/^Firebase:\s*/i, '').replace(/\s*\(auth\/[^)]+\)\.?/i, '') ||
        'Authentication failed. Please try again.';
  }
}
