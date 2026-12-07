import { useEffect } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { ArrowLeft } from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import AuthForm from '../components/AuthForm';
import { dashboardPathForRole } from '../utils/farmHelpers';

export default function AuthPage() {
  const { firebaseUser, userProfile, roleType, loading } = useAuth();
  const navigate = useNavigate();

  useEffect(() => {
    if (!loading && firebaseUser && roleType !== 'guest') {
      navigate(dashboardPathForRole(userProfile?.role), { replace: true });
    }
  }, [firebaseUser, userProfile, roleType, loading, navigate]);

  return (
    <div className="min-h-screen flex flex-col justify-center items-center p-4">
      <div className="w-full max-w-md space-y-5">
        <Link
          to="/"
          className="inline-flex items-center gap-2 text-xs font-semibold text-slate-300 hover:text-[#E5B842]"
        >
          <ArrowLeft className="w-4 h-4" />
          Back to Wimalasooriya Farms Website
        </Link>

        <div className="gold-card rounded-3xl p-6 sm:p-8 shadow-2xl space-y-5">
          <div className="flex items-center gap-3">
            <img
              src="/logo.png"
              alt="Logo"
              className="w-11 h-11 rounded-full border-2 border-[#D4AF37] object-cover"
            />
            <div>
              <h1 className="text-xl font-extrabold text-white">Portal Access</h1>
              <p className="text-xs text-slate-400">
                Admin Command Center &bull; Commercial Shop &bull; Investor Portal
              </p>
            </div>
          </div>

          <AuthForm />
        </div>
      </div>
    </div>
  );
}
