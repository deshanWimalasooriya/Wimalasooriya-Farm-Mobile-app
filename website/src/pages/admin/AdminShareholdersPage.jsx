import { useEffect, useState } from 'react';
import { Check, PieChart, TrendingUp, UserCheck, X } from 'lucide-react';
import { EmptyState, Modal, StatCard, StatusBadge } from '../../components/CommonUI';
import { useToast } from '../../context/ToastContext';
import {
  approvePendingShareholder,
  rejectPendingShareholder,
  resolveShareRequest,
  subscribeCollection,
  subscribeDoc,
  where,
} from '../../services/farmService';
import {
  formatDateTime,
  formatInt,
  formatLkr,
  mapFirestoreError,
  parseDate,
} from '../../utils/farmHelpers';

export default function AdminShareholdersPage() {
  const { showSuccess, showError } = useToast();
  const [equityConfig, setEquityConfig] = useState(null);
  const [holders, setHolders] = useState([]);
  const [pendingUsers, setPendingUsers] = useState([]);
  const [shareRequests, setShareRequests] = useState([]);
  const [approveModal, setApproveModal] = useState(null);
  const [initialShares, setInitialShares] = useState(0);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    const unsubs = [
      subscribeDoc(['farm_settings', 'equity'], setEquityConfig),
      subscribeCollection('shareholders', (list) => {
        list.sort((a, b) => Number(b.sharesOwned || 0) - Number(a.sharesOwned || 0));
        setHolders(list);
      }),
      subscribeCollection(
        'users',
        (list) => {
          list.sort(
            (a, b) =>
              (parseDate(b.createdAt)?.getTime() || 0) -
              (parseDate(a.createdAt)?.getTime() || 0)
          );
          setPendingUsers(list);
        },
        () => {},
        [where('role', '==', 'shareholder')]
      ),
      subscribeCollection('share_requests', (list) => {
        list.sort((a, b) => {
          const ap = a.status === 'pending';
          const bp = b.status === 'pending';
          if (ap !== bp) return ap ? -1 : 1;
          return (
            (parseDate(b.createdAt)?.getTime() || 0) -
            (parseDate(a.createdAt)?.getTime() || 0)
          );
        });
        setShareRequests(list);
      }),
    ];
    return () => unsubs.forEach((u) => u());
  }, []);

  const activeHolderUids = new Set(holders.filter((h) => h.status === 'active').map((h) => h.id));
  const pendingSignups = pendingUsers.filter((u) => {
    const st = String(u.status || '').toLowerCase();
    return !activeHolderUids.has(u.id) && st !== 'rejected' && st !== 'active' && st !== 'approved';
  });

  const poolLimit = Number(equityConfig?.investorPoolLimit || 10000);
  const allocated = Number(equityConfig?.allocatedInvestorShares || 0);
  const available = Math.max(0, poolLimit - allocated);
  const totalShares = Number(equityConfig?.totalShares || 50000);
  const sharePrice = Number(equityConfig?.sharePriceLkr || 100);

  const handleConfirmApprove = async (e) => {
    e.preventDefault();
    if (!approveModal) return;
    setBusy(true);
    try {
      await approvePendingShareholder({
        applicant: approveModal,
        initialShares,
      });
      showSuccess(`Approved ${approveModal.name} as a Shareholder!`);
      setApproveModal(null);
      setInitialShares(0);
    } catch (err) {
      showError(mapFirestoreError(err));
    } finally {
      setBusy(false);
    }
  };

  const handleRejectSignup = async (u) => {
    try {
      await rejectPendingShareholder(u);
      showSuccess(`Rejected sign-up for ${u.name}.`);
    } catch (err) {
      showError(mapFirestoreError(err));
    }
  };

  const handleResolveRequest = async (req, approve) => {
    try {
      await resolveShareRequest(req, approve);
      showSuccess(`Share request ${approve ? 'approved' : 'rejected'}.`);
    } catch (err) {
      showError(mapFirestoreError(err));
    }
  };

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-extrabold text-white">
          Shareholder Management &amp; Approvals
        </h1>
        <p className="text-sm text-slate-400">
          Review self-registered investors, assign initial equity, manage cap table, and resolve share requests.
        </p>
      </div>

      <div className="grid sm:grid-cols-3 gap-4">
        <StatCard
          icon={PieChart}
          label="Investor Pool Allocated"
          value={`${formatInt(allocated)} / ${formatInt(poolLimit)}`}
          sub={`${formatInt(available)} shares left in pool`}
          accent="gold"
        />
        <StatCard
          icon={TrendingUp}
          label="Share Price"
          value={formatLkr(sharePrice)}
          sub={`Active Shareholders: ${holders.filter((h) => h.status === 'active').length}/${equityConfig?.maxShareholders || 49}`}
          accent="emerald"
        />
        <StatCard
          icon={UserCheck}
          label="Pending Sign-Ups"
          value={pendingSignups.length}
          sub={`${shareRequests.filter((r) => r.status === 'pending').length} pending share requests`}
          accent={pendingSignups.length > 0 ? 'gold' : 'sky'}
        />
      </div>

      {/* Pending Shareholder Approvals */}
      <div className="gold-card rounded-2xl p-6 space-y-4">
        <div className="flex items-center justify-between">
          <h2 className="text-base font-bold text-white flex items-center gap-2">
            <UserCheck className="w-5 h-5 text-[#E5B842]" />
            Pending Shareholder Sign-Ups
          </h2>
          {pendingSignups.length > 0 && (
            <span className="px-3 py-0.5 rounded-full text-xs font-bold bg-emerald-500/20 text-emerald-300 border border-emerald-500/40">
              {pendingSignups.length} Waiting
            </span>
          )}
        </div>

        {pendingSignups.length === 0 ? (
          <p className="text-xs text-slate-400">No pending shareholder sign-up approvals.</p>
        ) : (
          <div className="grid md:grid-cols-2 gap-4">
            {pendingSignups.map((u) => (
              <div
                key={u.id}
                className="rounded-2xl bg-[#071229]/85 border border-[#D4AF37]/40 p-4 space-y-3"
              >
                <div className="flex items-start justify-between gap-2">
                  <div>
                    <div className="text-sm font-bold text-white">{u.name}</div>
                    <div className="text-xs text-slate-400">{u.email}</div>
                  </div>
                  <StatusBadge status="pending" />
                </div>
                <div className="text-xs text-slate-300 space-y-0.5">
                  <div>Phone: {u.phone || 'Not provided'}</div>
                  <div>Registered: {formatDateTime(u.createdAt)}</div>
                </div>
                <div className="flex gap-2 pt-1">
                  <button
                    type="button"
                    onClick={() => handleRejectSignup(u)}
                    className="flex-1 inline-flex items-center justify-center gap-1 rounded-xl border border-red-500/50 text-red-300 py-2 text-xs font-bold"
                  >
                    <X className="w-3.5 h-3.5" />
                    Reject
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      setInitialShares(0);
                      setApproveModal(u);
                    }}
                    className="flex-1 inline-flex items-center justify-center gap-1 rounded-xl bg-[#198754] hover:bg-[#22C55E] text-white py-2 text-xs font-bold"
                  >
                    <Check className="w-3.5 h-3.5" />
                    Approve &amp; Assign Equity
                  </button>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>

      {/* Share Requests */}
      <div className="gold-card rounded-2xl p-6 space-y-3">
        <h2 className="text-base font-bold text-white">Share Buy-More &amp; Exit Requests</h2>
        {shareRequests.length === 0 ? (
          <p className="text-xs text-slate-400">No investor share requests submitted yet.</p>
        ) : (
          <div className="space-y-2.5">
            {shareRequests.map((r) => (
              <div
                key={r.id}
                className="rounded-xl bg-[#071229]/80 border border-white/10 p-4 flex flex-wrap items-center justify-between gap-3 text-xs"
              >
                <div>
                  <div className="font-bold text-white flex items-center gap-2">
                    {r.shareholderName}
                    <StatusBadge status={r.status} />
                  </div>
                  <div className="text-slate-300 mt-0.5">
                    {r.requestType === 'buy_more' ? 'Buy Additional' : 'Buy-Back / Exit'}:{' '}
                    <strong>{formatInt(r.requestedShares)} shares</strong> &bull; Est.{' '}
                    {formatLkr(r.estimatedValueLkr)}
                  </div>
                </div>
                {r.status === 'pending' && (
                  <div className="flex gap-2">
                    <button
                      type="button"
                      onClick={() => handleResolveRequest(r, false)}
                      className="rounded-xl border border-red-500/50 text-red-300 px-3 py-1.5 font-bold"
                    >
                      Reject
                    </button>
                    <button
                      type="button"
                      onClick={() => handleResolveRequest(r, true)}
                      className="rounded-xl bg-[#198754] text-white px-3 py-1.5 font-bold"
                    >
                      Approve
                    </button>
                  </div>
                )}
              </div>
            ))}
          </div>
        )}
      </div>

      {/* Active Shareholders Cap Table */}
      <div className="gold-card rounded-2xl p-6 space-y-4">
        <h2 className="text-base font-bold text-white">Active Shareholders Cap Table</h2>
        {holders.length === 0 ? (
          <EmptyState icon={TrendingUp} title="No Shareholders Active" />
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead>
                <tr className="border-b border-white/10 text-slate-400 uppercase">
                  <th className="py-2 pr-4">Investor</th>
                  <th className="py-2 pr-4">Certificate</th>
                  <th className="py-2 pr-4 text-right">Shares</th>
                  <th className="py-2 pr-4 text-right">Ownership</th>
                  <th className="py-2 pr-4 text-right">Invested</th>
                  <th className="py-2 text-right">Status</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-white/5">
                {holders.map((h) => {
                  const pct = totalShares > 0 ? (Number(h.sharesOwned || 0) / totalShares) * 100 : 0;
                  return (
                    <tr key={h.id}>
                      <td className="py-3 pr-4">
                        <div className="font-bold text-white">{h.name}</div>
                        <div className="text-[11px] text-slate-400">{h.email}</div>
                      </td>
                      <td className="py-3 pr-4 text-slate-300">{h.certificateNo || 'Pending'}</td>
                      <td className="py-3 pr-4 text-right font-bold text-[#E5B842] tabular-nums">
                        {formatInt(h.sharesOwned)}
                      </td>
                      <td className="py-3 pr-4 text-right text-slate-200 tabular-nums">
                        {pct.toFixed(2)}%
                      </td>
                      <td className="py-3 pr-4 text-right text-emerald-400 font-semibold tabular-nums">
                        {formatLkr(h.totalInvestedLkr)}
                      </td>
                      <td className="py-3 text-right">
                        <StatusBadge status={h.status} />
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </div>

      <Modal
        open={Boolean(approveModal)}
        onClose={() => setApproveModal(null)}
        title="Approve Shareholder Sign-Up"
        subtitle={approveModal ? `${approveModal.name} (${approveModal.email})` : ''}
      >
        {approveModal && (
          <form onSubmit={handleConfirmApprove} className="space-y-4">
            <div className="text-xs text-slate-300 space-y-1 bg-[#071229] p-3.5 rounded-xl border border-white/10">
              <div>Phone: {approveModal.phone || 'Not provided'}</div>
              <div className="text-[#E5B842] font-semibold">
                Available in Pool: {formatInt(available)} shares &bull; {formatLkr(sharePrice)} / share
              </div>
            </div>
            <div>
              <label htmlFor="approve-initial-shares" className="block text-xs font-semibold text-slate-300 mb-1.5">
                Initial Shares to Assign (Default 0)
              </label>
              <input
                id="approve-initial-shares"
                name="initialShares"
                type="number"
                min={0}
                max={available}
                value={initialShares}
                onChange={(e) => setInitialShares(Number(e.target.value))}
                className="w-full rounded-xl bg-[#071229] border border-white/15 px-3.5 py-2.5 text-sm text-white"
              />
              {initialShares > 0 && (
                <p className="text-xs text-emerald-400 font-bold mt-1">
                  Allocation Value: {formatLkr(initialShares * sharePrice)}
                </p>
              )}
            </div>
            <button
              type="submit"
              disabled={busy}
              className="w-full rounded-xl bg-[#198754] hover:bg-[#22C55E] text-white font-bold py-2.5 text-sm"
            >
              {busy ? 'Creating Shareholder...' : 'Confirm Approval'}
            </button>
          </form>
        )}
      </Modal>
    </div>
  );
}
