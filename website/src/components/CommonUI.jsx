import { X } from 'lucide-react';
import { LOYALTY_TIERS, calculateLoyaltyTier } from '../utils/farmHelpers';

export function StatCard({ icon: Icon, label, value, sub, accent = 'gold' }) {
  const ring =
    accent === 'emerald'
      ? 'text-emerald-400 bg-emerald-500/10 border-emerald-500/30'
      : accent === 'red'
        ? 'text-red-400 bg-red-500/10 border-red-500/30'
        : accent === 'sky'
          ? 'text-sky-400 bg-sky-500/10 border-sky-500/30'
          : 'text-[#E5B842] bg-[#D4AF37]/10 border-[#D4AF37]/30';

  return (
    <div className="gold-card gold-card-hover rounded-2xl p-5">
      <div className="flex items-center justify-between gap-3">
        <span className="text-xs font-semibold uppercase tracking-wider text-slate-400">
          {label}
        </span>
        {Icon && (
          <div className={`w-9 h-9 rounded-xl border flex items-center justify-center ${ring}`}>
            <Icon className="w-4 h-4" />
          </div>
        )}
      </div>
      <div className="mt-3 text-2xl font-bold text-white tabular-nums">{value}</div>
      {sub && <p className="mt-1 text-xs text-slate-400">{sub}</p>}
    </div>
  );
}

export function StatusBadge({ status }) {
  const s = String(status || '').toLowerCase();
  let cls = 'bg-amber-500/15 text-amber-300 border-amber-500/40';
  if (['active', 'accepted', 'delivered', 'fulfilled', 'approved', 'resolved', 'confirmed'].includes(s)) {
    cls = 'bg-emerald-500/15 text-emerald-300 border-emerald-500/40';
  } else if (['dispatched', 'contacted', 'in-transit', 'open', 'new'].includes(s)) {
    cls = 'bg-sky-500/15 text-sky-300 border-sky-500/40';
  } else if (['rejected', 'cancelled', 'under maintenance', 'inactive', 'exited'].includes(s)) {
    cls = 'bg-red-500/15 text-red-300 border-red-500/40';
  }

  return (
    <span
      className={`inline-flex items-center px-2.5 py-0.5 rounded-full text-[11px] font-bold uppercase tracking-wide border ${cls}`}
    >
      {status || 'Pending'}
    </span>
  );
}

export function LoyaltyBadgeChip({ lifetimeEggs = 0, tierOverride = '' }) {
  const resolved = tierOverride && tierOverride !== 'None'
    ? tierOverride
    : calculateLoyaltyTier(lifetimeEggs);
  const meta = LOYALTY_TIERS.find((t) => t.name === resolved);
  if (!meta) {
    return (
      <span className="inline-flex items-center px-2.5 py-0.5 rounded-full text-[11px] font-semibold border border-slate-600/50 bg-slate-800/60 text-slate-300">
        Starter
      </span>
    );
  }
  return (
    <span
      className={`inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full text-[11px] font-bold border ${meta.badgeBg}`}
    >
      <span
        className="w-2 h-2 rounded-full"
        style={{ backgroundColor: meta.color }}
      />
      {meta.name}
    </span>
  );
}

export function LoadingSkeleton({ rows = 4 }) {
  return (
    <div className="space-y-3 animate-pulse">
      {Array.from({ length: rows }).map((_, i) => (
        <div
          key={i}
          className="h-16 rounded-2xl bg-[#16264C]/60 border border-[#D4AF37]/10"
        />
      ))}
    </div>
  );
}

export function EmptyState({ icon: Icon, title, subtitle, action }) {
  return (
    <div className="gold-card rounded-2xl p-10 text-center flex flex-col items-center justify-center">
      {Icon && (
        <div className="w-12 h-12 rounded-2xl bg-[#D4AF37]/10 border border-[#D4AF37]/30 flex items-center justify-center text-[#E5B842] mb-3">
          <Icon className="w-6 h-6" />
        </div>
      )}
      <h3 className="text-base font-bold text-white">{title}</h3>
      {subtitle && <p className="text-sm text-slate-400 mt-1 max-w-md">{subtitle}</p>}
      {action && <div className="mt-4">{action}</div>}
    </div>
  );
}

export function Modal({ open, onClose, title, subtitle, children, maxWidth = 'max-w-lg' }) {
  if (!open) return null;
  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/70 backdrop-blur-sm">
      <div
        className={`w-full ${maxWidth} rounded-2xl bg-[#0B1B3D] border border-[#D4AF37]/35 shadow-2xl overflow-hidden max-h-[90vh] flex flex-col`}
      >
        <div className="flex items-start justify-between gap-4 px-6 py-4 border-b border-white/10">
          <div>
            <h3 className="text-lg font-bold text-white">{title}</h3>
            {subtitle && <p className="text-xs text-slate-400 mt-0.5">{subtitle}</p>}
          </div>
          <button
            type="button"
            onClick={onClose}
            className="p-1.5 rounded-lg text-slate-400 hover:text-white hover:bg-white/10"
          >
            <X className="w-5 h-5" />
          </button>
        </div>
        <div className="p-6 overflow-y-auto">{children}</div>
      </div>
    </div>
  );
}
