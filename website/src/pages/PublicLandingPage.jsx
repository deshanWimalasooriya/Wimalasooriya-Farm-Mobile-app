import { useEffect, useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import {
  ArrowRight,
  Award,
  CheckCircle2,
  Download,
  Egg,
  ExternalLink,
  LayoutDashboard,
  LogOut,
  Mail,
  MapPin,
  Menu,
  Phone,
  ShieldCheck,
  Smartphone,
  Sparkles,
  Store,
  TrendingUp,
  Truck,
  X,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { useToast } from '../context/ToastContext';
import { Modal } from '../components/CommonUI';
import AuthForm from '../components/AuthForm';
import { subscribeDoc, submitWebInquiry } from '../services/farmService';
import {
  LOYALTY_TIERS,
  dashboardPathForRole,
  formatLkr,
} from '../utils/farmHelpers';

export default function PublicLandingPage() {
  const { firebaseUser, userProfile, roleType, logout } = useAuth();
  const { showSuccess, showError } = useToast();
  const navigate = useNavigate();

  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  const [authModalMode, setAuthModalMode] = useState(null); // null | 'signin' | 'signup'
  const [farmSettings, setFarmSettings] = useState(null);
  const [submittingInquiry, setSubmittingInquiry] = useState(false);

  const [inquiry, setInquiry] = useState({
    inquiryType: 'Wholesale Supply',
    name: '',
    phone: '',
    email: '',
    city: '',
    message: '',
  });

  useEffect(() => {
    const unsub = subscribeDoc(
      ['farm_settings', 'main_settings'],
      (data) => setFarmSettings(data),
      () => {}
    );
    return () => unsub();
  }, []);

  const companyName = farmSettings?.companyName || 'Wimalasooriya Farms (Pvt) Ltd';
  const contactPhone = farmSettings?.contactNumber || '+94 77 123 4567';
  const farmAddress = farmSettings?.address || 'Kurunegala, Sri Lanka';
  const unitEggPrice = Number(farmSettings?.unitEggPrice || 40);

  const customerApkUrl =
    farmSettings?.customerUpdateUrl ||
    farmSettings?.updateUrl ||
    'https://github.com/Deshan2002-11/Wimalasooriya-Farm-Customerx-app/releases/latest';
  const shareholderApkUrl =
    farmSettings?.shareholderUpdateUrl ||
    'https://github.com/Deshan2002-11/Wimalasooriya-Farm-Shareholder-s-app/releases/latest';

  const handleInquirySubmit = async (e) => {
    e.preventDefault();
    setSubmittingInquiry(true);
    try {
      await submitWebInquiry(inquiry);
      showSuccess('Inquiry sent! Our Kurunegala operations team will contact you shortly.');
      setInquiry({
        inquiryType: 'Wholesale Supply',
        name: '',
        phone: '',
        email: '',
        city: '',
        message: '',
      });
    } catch (err) {
      showError(err?.message || 'Unable to submit inquiry right now.');
    } finally {
      setSubmittingInquiry(false);
    }
  };

  const dashTarget = dashboardPathForRole(userProfile?.role);
  const roleBadgeLabel =
    roleType === 'admin'
      ? 'Admin'
      : roleType === 'shareholder'
        ? 'Shareholder'
        : roleType === 'customer'
          ? 'Commercial Shop'
          : 'Member';

  const sanitizedWaPhone = contactPhone.replace(/[^0-9]/g, '');

  return (
    <div className="min-h-screen flex flex-col">
      {/* Sticky Glassmorphic Navbar */}
      <header className="sticky top-0 z-40 border-b border-[#D4AF37]/20 bg-[#071229]/85 backdrop-blur-lg">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-18 flex items-center justify-between gap-4">
          <a href="#top" className="flex items-center gap-3 shrink-0">
            <img
              src="/logo.png"
              alt="Wimalasooriya Farms"
              className="w-10 h-10 rounded-full object-cover border-2 border-[#D4AF37]"
            />
            <div>
              <div className="text-sm sm:text-base font-extrabold tracking-tight text-white">
                Wimalasooriya Farms
              </div>
              <div className="text-[11px] font-medium text-[#E5B842]">
                Kurunegala &bull; Fresh Eggs &amp; Equity
              </div>
            </div>
          </a>

          <nav className="hidden lg:flex items-center gap-6 text-sm font-medium text-slate-300">
            <a href="#about" className="hover:text-[#E5B842] transition">
              About
            </a>
            <a href="#wholesale" className="hover:text-[#E5B842] transition">
              Wholesale Supply
            </a>
            <a href="#shareholders" className="hover:text-[#E5B842] transition">
              Shareholders
            </a>
            <a href="#apps" className="hover:text-[#E5B842] transition">
              Mobile Apps
            </a>
            <a href="#contact" className="hover:text-[#E5B842] transition">
              Contact
            </a>
          </nav>

          <div className="hidden md:flex items-center gap-3">
            {firebaseUser ? (
              <>
                <span className="px-3 py-1 rounded-full text-xs font-bold bg-[#0B3D2E] text-emerald-300 border border-emerald-500/40">
                  {userProfile?.name?.split(' ')[0] || 'Account'} &bull; {roleBadgeLabel}
                </span>
                <button
                  type="button"
                  onClick={() => navigate(dashTarget)}
                  className="inline-flex items-center gap-1.5 rounded-xl bg-gradient-to-r from-[#D4AF37] to-[#E5B842] text-[#071229] font-bold text-xs px-4 py-2.5 shadow-lg hover:brightness-105 transition"
                >
                  <LayoutDashboard className="w-4 h-4" />
                  Open Dashboard
                </button>
                <button
                  type="button"
                  onClick={logout}
                  className="inline-flex items-center gap-1 rounded-xl border border-white/15 px-3 py-2 text-xs font-semibold text-slate-300 hover:text-white hover:bg-white/10 transition"
                >
                  <LogOut className="w-3.5 h-3.5" />
                  Sign Out
                </button>
              </>
            ) : (
              <>
                <button
                  type="button"
                  onClick={() => setAuthModalMode('signin')}
                  className="rounded-xl border border-[#D4AF37]/40 px-4 py-2 text-xs font-bold text-[#E5B842] hover:bg-[#D4AF37]/10 transition"
                >
                  Sign In
                </button>
                <button
                  type="button"
                  onClick={() => setAuthModalMode('signup')}
                  className="rounded-xl bg-gradient-to-r from-[#198754] to-[#0B3D2E] border border-[#D4AF37]/40 px-4 py-2 text-xs font-bold text-white hover:brightness-110 transition"
                >
                  Create Account
                </button>
              </>
            )}
          </div>

          <button
            type="button"
            onClick={() => setMobileMenuOpen((v) => !v)}
            className="lg:hidden p-2 rounded-xl border border-white/15 text-slate-200"
          >
            {mobileMenuOpen ? <X className="w-5 h-5" /> : <Menu className="w-5 h-5" />}
          </button>
        </div>

        {mobileMenuOpen && (
          <div className="lg:hidden border-t border-white/10 bg-[#071229] px-4 py-4 space-y-3">
            <div className="grid grid-cols-2 gap-2 text-sm text-slate-300">
              <a href="#about" onClick={() => setMobileMenuOpen(false)} className="py-1.5">
                About
              </a>
              <a href="#wholesale" onClick={() => setMobileMenuOpen(false)} className="py-1.5">
                Wholesale Supply
              </a>
              <a href="#shareholders" onClick={() => setMobileMenuOpen(false)} className="py-1.5">
                Shareholders
              </a>
              <a href="#apps" onClick={() => setMobileMenuOpen(false)} className="py-1.5">
                Mobile Apps
              </a>
              <a href="#contact" onClick={() => setMobileMenuOpen(false)} className="py-1.5">
                Contact
              </a>
              <Link to="/auth" className="py-1.5 text-[#E5B842] font-semibold">
                Portal Login
              </Link>
            </div>
            <div className="pt-2 border-t border-white/10 flex gap-2">
              {firebaseUser ? (
                <>
                  <button
                    type="button"
                    onClick={() => navigate(dashTarget)}
                    className="flex-1 rounded-xl bg-[#D4AF37] text-[#071229] font-bold py-2.5 text-xs"
                  >
                    Open Dashboard ({roleBadgeLabel})
                  </button>
                  <button
                    type="button"
                    onClick={logout}
                    className="rounded-xl border border-white/15 px-3 py-2.5 text-xs text-slate-200"
                  >
                    Sign Out
                  </button>
                </>
              ) : (
                <>
                  <button
                    type="button"
                    onClick={() => {
                      setMobileMenuOpen(false);
                      setAuthModalMode('signin');
                    }}
                    className="flex-1 rounded-xl border border-[#D4AF37]/40 py-2.5 text-xs font-bold text-[#E5B842]"
                  >
                    Sign In
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      setMobileMenuOpen(false);
                      setAuthModalMode('signup');
                    }}
                    className="flex-1 rounded-xl bg-[#198754] py-2.5 text-xs font-bold text-white"
                  >
                    Create Account
                  </button>
                </>
              )}
            </div>
          </div>
        )}
      </header>

      {/* Hero Section */}
      <section id="top" className="relative overflow-hidden py-16 sm:py-24 px-4 sm:px-6 lg:px-8">
        <div className="absolute -top-24 -left-24 w-96 h-96 bg-[#198754]/20 rounded-full blur-3xl pointer-events-none" />
        <div className="absolute -bottom-24 -right-24 w-96 h-96 bg-[#D4AF37]/15 rounded-full blur-3xl pointer-events-none" />

        <div className="max-w-7xl mx-auto grid lg:grid-cols-12 gap-10 items-center relative">
          <div className="lg:col-span-7 space-y-6">
            <div className="inline-flex items-center gap-2 px-3.5 py-1.5 rounded-full bg-[#0B3D2E]/80 border border-[#D4AF37]/40 text-xs font-bold text-[#E5B842]">
              <Sparkles className="w-3.5 h-3.5" />
              Kurunegala&apos;s Digitally Audited Layer Poultry Enterprise
            </div>

            <h1 className="text-4xl sm:text-5xl lg:text-6xl font-extrabold tracking-tight leading-[1.1] text-white">
              Farm-Fresh Wholesale Eggs &amp;{' '}
              <span className="text-transparent bg-clip-text bg-gradient-to-r from-[#E5B842] via-[#D4AF37] to-emerald-400">
                Transparent Equity
              </span>
            </h1>

            <p className="text-base sm:text-lg text-slate-300 max-w-2xl leading-relaxed">
              {companyName} supplies supermarkets, bakeries, hotels, and retail shops across Sri
              Lanka with same-day graded eggs—backed by real-time Firebase order tracking,
              automated Egg Bag rewards, and audited investor dividend governance.
            </p>

            <div className="flex flex-wrap gap-3 pt-2">
              <button
                type="button"
                onClick={() =>
                  firebaseUser
                    ? navigate(dashTarget)
                    : setAuthModalMode('signup')
                }
                className="inline-flex items-center gap-2 rounded-xl bg-gradient-to-r from-[#D4AF37] to-[#E5B842] text-[#071229] font-extrabold px-6 py-3.5 text-sm shadow-xl hover:brightness-105 transition"
              >
                {firebaseUser ? 'Go to My Portal' : 'Order Wholesale Eggs'}
                <ArrowRight className="w-4 h-4" />
              </button>
              {!firebaseUser && (
                <button
                  type="button"
                  onClick={() => setAuthModalMode('signup')}
                  className="inline-flex items-center gap-2 rounded-xl bg-[#0B3D2E] hover:bg-[#198754] border border-emerald-400/30 text-white font-bold px-6 py-3.5 text-sm transition"
                >
                  Create Account
                </button>
              )}
              <a
                href="#apps"
                className="inline-flex items-center gap-2 rounded-xl border border-white/20 hover:border-[#D4AF37]/60 px-5 py-3.5 text-sm font-semibold text-slate-200 transition"
              >
                <Download className="w-4 h-4 text-[#E5B842]" />
                Download Android Apps
              </a>
            </div>
          </div>

          <div className="lg:col-span-5">
            <div className="gold-card rounded-3xl p-6 sm:p-8 space-y-6 shadow-2xl">
              <div className="flex items-center justify-between border-b border-white/10 pb-4">
                <div className="flex items-center gap-3">
                  <img
                    src="/logo.png"
                    alt="Crest"
                    className="w-12 h-12 rounded-2xl border border-[#D4AF37]/50 object-cover"
                  />
                  <div>
                    <div className="text-xs uppercase tracking-wider text-slate-400 font-semibold">
                      Live Wholesale Benchmark
                    </div>
                    <div className="text-xl font-extrabold text-[#E5B842] tabular-nums">
                      {formatLkr(unitEggPrice)} / Egg
                    </div>
                  </div>
                </div>
                <span className="px-2.5 py-1 rounded-full bg-emerald-500/15 border border-emerald-500/40 text-emerald-300 text-[11px] font-bold">
                  LIVE SYNC
                </span>
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div className="rounded-2xl bg-[#071229]/80 border border-white/10 p-4">
                  <Egg className="w-5 h-5 text-[#E5B842] mb-2" />
                  <div className="text-lg font-bold text-white">100 + 1 Free</div>
                  <div className="text-xs text-slate-400">My Egg Bag Bonus</div>
                </div>
                <div className="rounded-2xl bg-[#071229]/80 border border-white/10 p-4">
                  <Truck className="w-5 h-5 text-emerald-400 mb-2" />
                  <div className="text-lg font-bold text-white">GPS Dispatched</div>
                  <div className="text-xs text-slate-400">Route-Tracked Fleet</div>
                </div>
                <div className="rounded-2xl bg-[#071229]/80 border border-white/10 p-4">
                  <Award className="w-5 h-5 text-sky-400 mb-2" />
                  <div className="text-lg font-bold text-white">4 VIP Tiers</div>
                  <div className="text-xs text-slate-400">Bronze to Platinum</div>
                </div>
                <div className="rounded-2xl bg-[#071229]/80 border border-white/10 p-4">
                  <TrendingUp className="w-5 h-5 text-[#E5B842] mb-2" />
                  <div className="text-lg font-bold text-white">Rs. 5,000 Min</div>
                  <div className="text-xs text-slate-400">Dividend Payout Policy</div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* About & Biosecurity */}
      <section id="about" className="py-16 px-4 sm:px-6 lg:px-8 border-t border-white/10 bg-[#0B1B3D]/40">
        <div className="max-w-7xl mx-auto">
          <div className="max-w-2xl mb-10">
            <span className="text-xs font-bold uppercase tracking-widest text-[#E5B842]">
              Biosecurity &amp; Excellence
            </span>
            <h2 className="text-3xl font-extrabold text-white mt-2">
              Modern Poultry Operations Built on Digital Transparency
            </h2>
          </div>

          <div className="grid md:grid-cols-3 gap-6">
            {[
              {
                icon: ShieldCheck,
                title: 'Strict Biosecurity Standards',
                desc: 'Controlled layer sheds, scheduled veterinary care, feed quality logs, and daily flock health monitoring in Kurunegala.',
              },
              {
                icon: Egg,
                title: 'Same-Day Harvest Grading',
                desc: 'Every morning collection is logged, inspected for breakage or home usage, and synced straight to live wholesale inventory.',
              },
              {
                icon: LayoutDashboard,
                title: '3-App Cloud Synchronization',
                desc: 'Admin, Commercial Shop, and Shareholder portals stay 100% synchronized with atomic Firestore ledger rules.',
              },
            ].map((item) => (
              <div key={item.title} className="gold-card gold-card-hover rounded-2xl p-6">
                <div className="w-11 h-11 rounded-xl bg-emerald-500/15 border border-emerald-500/30 flex items-center justify-center text-emerald-400 mb-4">
                  <item.icon className="w-5 h-5" />
                </div>
                <h3 className="text-lg font-bold text-white">{item.title}</h3>
                <p className="text-sm text-slate-300 mt-2 leading-relaxed">{item.desc}</p>
              </div>
            ))}
          </div>
        </div>
      </section>

      {/* Commercial Wholesale Supply & Loyalty Program */}
      <section id="wholesale" className="py-16 px-4 sm:px-6 lg:px-8 border-t border-white/10">
        <div className="max-w-7xl mx-auto">
          <div className="flex flex-col lg:flex-row lg:items-end justify-between gap-6 mb-10">
            <div className="max-w-2xl">
              <span className="text-xs font-bold uppercase tracking-widest text-emerald-400">
                B2B Wholesale &amp; Rewards
              </span>
              <h2 className="text-3xl font-extrabold text-white mt-2">
                Commercial Egg Supply &amp; My Egg Bag Loyalty
              </h2>
              <p className="text-sm text-slate-300 mt-2">
                Built for supermarkets, bakeries, hotels, and retail shops (minimum order: 50 eggs).
                Every <strong>100 delivered eggs</strong> earns <strong>1 free Egg Bag egg</strong>{' '}
                with automatic remainder carry-over.
              </p>
            </div>
            <button
              type="button"
              onClick={() => (firebaseUser ? navigate('/customer') : setAuthModalMode('signup'))}
              className="inline-flex items-center gap-2 rounded-xl bg-[#198754] hover:bg-[#22C55E] text-white font-bold px-5 py-3 text-sm self-start"
            >
              <Store className="w-4 h-4" />
              Register Commercial Shop
            </button>
          </div>

          <div className="grid sm:grid-cols-2 lg:grid-cols-4 gap-5">
            {LOYALTY_TIERS.map((tier) => (
              <div key={tier.name} className="gold-card gold-card-hover rounded-2xl p-6">
                <div className="flex items-center justify-between mb-4">
                  <span
                    className="w-4 h-4 rounded-full shadow"
                    style={{ backgroundColor: tier.color }}
                  />
                  <span className={`px-2.5 py-0.5 rounded-full text-[11px] font-bold border ${tier.badgeBg}`}>
                    {tier.minEggs.toLocaleString()}+ Eggs
                  </span>
                </div>
                <h3 className="text-xl font-extrabold text-white">{tier.name}</h3>
                <p className="text-xs font-semibold text-[#E5B842] mt-0.5">{tier.subtitle}</p>
                <p className="text-xs text-slate-400 mt-3 leading-relaxed">
                  Lifetime delivered eggs automatically promote your shop badge and accumulate free
                  My Egg Bag credits.
                </p>
              </div>
            ))}
          </div>
        </div>
      </section>

      {/* Shareholder & Investor Overview */}
      <section
        id="shareholders"
        className="py-16 px-4 sm:px-6 lg:px-8 border-t border-white/10 bg-gradient-to-b from-[#0B3D2E]/30 to-transparent"
      >
        <div className="max-w-7xl mx-auto grid lg:grid-cols-12 gap-8 items-center">
          <div className="lg:col-span-6 space-y-4">
            <span className="text-xs font-bold uppercase tracking-widest text-[#E5B842]">
              Private Equity Governance
            </span>
            <h2 className="text-3xl font-extrabold text-white">
              Structured Shareholder Oversight &amp; Dividend Cycles
            </h2>
            <p className="text-sm sm:text-base text-slate-300 leading-relaxed">
              Investors can self-register on the web or Android Shareholder App. Once approved by
              Admin, your live portfolio unlocks audited monthly profit logs, dividend cycle
              allocations, and buy-more or exit share requests.
            </p>
            <ul className="space-y-2.5 text-sm text-slate-200 pt-2">
              {[
                'Confirmed monthly & quarterly profit distribution logs',
                'Proportional share-based dividend allocations with full audit history',
                'Rs. 5,000 minimum dividend payout settlement policy (automatic roll-over below threshold)',
                'Direct real-time Support Chat with Farm Management',
              ].map((pt) => (
                <li key={pt} className="flex items-start gap-2.5">
                  <CheckCircle2 className="w-4 h-4 text-emerald-400 shrink-0 mt-0.5" />
                  <span>{pt}</span>
                </li>
              ))}
            </ul>
            <div className="pt-2">
              <button
                type="button"
                onClick={() =>
                  firebaseUser ? navigate('/shareholder') : setAuthModalMode('signup')
                }
                className="inline-flex items-center gap-2 rounded-xl border border-[#D4AF37]/60 text-[#E5B842] hover:bg-[#D4AF37]/10 font-bold px-5 py-3 text-sm transition"
              >
                <TrendingUp className="w-4 h-4" />
                Open Shareholder Portal
              </button>
            </div>
          </div>

          <div className="lg:col-span-6 grid sm:grid-cols-2 gap-4">
            <div className="gold-card rounded-2xl p-6">
              <div className="text-xs uppercase text-slate-400 font-semibold">
                Investor Onboarding
              </div>
              <div className="text-2xl font-extrabold text-white mt-2">Admin Verified</div>
              <p className="text-xs text-slate-400 mt-2">
                New investors enter a real-time verification gate until Admin approves and creates
                their shareholder cap-table record.
              </p>
            </div>
            <div className="gold-card rounded-2xl p-6">
              <div className="text-xs uppercase text-slate-400 font-semibold">
                Payout Threshold
              </div>
              <div className="text-2xl font-extrabold text-[#E5B842] mt-2">LKR 5,000.00</div>
              <p className="text-xs text-slate-400 mt-2">
                Balances below LKR 5,000 safely accumulate across periods until eligible for bank
                settlement.
              </p>
            </div>
          </div>
        </div>
      </section>

      {/* Live Official Android Apps Download Center */}
      <section id="apps" className="py-16 px-4 sm:px-6 lg:px-8 border-t border-white/10">
        <div className="max-w-7xl mx-auto">
          <div className="text-center max-w-2xl mx-auto mb-10">
            <span className="text-xs font-bold uppercase tracking-widest text-emerald-400">
              Live Release Sync
            </span>
            <h2 className="text-3xl font-extrabold text-white mt-2">
              Official Android Applications
            </h2>
            <p className="text-sm text-slate-300 mt-2">
              Download the latest verified APK builds synced directly with{' '}
              <code className="text-[#E5B842]">farm_settings/main_settings</code>.
            </p>
          </div>

          <div className="grid md:grid-cols-2 gap-6 max-w-4xl mx-auto">
            <div className="gold-card gold-card-hover rounded-2xl p-6 flex flex-col justify-between">
              <div>
                <div className="flex items-center justify-between mb-4">
                  <div className="w-11 h-11 rounded-xl bg-emerald-500/15 border border-emerald-500/30 flex items-center justify-center text-emerald-400">
                    <Smartphone className="w-5 h-5" />
                  </div>
                  <span className="px-3 py-1 rounded-full text-xs font-bold bg-[#071229] border border-[#D4AF37]/40 text-[#E5B842]">
                    {farmSettings?.latestCustomerVersion
                      ? `v${farmSettings.latestCustomerVersion}`
                      : 'Latest Release'}
                  </span>
                </div>
                <h3 className="text-xl font-bold text-white">Customer Shop App</h3>
                <p className="text-sm text-slate-300 mt-2">
                  Place wholesale egg orders, track delivery vans, collect loyalty badges, and
                  redeem My Egg Bag rewards on Android.
                </p>
              </div>
              <a
                href={customerApkUrl}
                target="_blank"
                rel="noreferrer"
                className="mt-6 inline-flex items-center justify-center gap-2 rounded-xl bg-[#198754] hover:bg-[#22C55E] text-white font-bold py-3 px-4 text-sm transition"
              >
                <Download className="w-4 h-4" />
                Download Customer APK
                <ExternalLink className="w-3.5 h-3.5" />
              </a>
            </div>

            <div className="gold-card gold-card-hover rounded-2xl p-6 flex flex-col justify-between">
              <div>
                <div className="flex items-center justify-between mb-4">
                  <div className="w-11 h-11 rounded-xl bg-[#D4AF37]/15 border border-[#D4AF37]/30 flex items-center justify-center text-[#E5B842]">
                    <TrendingUp className="w-5 h-5" />
                  </div>
                  <span className="px-3 py-1 rounded-full text-xs font-bold bg-[#071229] border border-[#D4AF37]/40 text-[#E5B842]">
                    {farmSettings?.latestShareholderVersion
                      ? `v${farmSettings.latestShareholderVersion}`
                      : 'Latest Release'}
                  </span>
                </div>
                <h3 className="text-xl font-bold text-white">Shareholder Investor App</h3>
                <p className="text-sm text-slate-300 mt-2">
                  Monitor farm performance metrics, ownership equity, monthly profit logs, dividend
                  payouts, and investor support chat.
                </p>
              </div>
              <a
                href={shareholderApkUrl}
                target="_blank"
                rel="noreferrer"
                className="mt-6 inline-flex items-center justify-center gap-2 rounded-xl bg-[#D4AF37] hover:bg-[#E5B842] text-[#071229] font-extrabold py-3 px-4 text-sm transition"
              >
                <Download className="w-4 h-4" />
                Download Shareholder APK
                <ExternalLink className="w-3.5 h-3.5" />
              </a>
            </div>
          </div>
        </div>
      </section>

      {/* Wholesale & Investor Inquiry Form + Contact Footer */}
      <section id="contact" className="py-16 px-4 sm:px-6 lg:px-8 border-t border-white/10 bg-[#0B1B3D]/50">
        <div className="max-w-7xl mx-auto grid lg:grid-cols-12 gap-10">
          <div className="lg:col-span-5 space-y-5">
            <span className="text-xs font-bold uppercase tracking-widest text-[#E5B842]">
              Get In Touch
            </span>
            <h2 className="text-3xl font-extrabold text-white">
              Wholesale &amp; Investor Inquiry Desk
            </h2>
            <p className="text-sm text-slate-300 leading-relaxed">
              Send your wholesale supply requirements or shareholder inquiry directly to the
              Wimalasooriya Farms Admin Command Center.
            </p>

            <div className="space-y-3 pt-2 text-sm">
              <div className="flex items-center gap-3 text-slate-200">
                <MapPin className="w-4 h-4 text-[#E5B842]" />
                <span>{farmAddress}</span>
              </div>
              <div className="flex items-center gap-3 text-slate-200">
                <Phone className="w-4 h-4 text-emerald-400" />
                <span>{contactPhone}</span>
              </div>
              <div className="flex items-center gap-3 text-slate-200">
                <Mail className="w-4 h-4 text-sky-400" />
                <span>Direct Firestore Inquiry Sync</span>
              </div>
            </div>

            <div className="flex flex-wrap gap-3 pt-2">
              <a
                href={`tel:${contactPhone}`}
                className="inline-flex items-center gap-2 rounded-xl bg-[#198754] hover:bg-[#22C55E] text-white font-bold px-4 py-2.5 text-xs transition"
              >
                <Phone className="w-4 h-4" />
                Call Farm Desk
              </a>
              {sanitizedWaPhone && (
                <a
                  href={`https://wa.me/${sanitizedWaPhone}`}
                  target="_blank"
                  rel="noreferrer"
                  className="inline-flex items-center gap-2 rounded-xl border border-emerald-500/40 text-emerald-300 hover:bg-emerald-500/10 font-bold px-4 py-2.5 text-xs transition"
                >
                  WhatsApp Direct
                </a>
              )}
            </div>
          </div>

          <div className="lg:col-span-7">
            <form onSubmit={handleInquirySubmit} className="gold-card rounded-2xl p-6 sm:p-8 space-y-4">
              <div className="grid sm:grid-cols-2 gap-4">
                <div>
                  <label htmlFor="inquiry-type" className="block text-xs font-semibold text-slate-300 mb-1.5">
                    Inquiry Type *
                  </label>
                  <select
                    id="inquiry-type"
                    name="inquiryType"
                    value={inquiry.inquiryType}
                    onChange={(e) => setInquiry({ ...inquiry, inquiryType: e.target.value })}
                    className="w-full rounded-xl bg-[#071229] border border-white/15 px-3.5 py-2.5 text-sm text-white focus:border-[#D4AF37] outline-none"
                  >
                    <option value="Wholesale Supply">Wholesale Supply</option>
                    <option value="Shareholder Interest">Shareholder Interest</option>
                    <option value="General">General</option>
                  </select>
                </div>
                <div>
                  <label htmlFor="inquiry-name" className="block text-xs font-semibold text-slate-300 mb-1.5">
                    Name / Shop Name *
                  </label>
                  <input
                    id="inquiry-name"
                    name="name"
                    type="text"
                    autoComplete="name"
                    required
                    value={inquiry.name}
                    onChange={(e) => setInquiry({ ...inquiry, name: e.target.value })}
                    placeholder="e.g. Perera Supermart"
                    className="w-full rounded-xl bg-[#071229] border border-white/15 px-3.5 py-2.5 text-sm text-white focus:border-[#D4AF37] outline-none"
                  />
                </div>
                <div>
                  <label htmlFor="inquiry-phone" className="block text-xs font-semibold text-slate-300 mb-1.5">
                    Phone Number *
                  </label>
                  <input
                    id="inquiry-phone"
                    name="phone"
                    type="tel"
                    autoComplete="tel"
                    required
                    value={inquiry.phone}
                    onChange={(e) => setInquiry({ ...inquiry, phone: e.target.value })}
                    placeholder="+94 77 ..."
                    className="w-full rounded-xl bg-[#071229] border border-white/15 px-3.5 py-2.5 text-sm text-white focus:border-[#D4AF37] outline-none"
                  />
                </div>
                <div>
                  <label htmlFor="inquiry-email" className="block text-xs font-semibold text-slate-300 mb-1.5">
                    Email Address
                  </label>
                  <input
                    id="inquiry-email"
                    name="email"
                    type="email"
                    autoComplete="email"
                    value={inquiry.email}
                    onChange={(e) => setInquiry({ ...inquiry, email: e.target.value })}
                    placeholder="shop@example.com"
                    className="w-full rounded-xl bg-[#071229] border border-white/15 px-3.5 py-2.5 text-sm text-white focus:border-[#D4AF37] outline-none"
                  />
                </div>
              </div>

              <div>
                <label htmlFor="inquiry-city" className="block text-xs font-semibold text-slate-300 mb-1.5">
                  City / Delivery Town
                </label>
                <input
                  id="inquiry-city"
                  name="city"
                  type="text"
                  autoComplete="address-level2"
                  value={inquiry.city}
                  onChange={(e) => setInquiry({ ...inquiry, city: e.target.value })}
                  placeholder="Kurunegala / Kandy / Colombo"
                  className="w-full rounded-xl bg-[#071229] border border-white/15 px-3.5 py-2.5 text-sm text-white focus:border-[#D4AF37] outline-none"
                />
              </div>

              <div>
                <label htmlFor="inquiry-message" className="block text-xs font-semibold text-slate-300 mb-1.5">
                  Message *
                </label>
                <textarea
                  id="inquiry-message"
                  name="message"
                  rows={3}
                  required
                  value={inquiry.message}
                  onChange={(e) => setInquiry({ ...inquiry, message: e.target.value })}
                  placeholder="Weekly tray estimate, delivery schedule, or investment inquiry..."
                  className="w-full rounded-xl bg-[#071229] border border-white/15 px-3.5 py-2.5 text-sm text-white focus:border-[#D4AF37] outline-none"
                />
              </div>

              <button
                type="submit"
                disabled={submittingInquiry}
                className="w-full rounded-xl bg-gradient-to-r from-[#D4AF37] to-[#E5B842] text-[#071229] font-extrabold py-3 text-sm hover:brightness-105 transition disabled:opacity-60"
              >
                {submittingInquiry ? 'Submitting Inquiry...' : 'Submit Inquiry'}
              </button>
            </form>
          </div>
        </div>
      </section>

      <footer className="border-t border-white/10 py-6 px-4 text-center text-xs text-slate-400">
        &copy; {new Date().getFullYear()} {companyName} &bull; Powered by Firebase &amp; React
      </footer>

      <Modal
        open={Boolean(authModalMode)}
        onClose={() => setAuthModalMode(null)}
        title="Wimalasooriya Farms Portal Access"
        subtitle="Sign in or register a Commercial Shop / Shareholder account"
      >
        <AuthForm
          initialMode={authModalMode || 'signin'}
          onSuccess={() => setAuthModalMode(null)}
        />
      </Modal>
    </div>
  );
}
