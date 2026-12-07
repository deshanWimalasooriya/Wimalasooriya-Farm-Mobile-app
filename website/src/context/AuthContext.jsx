import { createContext, useContext, useEffect, useState } from 'react';
import {
  onAuthStateChanged,
  signInWithEmailAndPassword,
  createUserWithEmailAndPassword,
  sendPasswordResetEmail,
  signOut,
  updateProfile,
} from 'firebase/auth';
import { doc, onSnapshot, setDoc, serverTimestamp } from 'firebase/firestore';
import { auth, db, isFirebaseConfigured } from '../config/firebase';
import { detectRoleType } from '../utils/farmHelpers';

const AuthContext = createContext(null);

export function AuthProvider({ children }) {
  const [firebaseUser, setFirebaseUser] = useState(null);
  const [userProfile, setUserProfile] = useState(null);
  const [loading, setLoading] = useState(() => Boolean(isFirebaseConfigured && auth));
  const [profileError, setProfileError] = useState(null);

  useEffect(() => {
    if (!auth || !db || !isFirebaseConfigured) {
      setLoading(false);
      return undefined;
    }

    let unsubProfile = null;
    const unsubAuth = onAuthStateChanged(auth, (user) => {
      setFirebaseUser(user);
      setProfileError(null);

      if (unsubProfile) {
        unsubProfile();
        unsubProfile = null;
      }

      if (!user) {
        setUserProfile(null);
        setLoading(false);
        return;
      }

      const userRef = doc(db, 'users', user.uid);
      unsubProfile = onSnapshot(
        userRef,
        (snap) => {
          if (snap.exists()) {
            setUserProfile({ uid: snap.id, ...snap.data() });
          } else {
            setUserProfile({
              uid: user.uid,
              name: user.displayName || user.email?.split('@')[0] || 'User',
              email: user.email || '',
              role: '',
            });
          }
          setLoading(false);
        },
        (err) => {
          setProfileError(err.message);
          setLoading(false);
        }
      );
    });

    return () => {
      unsubAuth();
      if (unsubProfile) unsubProfile();
    };
  }, []);

  const signIn = async (email, password) => {
    if (!auth || !isFirebaseConfigured) {
      throw new Error('Firebase Web SDK is not configured. Add keys to website/.env first.');
    }
    const cred = await signInWithEmailAndPassword(auth, email.trim(), password);
    return cred.user;
  };

  const resetPassword = async (email) => {
    if (!auth || !isFirebaseConfigured) {
      throw new Error('Firebase Web SDK is not configured.');
    }
    await sendPasswordResetEmail(auth, email.trim());
  };

  /**
   * Self-registration matching exact Customer App (`role: 'Customer'`)
   * and Shareholder App (`role: 'shareholder'`, `status: 'pending'`) schemas.
   */
  const registerAccount = async ({
    accountType,
    name,
    email,
    password,
    phone,
    shopName,
    shopAddress,
    latitude,
    longitude,
    nic,
  }) => {
    if (!auth || !db || !isFirebaseConfigured) {
      throw new Error('Firebase Web SDK is not configured. Add keys to website/.env first.');
    }

    const cleanName = name.trim();
    const cleanEmail = email.trim().toLowerCase();
    const cleanPhone = phone.trim();

    const cred = await createUserWithEmailAndPassword(auth, cleanEmail, password);
    const uid = cred.user.uid;
    if (cleanName) {
      await updateProfile(cred.user, { displayName: cleanName });
    }

    if (accountType === 'customer') {
      await setDoc(doc(db, 'users', uid), {
        uid,
        name: cleanName,
        email: cleanEmail,
        phone: cleanPhone,
        role: 'customer',
        shopName: (shopName || '').trim(),
        shopAddress: (shopAddress || '').trim(),
        latitude: latitude !== undefined && latitude !== '' ? Number(latitude) : null,
        longitude: longitude !== undefined && longitude !== '' ? Number(longitude) : null,
        farmBranch: 'Main Farm — Kurunegala',
        hasChangedPassword: false,
        loyaltyPoints: 0,
        lifetimeEggsPurchased: 0,
        loyaltyTier: 'None',
        eggBagBalance: 0,
        eggBagCarryOver: 0,
        totalEggBagClaimed: 0,
        createdAt: serverTimestamp(),
      });
    } else {
      await setDoc(doc(db, 'users', uid), {
        uid,
        name: cleanName,
        email: cleanEmail,
        phone: cleanPhone,
        nic: (nic || '').trim(),
        role: 'shareholder',
        status: 'pending',
        farmBranch: 'Investor Relations',
        hasChangedPassword: false,
        loyaltyPoints: 0,
        lifetimeEggsPurchased: 0,
        loyaltyTier: 'None',
        eggBagBalance: 0,
        eggBagCarryOver: 0,
        totalEggBagClaimed: 0,
        createdAt: serverTimestamp(),
      });
    }

    return cred.user;
  };

  const logout = async () => {
    if (!auth) return;
    await signOut(auth);
  };

  const roleType = detectRoleType(userProfile?.role);

  return (
    <AuthContext.Provider
      value={{
        firebaseUser,
        userProfile,
        roleType,
        isAdmin: roleType === 'admin',
        isCustomer: roleType === 'customer',
        isShareholder: roleType === 'shareholder',
        loading,
        profileError,
        isFirebaseConfigured,
        signIn,
        registerAccount,
        resetPassword,
        logout,
      }}
    >
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth must be used within AuthProvider');
  return ctx;
}
