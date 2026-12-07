import { useEffect, useState } from 'react';
import { Link, NavLink, Outlet } from 'react-router-dom';
import {
  Bird,
  ChevronLeft,
  ChevronRight,
  DollarSign,
  Home,
  Inbox,
  LayoutDashboard,
  LogOut,
  Menu,
  MessageSquare,
  Settings,
  ShoppingCart,
  Store,
  TrendingUp,
  Truck,
  Users,
  X,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { subscribeCollection, subscribeDoc } from '../services/farmService';
import { formatInt, formatLkr } from '../utils/farmHelpers';

export default function AdminLayout() {
  const { userProfile, logout } = useAuth();
  const [collapsed, setCollapsed] = useState(false);
  const [mobileOpen, setMobileOpen] = useState(false);

  // Live top-bar KPIs & sidebar alert badges
  const [metrics, setMetrics] = useState(null);
  const [inventory, setInventory] = useState(null);
  const [orders, setOrders] = useState([]);
  const [claims, setClaims] = useState([]);
  const [pendingUsers, setPendingUsers] = useState([]);
  const [holders, setHolders] = useState([]);
  const [chats, setChats] = useState([]);
  const [inquiries, setInquiries] = useState([]);

  useEffect(() => {
    const unsubs = [
      subscribeDoc(['farm_metrics', 'current'], setMetrics),
      subscribeDoc(['farm_metrics', 'inventory'], setInventory),
      subscribeCollection('orders', setOrders),
      subscribeCollection('egg_bag_claims', setClaims),
      subscribeCollection('users', setPendingUsers),
      subscribeCollection('shareholders', setHolders),
      subscribeCollection('support_chats', setChats),
      subscribeCollection('web_inquiries', setInquiries, () => {}),
    ];
    return () => unsubs.forEach((u) => u());
  }, []);

  const liveEggs = Number(inventory?.totalEggs ?? metrics?.todayEggCount ?? 0);
  const activeHens = Number(metrics?.currentHenCount || 0);
  const pendingOrdersCount = orders.filter((o) => o.status === 'Pending').length;
  const pendingClaimsCount = claims.filter(
    (c) => String(c.status || 'pending').toLowerCase() === 'pending'
  ).length;
  const activeHolderUids = new Set(holders.filter((h) => h.status === 'active').map((h) => h.id));
  const pendingShareholderCount = pendingUsers.filter((u) => {
    const r = String(u.role || '').toLowerCase();
    const st = String(u.status || '').toLowerCase();
    return r === 'shareholder' && !activeHolderUids.has(u.id) && st !== 'rejected' && st !== 'active';
  }).length;
  const unreadChatsCount = chats.reduce((acc, c) => acc + Number(c.unreadByAdmin || 0), 0);
  const newInquiriesCount = inquiries.filter((i) => (i.status || 'new') === 'new').length;

  const navItems = [
    { to: '/admin', end: true, icon: LayoutDashboard, label: 'Overview' },
    { to: '/admin/flock', icon: Bird, label: 'Flock & Production' },
    { to: '/admin/finance', icon: DollarSign, label: 'Finance & Dividends' },
    {
      to: '/admin/orders',
      icon: ShoppingCart,
      label: 'Orders & Egg Bags',
      badge: pendingOrdersCount + pendingClaimsCount,
    },
    { to: '/admin/customers', icon: Store, label: 'Customers & Map' },
    { to: '/admin/fleet', icon: Truck, label: 'Fleet Logistics' },
    { to: '/admin/team', icon: Users, label: 'Team & ID Cards' },
    {
      to: '/admin/shareholders',
      icon: TrendingUp,
      label: 'Shareholders',
      badge: pendingShareholderCount,
    },
    { to: '/admin/chat', icon: MessageSquare, label: 'Support Chat', badge: unreadChatsCount },
    { to: '/admin/inquiries', icon: Inbox, label: 'Web Inquiries', badge: newInquiriesCount },
    { to: '/admin/settings', icon: Settings, label: 'Farm Settings' },
  ];

  const SidebarContent = (
    <div className="flex flex-col h-full bg-[#071B17] border-r border-[#D4AF37]/25">
      <div className="h-16 px-4 flex items-center justify-between border-b border-white/10">
        <Link to="/admin" className="flex items-center gap-2.5 overflow-hidden">
          <img
            src="/logo.png"
            alt="Logo"
            className="w-9 h-9 rounded-full border border-[#D4AF37] shrink-0 object-cover"
          />
          {!collapsed && (
            <div className="truncate">
              <div className="text-xs font-extrabold text-white truncate">Wimalasooriya</div>
              <div className="text-[10px] font-bold text-[#E5B842]">ADMIN COMMAND</div>
            </div>
          )}
        </Link>
        <button
          type="button"
          onClick={() => setCollapsed((c) => !c)}
          className="hidden lg:inline-flex p-1.5 rounded-lg text-slate-400 hover:text-white hover:bg-white/10"
        >
          {collapsed ? <ChevronRight className="w-4 h-4" /> : <ChevronLeft className="w-4 h-4" />}
        </button>
      </div>

      <nav className="flex-1 overflow-y-auto py-3 px-2.5 space-y-1">
        {navItems.map((item) => (
          <NavLink
            key={item.to}
            to={item.to}
            end={item.end}
            onClick={() => setMobileOpen(false)}
            className={({ isActive }) =>
              `flex items-center justify-between gap-2 px-3 py-2.5 rounded-xl text-xs font-semibold transition ${
                isActive
                  ? 'bg-gradient-to-r from-[#D4AF37] to-[#E5B842] text-[#071229] font-bold shadow'
                  : 'text-slate-300 hover:bg-white/5 hover:text-white'
              }`
            }
          >
            <span className="flex items-center gap-2.5 truncate">
              <item.icon className="w-4 h-4 shrink-0" />
              {!collapsed && <span className="truncate">{item.label}</span>}
            </span>
            {!collapsed && item.badge > 0 && (
              <span className="px-2 py-0.5 rounded-full text-[10px] font-extrabold bg-red-500 text-white">
                {item.badge}
              </span>
            )}
          </NavLink>
        ))}
      </nav>

      <div className="p-3 border-t border-white/10 space-y-2">
        <Link
          to="/"
          className="flex items-center gap-2.5 px-3 py-2 rounded-xl text-xs font-semibold text-slate-300 hover:bg-white/10"
        >
          <Home className="w-4 h-4 shrink-0" />
          {!collapsed && <span>Public Website</span>}
        </Link>
        <button
          type="button"
          onClick={logout}
          className="w-full flex items-center gap-2.5 px-3 py-2 rounded-xl text-xs font-semibold text-red-300 hover:bg-red-500/10"
        >
          <LogOut className="w-4 h-4 shrink-0" />
          {!collapsed && <span>Sign Out</span>}
        </button>
      </div>
    </div>
  );

  return (
    <div className="min-h-screen flex bg-[#071229]">
      {/* Desktop Sidebar */}
      <aside
        className={`hidden lg:block shrink-0 transition-all duration-200 no-print ${
          collapsed ? 'w-[72px]' : 'w-64'
        }`}
      >
        <div className="sticky top-0 h-screen">{SidebarContent}</div>
      </aside>

      {/* Mobile Drawer */}
      {mobileOpen && (
        <div className="fixed inset-0 z-50 lg:hidden flex no-print">
          <div className="w-64 h-full">{SidebarContent}</div>
          <div
            className="flex-1 bg-black/60"
            onClick={() => setMobileOpen(false)}
          />
          <button
            type="button"
            onClick={() => setMobileOpen(false)}
            className="absolute top-3 right-3 p-2 rounded-full bg-[#071229] text-white"
          >
            <X className="w-5 h-5" />
          </button>
        </div>
      )}

      {/* Main Content Area */}
      <div className="flex-1 min-w-0 flex flex-col">
        {/* Top KPI Bar */}
        <header className="sticky top-0 z-30 h-16 border-b border-white/10 bg-[#071229]/90 backdrop-blur-lg px-4 sm:px-6 flex items-center justify-between gap-4 no-print">
          <div className="flex items-center gap-3">
            <button
              type="button"
              onClick={() => setMobileOpen(true)}
              className="lg:hidden p-2 rounded-xl border border-white/15 text-slate-200"
            >
              <Menu className="w-5 h-5" />
            </button>
            <div className="hidden sm:flex items-center gap-3 text-xs">
              <span className="px-3 py-1 rounded-full bg-[#0B3D2E] border border-emerald-500/40 text-emerald-300 font-bold tabular-nums">
                Egg Stock: {formatInt(liveEggs)}
              </span>
              <span className="px-3 py-1 rounded-full bg-[#16264C] border border-[#D4AF37]/30 text-[#E5B842] font-bold tabular-nums">
                Flock: {formatInt(activeHens)} Hens
              </span>
              <span className="px-3 py-1 rounded-full bg-[#16264C] border border-white/15 text-slate-200 font-semibold tabular-nums">
                Rate: {formatLkr(metrics?.unitEggPrice || 40)}
              </span>
            </div>
          </div>

          <div className="flex items-center gap-3">
            <div className="text-right">
              <div className="text-xs font-bold text-white">{userProfile?.name || 'Admin'}</div>
              <div className="text-[10px] text-[#E5B842] font-semibold uppercase">
                {userProfile?.role || 'Administrator'}
              </div>
            </div>
          </div>
        </header>

        <main className="flex-1 p-4 sm:p-6 lg:p-8 max-w-7xl w-full mx-auto">
          <Outlet />
        </main>
      </div>
    </div>
  );
}
