import { useEffect, useMemo, useState } from 'react';
import { Bird, Egg, MinusCircle, PlusCircle } from 'lucide-react';
import {
  Area,
  AreaChart,
  CartesianGrid,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from 'recharts';
import { StatCard, StatusBadge } from '../../components/CommonUI';
import { useAuth } from '../../context/AuthContext';
import { useToast } from '../../context/ToastContext';
import {
  recordEggReduction,
  recordEggYield,
  recordFlockChange,
  subscribeCollection,
  subscribeDoc,
} from '../../services/farmService';
import { formatDateTime, formatInt, mapFirestoreError, parseDate } from '../../utils/farmHelpers';

export default function AdminFlockPage() {
  const { userProfile } = useAuth();
  const { showSuccess, showError } = useToast();

  const [metrics, setMetrics] = useState(null);
  const [inventory, setInventory] = useState(null);
  const [flockLedger, setFlockLedger] = useState([]);
  const [eggLogs, setEggLogs] = useState([]);

  const [henAction, setHenAction] = useState('add');
  const [henCount, setHenCount] = useState(50);
  const [henReason, setHenReason] = useState('New Batch');
  const [yieldCount, setYieldCount] = useState(500);
  const [redType, setRedType] = useState('breakage');
  const [redCount, setRedCount] = useState(10);
  const [redNotes, setRedNotes] = useState('');
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    const unsubs = [
      subscribeDoc(['farm_metrics', 'current'], setMetrics),
      subscribeDoc(['farm_metrics', 'inventory'], setInventory),
      subscribeCollection('flock_ledger', (list) => {
        list.sort(
          (a, b) =>
            (parseDate(b.timestamp)?.getTime() || 0) -
            (parseDate(a.timestamp)?.getTime() || 0)
        );
        setFlockLedger(list);
      }),
      subscribeCollection('egg_logs', (list) => {
        list.sort(
          (a, b) =>
            (parseDate(b.timestamp)?.getTime() || 0) -
            (parseDate(a.timestamp)?.getTime() || 0)
        );
        setEggLogs(list);
      }),
    ];
    return () => unsubs.forEach((u) => u());
  }, []);

  const currentHens = Number(metrics?.currentHenCount || 0);
  const totalEggs = Number(inventory?.totalEggs ?? metrics?.todayEggCount ?? 0);

  // Reconstruct Flock Size Over Time series cleanly
  const flockSeries = useMemo(() => {
    const asc = [...flockLedger].reverse();
    let running = currentHens;
    // Walk backward from currentHens if needed, or reconstruct chronological snapshots
    const deltas = asc.map((e) => (e.action === 'add' ? Number(e.count || 0) : -Number(e.count || 0)));
    const totalDelta = deltas.reduce((a, b) => a + b, 0);
    running = Math.max(0, currentHens - totalDelta);
    return asc.map((e, idx) => {
      running = Math.max(0, running + deltas[idx]);
      return {
        label: parseDate(e.timestamp)?.toLocaleDateString('en-US', { month: 'short', day: 'numeric' }) || `#${idx + 1}`,
        hens: running,
      };
    });
  }, [flockLedger, currentHens]);

  const handleFlockSubmit = async (e) => {
    e.preventDefault();
    setBusy(true);
    try {
      await recordFlockChange({
        action: henAction,
        count: henCount,
        reason: henReason,
        loggedBy: userProfile?.name || 'Admin Web',
      });
      showSuccess(`Recorded flock change: ${henAction === 'add' ? '+' : '-'}${henCount} hens`);
    } catch (err) {
      showError(mapFirestoreError(err));
    } finally {
      setBusy(false);
    }
  };

  const handleYieldSubmit = async (e) => {
    e.preventDefault();
    setBusy(true);
    try {
      await recordEggYield({
        producedCount: yieldCount,
        loggedBy: userProfile?.name || 'Admin Web',
      });
      showSuccess(`Recorded +${formatInt(yieldCount)} eggs collected!`);
    } catch (err) {
      showError(mapFirestoreError(err));
    } finally {
      setBusy(false);
    }
  };

  const handleReductionSubmit = async (e) => {
    e.preventDefault();
    setBusy(true);
    try {
      await recordEggReduction({
        type: redType,
        count: redCount,
        notes: redNotes,
        loggedBy: userProfile?.name || 'Admin Web',
      });
      showSuccess(`Logged ${redCount} eggs (${redType})`);
      setRedNotes('');
    } catch (err) {
      showError(mapFirestoreError(err));
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-extrabold text-white">Flock &amp; Production Management</h1>
        <p className="text-sm text-slate-400">
          Manage layer batches, mortality, daily egg yields, home usage, and breakage deductions.
        </p>
      </div>

      <div className="grid sm:grid-cols-3 gap-4">
        <StatCard
          icon={Bird}
          label="Active Flock Count"
          value={`${formatInt(currentHens)} Hens`}
          sub="farm_metrics/current"
          accent="emerald"
        />
        <StatCard
          icon={Egg}
          label="Live Egg Stock"
          value={formatInt(totalEggs)}
          sub="farm_metrics/inventory"
          accent="gold"
        />
        <StatCard
          icon={PlusCircle}
          label="Feed Packet Stock"
          value={`${formatInt(metrics?.feedPacketStock || 0)} Pkts`}
          sub="Auto-updated on Feed entries"
          accent="sky"
        />
      </div>

      {/* Flock Size Chart */}
      <div className="gold-card rounded-2xl p-6">
        <h2 className="text-base font-bold text-white mb-4">Flock Size Over Time</h2>
        <div className="h-60">
          <ResponsiveContainer width="100%" height="100%">
            <AreaChart data={flockSeries.length ? flockSeries : [{ label: 'Current', hens: currentHens }]}>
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
              <Area
                type="monotone"
                dataKey="hens"
                stroke="#22C55E"
                fill="rgba(34, 197, 94, 0.2)"
                strokeWidth={2.5}
              />
            </AreaChart>
          </ResponsiveContainer>
        </div>
      </div>

      {/* Action Forms */}
      <div className="grid lg:grid-cols-3 gap-6">
        <form onSubmit={handleFlockSubmit} className="gold-card rounded-2xl p-5 space-y-3.5">
          <h3 className="text-sm font-bold text-white flex items-center gap-2">
            <Bird className="w-4 h-4 text-emerald-400" />
            Update Flock Batch / Mortality
          </h3>
          <label htmlFor="flock-hen-action" className="sr-only">
            Flock Action
          </label>
          <select
            id="flock-hen-action"
            name="henAction"
            value={henAction}
            onChange={(e) => {
              const val = e.target.value;
              setHenAction(val);
              setHenReason(val === 'add' ? 'New Batch' : 'Natural Death');
            }}
            className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
          >
            <option value="add">Add Hens (+)</option>
            <option value="remove">Deduct Hens (-)</option>
          </select>
          <label htmlFor="flock-hen-count" className="sr-only">
            Hen Count
          </label>
          <input
            id="flock-hen-count"
            name="henCount"
            type="number"
            min={1}
            required
            value={henCount}
            onChange={(e) => setHenCount(Number(e.target.value))}
            className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
            placeholder="Hen count"
          />
          <label htmlFor="flock-hen-reason" className="sr-only">
            Flock Reason
          </label>
          <select
            id="flock-hen-reason"
            name="henReason"
            value={henReason}
            onChange={(e) => setHenReason(e.target.value)}
            className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
          >
            {henAction === 'add' ? (
              <option value="New Batch">New Batch</option>
            ) : (
              <>
                <option value="Natural Death">Natural Death</option>
                <option value="Culled">Culled</option>
                <option value="Sold">Sold</option>
              </>
            )}
          </select>
          <button
            type="submit"
            disabled={busy}
            className="w-full rounded-xl bg-[#198754] hover:bg-[#22C55E] text-white font-bold py-2.5 text-xs"
          >
            Save Flock Change
          </button>
        </form>

        <form onSubmit={handleYieldSubmit} className="gold-card rounded-2xl p-5 space-y-3.5">
          <h3 className="text-sm font-bold text-white flex items-center gap-2">
            <Egg className="w-4 h-4 text-[#E5B842]" />
            Record Daily Egg Yield
          </h3>
          <label htmlFor="flock-egg-yield" className="sr-only">
            Eggs Collected
          </label>
          <input
            id="flock-egg-yield"
            name="yieldCount"
            type="number"
            min={1}
            required
            value={yieldCount}
            onChange={(e) => setYieldCount(Number(e.target.value))}
            className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
            placeholder="Eggs collected"
          />
          <button
            type="submit"
            disabled={busy}
            className="w-full rounded-xl bg-[#D4AF37] text-[#071229] font-extrabold py-2.5 text-xs"
          >
            + Add Egg Collection
          </button>
        </form>

        <form onSubmit={handleReductionSubmit} className="gold-card rounded-2xl p-5 space-y-3.5">
          <h3 className="text-sm font-bold text-white flex items-center gap-2">
            <MinusCircle className="w-4 h-4 text-red-400" />
            Log Home Usage / Breakage
          </h3>
          <label htmlFor="flock-red-type" className="sr-only">
            Reduction Type
          </label>
          <select
            id="flock-red-type"
            name="reductionType"
            value={redType}
            onChange={(e) => setRedType(e.target.value)}
            className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
          >
            <option value="breakage">Breakage / Spoilage</option>
            <option value="home_usage">Home Usage</option>
          </select>
          <label htmlFor="flock-red-count" className="sr-only">
            Reduction Egg Count
          </label>
          <input
            id="flock-red-count"
            name="reductionCount"
            type="number"
            min={1}
            required
            value={redCount}
            onChange={(e) => setRedCount(Number(e.target.value))}
            className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
          />
          <label htmlFor="flock-red-notes" className="sr-only">
            Reduction Notes
          </label>
          <input
            id="flock-red-notes"
            name="reductionNotes"
            type="text"
            value={redNotes}
            onChange={(e) => setRedNotes(e.target.value)}
            placeholder="Notes (optional)"
            className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
          />
          <button
            type="submit"
            disabled={busy}
            className="w-full rounded-xl border border-red-500/50 text-red-300 hover:bg-red-500/10 font-bold py-2.5 text-xs"
          >
            Deduct From Stock
          </button>
        </form>
      </div>

      {/* History Tables */}
      <div className="grid lg:grid-cols-2 gap-6">
        <div className="gold-card rounded-2xl p-5 space-y-3">
          <h3 className="text-sm font-bold text-white">Recent Flock Ledger</h3>
          <div className="space-y-2 max-h-64 overflow-y-auto">
            {flockLedger.slice(0, 15).map((f) => (
              <div
                key={f.id}
                className="flex items-center justify-between text-xs rounded-xl bg-[#071229]/70 px-3 py-2.5"
              >
                <div>
                  <span className="font-bold text-white">
                    {f.action === 'add' ? `+${f.count}` : `-${f.count}`} Hens
                  </span>{' '}
                  &bull; <span className="text-slate-300">{f.reason}</span>
                </div>
                <span className="text-slate-400">{formatDateTime(f.timestamp)}</span>
              </div>
            ))}
          </div>
        </div>

        <div className="gold-card rounded-2xl p-5 space-y-3">
          <h3 className="text-sm font-bold text-white">Recent Egg Logs</h3>
          <div className="space-y-2 max-h-64 overflow-y-auto">
            {eggLogs.slice(0, 15).map((e) => (
              <div
                key={e.id}
                className="flex items-center justify-between text-xs rounded-xl bg-[#071229]/70 px-3 py-2.5"
              >
                <div className="flex items-center gap-2">
                  <StatusBadge status={e.type || 'production'} />
                  <span className="font-bold text-white">
                    {formatInt(e.count || e.producedCount || e.soldCount || e.brokenCount)} eggs
                  </span>
                </div>
                <span className="text-slate-400">{formatDateTime(e.timestamp)}</span>
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}
