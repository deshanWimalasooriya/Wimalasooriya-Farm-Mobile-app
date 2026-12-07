import { useId, useState } from 'react';
import { Store, TrendingUp, Lock, Mail, Phone, MapPin, User, CreditCard, Loader2 } from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { useToast } from '../context/ToastContext';
import { mapAuthError } from '../utils/farmHelpers';

export default function AuthForm({ initialMode = 'signin', onSuccess }) {
  const { signIn, registerAccount, resetPassword, isFirebaseConfigured } = useAuth();
  const { showSuccess, showError } = useToast();
  const uidPrefix = useId();

  const [mode, setMode] = useState(initialMode); // 'signin' | 'signup' | 'reset'
  const [accountType, setAccountType] = useState('customer'); // 'customer' | 'shareholder'
  const [submitting, setSubmitting] = useState(false);

  const [form, setForm] = useState({
    name: '',
    email: '',
    password: '',
    phone: '',
    shopName: '',
    shopAddress: '',
    latitude: '',
    longitude: '',
    nic: '',
  });

  const update = (k, v) => setForm((prev) => ({ ...prev, [k]: v }));

  const handleSubmit = async (e) => {
    e.preventDefault();
    if (!isFirebaseConfigured) {
      showError('Firebase Web SDK keys are missing in website/.env.');
      return;
    }

    setSubmitting(true);
    try {
      if (mode === 'reset') {
        await resetPassword(form.email);
        showSuccess('Password reset email sent. Check your inbox.');
        setMode('signin');
      } else if (mode === 'signin') {
        await signIn(form.email, form.password);
        showSuccess('Signed in successfully!');
        onSuccess?.();
      } else {
        if (form.password.length < 6) {
          throw new Error('Password must be at least 6 characters.');
        }
        await registerAccount({ accountType, ...form });
        showSuccess(
          accountType === 'shareholder'
            ? 'Investor account created! Pending Admin verification.'
            : 'Commercial shop account created! Welcome to Wimalasooriya Farms.'
        );
        onSuccess?.();
      }
    } catch (err) {
      showError(mapAuthError(err));
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div className="space-y-5">
      {mode !== 'reset' && (
        <div className="grid grid-cols-2 rounded-xl bg-[#071229] p-1 border border-white/10">
          <button
            type="button"
            onClick={() => setMode('signin')}
            className={`py-2 rounded-lg text-sm font-bold transition ${
              mode === 'signin'
                ? 'bg-[#D4AF37] text-[#071229]'
                : 'text-slate-300 hover:text-white'
            }`}
          >
            Sign In
          </button>
          <button
            type="button"
            onClick={() => setMode('signup')}
            className={`py-2 rounded-lg text-sm font-bold transition ${
              mode === 'signup'
                ? 'bg-[#D4AF37] text-[#071229]'
                : 'text-slate-300 hover:text-white'
            }`}
          >
            Create Account
          </button>
        </div>
      )}

      {mode === 'signup' && (
        <div>
          <p className="text-xs font-semibold uppercase tracking-wider text-slate-400 mb-2">
            Select Account Type
          </p>
          <div className="grid grid-cols-2 gap-3">
            <button
              type="button"
              onClick={() => setAccountType('customer')}
              className={`flex items-center gap-2.5 p-3 rounded-xl border text-left transition ${
                accountType === 'customer'
                  ? 'border-[#22C55E] bg-emerald-500/15 text-white'
                  : 'border-white/10 bg-[#071229]/60 text-slate-300 hover:border-white/25'
              }`}
            >
              <Store className="w-5 h-5 text-emerald-400 shrink-0" />
              <div>
                <div className="text-xs font-bold">Commercial Shop</div>
                <div className="text-[11px] text-slate-400">Wholesale Eggs &amp; Bag</div>
              </div>
            </button>
            <button
              type="button"
              onClick={() => setAccountType('shareholder')}
              className={`flex items-center gap-2.5 p-3 rounded-xl border text-left transition ${
                accountType === 'shareholder'
                  ? 'border-[#D4AF37] bg-[#D4AF37]/15 text-white'
                  : 'border-white/10 bg-[#071229]/60 text-slate-300 hover:border-white/25'
              }`}
            >
              <TrendingUp className="w-5 h-5 text-[#E5B842] shrink-0" />
              <div>
                <div className="text-xs font-bold">Shareholder</div>
                <div className="text-[11px] text-slate-400">Investor Portal</div>
              </div>
            </button>
          </div>
        </div>
      )}

      <form onSubmit={handleSubmit} className="space-y-3.5">
        {mode === 'signup' && (
          <>
            <div className="relative">
              <label htmlFor={`${uidPrefix}-name`} className="sr-only">
                Full Name
              </label>
              <User className="w-4 h-4 text-slate-400 absolute left-3.5 top-3.5" />
              <input
                id={`${uidPrefix}-name`}
                name="name"
                type="text"
                autoComplete="name"
                required
                placeholder="Full Name *"
                value={form.name}
                onChange={(e) => update('name', e.target.value)}
                className="w-full rounded-xl bg-[#071229] border border-white/15 pl-10 pr-4 py-2.5 text-sm text-white focus:border-[#D4AF37] outline-none"
              />
            </div>
            <div className="relative">
              <label htmlFor={`${uidPrefix}-phone`} className="sr-only">
                Phone Number
              </label>
              <Phone className="w-4 h-4 text-slate-400 absolute left-3.5 top-3.5" />
              <input
                id={`${uidPrefix}-phone`}
                name="phone"
                type="tel"
                autoComplete="tel"
                required
                placeholder="Phone Number *"
                value={form.phone}
                onChange={(e) => update('phone', e.target.value)}
                className="w-full rounded-xl bg-[#071229] border border-white/15 pl-10 pr-4 py-2.5 text-sm text-white focus:border-[#D4AF37] outline-none"
              />
            </div>

            {accountType === 'customer' ? (
              <>
                <div className="relative">
                  <label htmlFor={`${uidPrefix}-shopName`} className="sr-only">
                    Shop or Business Name
                  </label>
                  <Store className="w-4 h-4 text-slate-400 absolute left-3.5 top-3.5" />
                  <input
                    id={`${uidPrefix}-shopName`}
                    name="shopName"
                    type="text"
                    autoComplete="organization"
                    required
                    placeholder="Shop / Business Name *"
                    value={form.shopName}
                    onChange={(e) => update('shopName', e.target.value)}
                    className="w-full rounded-xl bg-[#071229] border border-white/15 pl-10 pr-4 py-2.5 text-sm text-white focus:border-[#D4AF37] outline-none"
                  />
                </div>
                <div className="relative">
                  <label htmlFor={`${uidPrefix}-shopAddress`} className="sr-only">
                    Delivery Address or Town
                  </label>
                  <MapPin className="w-4 h-4 text-slate-400 absolute left-3.5 top-3.5" />
                  <input
                    id={`${uidPrefix}-shopAddress`}
                    name="shopAddress"
                    type="text"
                    autoComplete="street-address"
                    required
                    placeholder="Delivery Address / Town *"
                    value={form.shopAddress}
                    onChange={(e) => update('shopAddress', e.target.value)}
                    className="w-full rounded-xl bg-[#071229] border border-white/15 pl-10 pr-4 py-2.5 text-sm text-white focus:border-[#D4AF37] outline-none"
                  />
                </div>
                <div className="grid grid-cols-2 gap-2">
                  <div>
                    <label htmlFor={`${uidPrefix}-lat`} className="sr-only">
                      Latitude
                    </label>
                    <input
                      id={`${uidPrefix}-lat`}
                      name="latitude"
                      type="number"
                      step="any"
                      placeholder="Latitude (optional)"
                      value={form.latitude}
                      onChange={(e) => update('latitude', e.target.value)}
                      className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white focus:border-[#D4AF37] outline-none"
                    />
                  </div>
                  <div>
                    <label htmlFor={`${uidPrefix}-lng`} className="sr-only">
                      Longitude
                    </label>
                    <input
                      id={`${uidPrefix}-lng`}
                      name="longitude"
                      type="number"
                      step="any"
                      placeholder="Longitude (optional)"
                      value={form.longitude}
                      onChange={(e) => update('longitude', e.target.value)}
                      className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white focus:border-[#D4AF37] outline-none"
                    />
                  </div>
                </div>
              </>
            ) : (
              <div className="relative">
                <label htmlFor={`${uidPrefix}-nic`} className="sr-only">
                  National ID Number
                </label>
                <CreditCard className="w-4 h-4 text-slate-400 absolute left-3.5 top-3.5" />
                <input
                  id={`${uidPrefix}-nic`}
                  name="nic"
                  type="text"
                  placeholder="NIC / National ID (optional)"
                  value={form.nic}
                  onChange={(e) => update('nic', e.target.value)}
                  className="w-full rounded-xl bg-[#071229] border border-white/15 pl-10 pr-4 py-2.5 text-sm text-white focus:border-[#D4AF37] outline-none"
                />
              </div>
            )}
          </>
        )}

        <div className="relative">
          <label htmlFor={`${uidPrefix}-email`} className="sr-only">
            Email Address
          </label>
          <Mail className="w-4 h-4 text-slate-400 absolute left-3.5 top-3.5" />
          <input
            id={`${uidPrefix}-email`}
            name="email"
            type="email"
            autoComplete="email"
            required
            placeholder="Email Address *"
            value={form.email}
            onChange={(e) => update('email', e.target.value)}
            className="w-full rounded-xl bg-[#071229] border border-white/15 pl-10 pr-4 py-2.5 text-sm text-white focus:border-[#D4AF37] outline-none"
          />
        </div>

        {mode !== 'reset' && (
          <div className="relative">
            <label htmlFor={`${uidPrefix}-password`} className="sr-only">
              Password
            </label>
            <Lock className="w-4 h-4 text-slate-400 absolute left-3.5 top-3.5" />
            <input
              id={`${uidPrefix}-password`}
              name="password"
              type="password"
              autoComplete={mode === 'signup' ? 'new-password' : 'current-password'}
              required
              minLength={6}
              placeholder="Password (min 6 chars) *"
              value={form.password}
              onChange={(e) => update('password', e.target.value)}
              className="w-full rounded-xl bg-[#071229] border border-white/15 pl-10 pr-4 py-2.5 text-sm text-white focus:border-[#D4AF37] outline-none"
            />
          </div>
        )}

        <button
          type="submit"
          disabled={submitting}
          className="w-full rounded-xl bg-gradient-to-r from-[#198754] to-[#0B3D2E] hover:from-[#22C55E] hover:to-[#198754] border border-[#D4AF37]/40 text-white font-bold py-2.5 text-sm flex items-center justify-center gap-2 transition disabled:opacity-60"
        >
          {submitting && <Loader2 className="w-4 h-4 animate-spin" />}
          {mode === 'signin'
            ? 'Sign In'
            : mode === 'reset'
              ? 'Send Password Reset Email'
              : accountType === 'shareholder'
                ? 'Submit Investor Registration'
                : 'Register Shop Account'}
        </button>

        <div className="flex items-center justify-between text-xs pt-1">
          {mode === 'signin' ? (
            <button
              type="button"
              onClick={() => setMode('reset')}
              className="text-[#E5B842] hover:underline"
            >
              Forgot Password?
            </button>
          ) : (
            <button
              type="button"
              onClick={() => setMode('signin')}
              className="text-[#E5B842] hover:underline"
            >
              Back to Sign In
            </button>
          )}
          {mode === 'signup' && accountType === 'shareholder' && (
            <span className="text-slate-400">Requires Admin approval</span>
          )}
        </div>
      </form>
    </div>
  );
}
