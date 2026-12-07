import { useEffect, useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import {
  Activity,
  Bird,
  DollarSign,
  Egg,
  Gift,
  Inbox,
  MessageSquare,
  ShoppingCart,
  UserCheck,
} from 'lucide-react';
import {
  Bar,
  BarChart,
  CartesianGrid,
  Legend,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from 'recharts';
import { StatCard, StatusBadge } from '../../components/CommonUI';
import { subscribeCollection, subscribeDoc } from '../../services/farmService';
import { formatDateTime, formatInt, formatLkr, parseDate } from '../../utils/farmHelpers';

export default function AdminOverviewPage() {
  const [metrics, setMetrics] = useState(null);
  const [inventory, setInventory] = useState(null);
  const [ledger, setLedger] = useState([]);
  const [eggLogs, setEggLogs] = useState([]);
  const [orders, setOrders] = useState([]);
  const [claims, setClaims] = useState([]);
  const [users, setUsers] = useState([]);
  const [holders, setHolders] = useState([]);
  const [chats, setChats] = useState([]);
  const [inquiries, setInquiries] = useState([]);
  const [activities, setActivities] = useState([]);

  useEffect(() => {
    const unsubs = [
      subscribeDoc(['farm_metrics', 'current'], setMetrics),
      subscribeDoc(['farm_metrics', 'inventory'], setInventory),
      subscribeCollection('financial_ledger', setLedger),
      subscribeCollection('egg_logs', setEggLogs),
      subscribeCollection('orders', setOrders),
      subscribeCollection('egg_bag_claims', setClaims),
      subscribeCollection('users', setUsers),
      subscribeCollection('shareholders', setHolders),
      subscribeCollection('support_chats', setChats),
      subscribeCollection('web_inquiries', setInquiries, () => {}),
      subscribeCollection('activity_logs', (list) => {
        list.sort(
          (a, b) =>
            (parseDate(b.createdAt)?.getTime() || 0) -
            (parseDate(a.createdAt)?.getTime() || 0)
        );
        setActivities(list.slice(0, 10));
      }),
    ];
    return () => unsubs.forEach((u) => u());
  }, []);

  const liveEggs = Number(inventory?.totalEggs ?? metrics?.todayEggCount ?? 0);
  const activeHens = Number(metrics?.currentHenCount || 0);

  const todaySales = useMemo(() => {
    const now = new Date();
    return ledger.reduce((sum, tx) => {
      const d = parseDate(tx.timestamp);
      if (
        d &&
        tx.type === 'income' &&
        d.getFullYear() === now.getFullYear() &&
        d.getMonth() === now.getMonth() &&
        d.getDate() === now.getDate()
      ) {
        return sum + Number(tx.amount || 0);
      }
      return sum;
    }, 0);
  }, [ledger]);

  const pendingOrders = orders.filter((o) => o.status === 'Pending').length;
  const pendingClaims = claims.filter(
    (c) => String(c.status || 'pending').toLowerCase() === 'pending'
  ).length;
  const activeHolderUids = new Set(holders.filter((h) => h.status === 'active').map((h) => h.id));
  const pendingShareholders = users.filter((u) => {
    const r = String(u.role || '').toLowerCase();
    const st = String(u.status || '').toLowerCase();
    return r === 'shareholder' && !activeHolderUids.has(u.id) && st !== 'rejected' && st !== 'active';
  }).length;
  const unreadChats = chats.reduce((acc, c) => acc + Number(c.unreadByAdmin || 0), 0);
  const newInquiries = inquiries.filter((i) => (i.status || 'new') === 'new').length;

  // 7-day chart buckets
  const chartData = useMemo(() => {
    const days = [];
    const now = new Date();
    for (let i = 6; i >= 0; i -= 1) {
      const d = new Date(now.getFullYear(), now.getMonth(), now.getDate() - i);
      const key = d.toISOString().slice(0, 10);
      days.push({
        key,
        label: d.toLocaleDateString('en-US', { month: 'short', day: 'numeric' }),
        produced: 0,
        sold: 0,
        income: 0,
        expense: 0,
      });
    }
    const map = Object.fromEntries(days.map((d) => [d.key, d]));
    eggLogs.forEach((e) => {
      const dt = parseDate(e.timestamp);
      if (!dt) return;
      const b = map[dt.toISOString().slice(0, 10)];
      if (!b) return;
      b.produced += Number(e.producedCount || 0);
      b.sold += Number(e.soldCount || 0);
    });
    ledger.forEach((tx) => {
      const dt = parseDate(tx.timestamp);
      if (!dt) return;
      const b = map[dt.toISOString().slice(0, 10)];
      if (!b) return;
      if (tx.type === 'income') b.income += Number(tx.amount || 0);
      if (tx.type === 'expense') b.expense += Number(tx.amount || 0);
    });
    return days;
  }, [eggLogs, ledger]);

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-extrabold text-white">Executive Command Center</h1>
          <p className="text-sm text-slate-400">
            Real-time telemetry across Wimalasooriya Farms operations, orders &amp; equity.
          </p>
        </div>
      </div>

      {/* 8 Live KPI Cards */}
      <div className="grid sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard
          icon={Egg}
          label="Live Egg Stock"
          value={formatInt(liveEggs)}
          sub={`Rate: ${formatLkr(metrics?.unitEggPrice || 40)} / egg`}
          accent="gold"
        />
        <StatCard
          icon={Bird}
          label="Active Flock"
          value={`${formatInt(activeHens)} Hens`}
          sub={`Feed Stock: ${formatInt(metrics?.feedPacketStock || 0)} pkts`}
          accent="emerald"
        />
        <StatCard
          icon={DollarSign}
          label="Today's Revenue"
          value={formatLkr(todaySales, 0)}
          sub="Synced from financial_ledger"
          accent="emerald"
        />
        <StatCard
          icon={ShoppingCart}
          label="Pending Orders"
          value={pendingOrders}
          sub={<Link to="/admin/orders" className="text-[#E5B842] hover:underline">Manage Orders &rarr;</Link>}
          accent={pendingOrders > 0 ? 'gold' : 'sky'}
        />
        <StatCard
          icon={Gift}
          label="Egg Bag Claims"
          value={pendingClaims}
          sub={<Link to="/admin/orders" className="text-emerald-400 hover:underline">Fulfill Claims &rarr;</Link>}
          accent="emerald"
        />
        <StatCard
          icon={UserCheck}
          label="Pending Shareholders"
          value={pendingShareholders}
          sub={<Link to="/admin/shareholders" className="text-[#E5B842] hover:underline">Review Approvals &rarr;</Link>}
          accent={pendingShareholders > 0 ? 'gold' : 'sky'}
        />
        <StatCard
          icon={MessageSquare}
          label="Unread Support Chats"
          value={unreadChats}
          sub={<Link to="/admin/chat" className="text-sky-400 hover:underline">Open Inbox &rarr;</Link>}
          accent="sky"
        />
        <StatCard
          icon={Inbox}
          label="New Web Inquiries"
          value={newInquiries}
          sub={<Link to="/admin/inquiries" className="text-emerald-400 hover:underline">View Inquiries &rarr;</Link>}
          accent={newInquiries > 0 ? 'gold' : 'sky'}
        />
      </div>

      {/* Charts Row */}
      <div className="grid lg:grid-cols-2 gap-6">
        <div className="gold-card rounded-2xl p-5">
          <h2 className="text-base font-bold text-white mb-4">
            7-Day Egg Production vs. Sales
          </h2>
          <div className="h-64">
            <ResponsiveContainer width="100%" height="100%">
              <BarChart data={chartData}>
                <CartesianGrid strokeDasharray="3 3" stroke="rgba(255,255,255,0.08)" />
                <XAxis dataKey="label" stroke="#94A3B8" fontSize={11} />
                <YAxis stroke="#94A3B8" fontSize={11} />
                <Tooltip
                  contentStyle={{
                    backgroundColor: '#0B1B3D',
                    border: '1px solid rgba(212,175,55,0.4)',
                    borderRadius: '12px',
                  }}
                />
                <Legend wrapperStyle={{ fontSize: '12px' }} />
                <Bar dataKey="produced" name="Collected" fill="#22C55E" radius={[4, 4, 0, 0]} />
                <Bar dataKey="sold" name="Sold" fill="#E5B842" radius={[4, 4, 0, 0]} />
              </BarChart>
            </ResponsiveContainer>
          </div>
        </div>

        <div className="gold-card rounded-2xl p-5">
          <h2 className="text-base font-bold text-white mb-4">
            7-Day Income vs. Expenses (LKR)
          </h2>
          <div className="h-64">
            <ResponsiveContainer width="100%" height="100%">
              <BarChart data={chartData}>
                <CartesianGrid strokeDasharray="3 3" stroke="rgba(255,255,255,0.08)" />
                <XAxis dataKey="label" stroke="#94A3B8" fontSize={11} />
                <YAxis stroke="#94A3B8" fontSize={11} />
                <Tooltip
                  contentStyle={{
                    backgroundColor: '#0B1B3D',
                    border: '1px solid rgba(212,175,55,0.4)',
                    borderRadius: '12px',
                  }}
                />
                <Legend wrapperStyle={{ fontSize: '12px' }} />
                <Bar dataKey="income" name="Income" fill="#10B981" radius={[4, 4, 0, 0]} />
                <Bar dataKey="expense" name="Expenses" fill="#EF4444" radius={[4, 4, 0, 0]} />
              </BarChart>
            </ResponsiveContainer>
          </div>
        </div>
      </div>

      {/* Recent Activity Logs */}
      <div className="gold-card rounded-2xl p-6 space-y-4">
        <div className="flex items-center gap-2">
          <Activity className="w-5 h-5 text-[#E5B842]" />
          <h2 className="text-base font-bold text-white">Recent Audit Activity Logs</h2>
        </div>
        {activities.length === 0 ? (
          <p className="text-xs text-slate-400">No audit entries logged yet.</p>
        ) : (
          <div className="divide-y divide-white/10">
            {activities.map((a) => (
              <div key={a.id} className="py-3 flex flex-wrap items-center justify-between gap-2 text-xs">
                <div>
                  <span className="font-bold text-white">{a.title}</span>
                  <span className="text-slate-400"> — {a.description}</span>
                </div>
                <div className="flex items-center gap-2.5">
                  <StatusBadge status={a.category} />
                  <span className="text-slate-400">{formatDateTime(a.createdAt)}</span>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
}
