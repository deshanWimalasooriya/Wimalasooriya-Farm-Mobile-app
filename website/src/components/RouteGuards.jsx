import { Navigate, useLocation } from 'react-router-dom';
import { ShieldAlert } from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { dashboardPathForRole } from '../utils/farmHelpers';

export function RequireRole({ allowed, children }) {
  const { firebaseUser, userProfile, roleType, loading, isFirebaseConfigured } = useAuth();
  const location = useLocation();

  if (!isFirebaseConfigured) {
    return (
      <div className="min-h-screen flex items-center justify-center p-6">
        <div className="gold-card rounded-2xl p-8 max-w-md text-center">
          <ShieldAlert className="w-10 h-10 text-[#E5B842] mx-auto mb-3" />
          <h2 className="text-lg font-bold">Firebase Not Configured</h2>
          <p className="text-sm text-slate-400 mt-2">
            Add your Firebase Web App keys to <code>website/.env</code> to enable protected
            portals.
          </p>
        </div>
      </div>
    );
  }

  if (loading) {
    return (
      <div className="min-h-screen flex items-center justify-center">
        <div className="w-10 h-10 rounded-full border-4 border-[#D4AF37] border-t-transparent animate-spin" />
      </div>
    );
  }

  if (!firebaseUser) {
    return <Navigate to="/auth" state={{ from: location.pathname }} replace />;
  }

  if (allowed.includes(roleType)) {
    return children;
  }

  // User signed in under a different role: redirect cleanly to their portal
  const target = dashboardPathForRole(userProfile?.role);
  if (target !== location.pathname) {
    return <Navigate to={target} replace />;
  }

  return <Navigate to="/" replace />;
}
