import { useEffect, useState } from 'react';
import { Check, Gift, Package, Truck, X } from 'lucide-react';
import { EmptyState, LoadingSkeleton, StatusBadge } from '../../components/CommonUI';
import { useToast } from '../../context/ToastContext';
import {
  fulfillEggBagClaim,
  subscribeCollection,
  updateOrderWorkflow,
} from '../../services/farmService';
import { formatDateTime, formatInt, formatLkr, mapFirestoreError, parseDate } from '../../utils/farmHelpers';

export default function AdminOrdersPage() {
  const { showSuccess, showError } = useToast();
  const [tab, setTab] = useState('orders'); // 'orders' | 'egg_bags' | 'bulk'
  const [statusFilter, setStatusFilter] = useState('All');
  const [orders, setOrders] = useState([]);
  const [claims, setClaims] = useState([]);
  const [bulkOrders, setBulkOrders] = useState([]);
  const [loading, setLoading] = useState(true);
  const [deductInv, setDeductInv] = useState(true);
  const [busyId, setBusyId] = useState(null);

  useEffect(() => {
    const unsubs = [
      subscribeCollection('orders', (list) => {
        list.sort(
          (a, b) =>
            (parseDate(b.timestamp)?.getTime() || 0) -
            (parseDate(a.timestamp)?.getTime() || 0)
        );
        setOrders(list);
        setLoading(false);
      }),
      subscribeCollection('egg_bag_claims', (list) => {
        list.sort((a, b) => {
          const ap = String(a.status || 'pending').toLowerCase() === 'pending';
          const bp = String(b.status || 'pending').toLowerCase() === 'pending';
          if (ap !== bp) return ap ? -1 : 1;
          return (
            (parseDate(b.createdAt)?.getTime() || 0) -
            (parseDate(a.createdAt)?.getTime() || 0)
          );
        });
        setClaims(list);
      }),
      subscribeCollection('bulk_orders', setBulkOrders),
    ];
    return () => unsubs.forEach((u) => u());
  }, []);

  const filteredOrders = orders.filter(
    (o) => statusFilter === 'All' || o.status === statusFilter
  );

  const handleTransition = async (order, nextStatus) => {
    setBusyId(order.id);
    try {
      await updateOrderWorkflow(order, nextStatus);
      showSuccess(`Order updated to ${nextStatus}.`);
    } catch (err) {
      showError(mapFirestoreError(err));
    } finally {
      setBusyId(null);
    }
  };

  const handleFulfillClaim = async (claim) => {
    setBusyId(claim.id);
    try {
      await fulfillEggBagClaim(claim, deductInv);
      showSuccess(`Fulfilled ${claim.claimedCount} Egg Bag eggs for ${claim.customerName}!`);
    } catch (err) {
      showError(mapFirestoreError(err));
    } finally {
      setBusyId(null);
    }
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-extrabold text-white">
            Commercial Orders &amp; Egg Bag Fulfillment
          </h1>
          <p className="text-sm text-slate-400">
            Process shop wholesale orders (Pending &rarr; Accepted &rarr; Dispatched &rarr; Delivered) and Egg Bag rewards.
          </p>
        </div>

        <div className="flex gap-2">
          <button
            type="button"
            onClick={() => setTab('orders')}
            className={`px-4 py-2 rounded-xl text-xs font-bold ${
              tab === 'orders' ? 'bg-[#D4AF37] text-[#071229]' : 'border border-white/15 text-slate-300'
            }`}
          >
            Shop Orders ({orders.length})
          </button>
          <button
            type="button"
            onClick={() => setTab('egg_bags')}
            className={`px-4 py-2 rounded-xl text-xs font-bold ${
              tab === 'egg_bags' ? 'bg-[#198754] text-white' : 'border border-white/15 text-slate-300'
            }`}
          >
            Egg Bag Claims (
            {claims.filter((c) => String(c.status || 'pending').toLowerCase() === 'pending').length}
            )
          </button>
          <button
            type="button"
            onClick={() => setTab('bulk')}
            className={`px-4 py-2 rounded-xl text-xs font-bold ${
              tab === 'bulk' ? 'bg-[#D4AF37] text-[#071229]' : 'border border-white/15 text-slate-300'
            }`}
          >
            Legacy Bulk ({bulkOrders.length})
          </button>
        </div>
      </div>

      {tab === 'orders' && (
        <>
          <div className="flex flex-wrap gap-2">
            {['All', 'Pending', 'Accepted', 'Dispatched', 'Delivered', 'Rejected'].map((st) => (
              <button
                key={st}
                type="button"
                onClick={() => setStatusFilter(st)}
                className={`px-3 py-1.5 rounded-full text-xs font-semibold ${
                  statusFilter === st
                    ? 'bg-[#D4AF37] text-[#071229] font-bold'
                    : 'bg-[#16264C] text-slate-300 border border-white/10'
                }`}
              >
                {st}
              </button>
            ))}
          </div>

          {loading ? (
            <LoadingSkeleton rows={4} />
          ) : filteredOrders.length === 0 ? (
            <EmptyState icon={Package} title="No Matching Orders" subtitle="Orders from Commercial Shops appear here in real time." />
          ) : (
            <div className="space-y-3">
              {filteredOrders.map((o) => (
                <div
                  key={o.id}
                  className="gold-card rounded-2xl p-5 flex flex-wrap items-center justify-between gap-4"
                >
                  <div className="space-y-1">
                    <div className="flex items-center gap-2.5">
                      <span className="text-base font-bold text-white">
                        {o.shopName || o.customerName}
                      </span>
                      <StatusBadge status={o.status} />
                    </div>
                    <div className="text-xs text-slate-300">
                      <strong>{formatInt(o.quantity)} eggs</strong> &bull; {formatLkr(o.totalPrice)} &bull;{' '}
                      {o.shopAddress || 'No address'}
                    </div>
                    <div className="text-[11px] text-slate-400">
                      #{o.id.slice(0, 8)} &bull; {o.customerPhone || 'No phone'} &bull;{' '}
                      {formatDateTime(o.timestamp)}
                    </div>
                  </div>

                  <div className="flex flex-wrap gap-2">
                    {o.status === 'Pending' && (
                      <>
                        <button
                          type="button"
                          disabled={busyId === o.id}
                          onClick={() => handleTransition(o, 'Accepted')}
                          className="inline-flex items-center gap-1 rounded-xl bg-[#198754] hover:bg-[#22C55E] text-white font-bold px-3.5 py-2 text-xs"
                        >
                          <Check className="w-3.5 h-3.5" />
                          Accept
                        </button>
                        <button
                          type="button"
                          disabled={busyId === o.id}
                          onClick={() => handleTransition(o, 'Rejected')}
                          className="inline-flex items-center gap-1 rounded-xl border border-red-500/50 text-red-300 hover:bg-red-500/10 font-bold px-3.5 py-2 text-xs"
                        >
                          <X className="w-3.5 h-3.5" />
                          Reject
                        </button>
                      </>
                    )}
                    {o.status === 'Accepted' && (
                      <button
                        type="button"
                        disabled={busyId === o.id}
                        onClick={() => handleTransition(o, 'Dispatched')}
                        className="inline-flex items-center gap-1 rounded-xl bg-sky-600 hover:bg-sky-500 text-white font-bold px-3.5 py-2 text-xs"
                      >
                        <Truck className="w-3.5 h-3.5" />
                        Dispatch
                      </button>
                    )}
                    {o.status === 'Dispatched' && (
                      <button
                        type="button"
                        disabled={busyId === o.id}
                        onClick={() => handleTransition(o, 'Delivered')}
                        className="inline-flex items-center gap-1 rounded-xl bg-[#D4AF37] text-[#071229] font-extrabold px-3.5 py-2 text-xs"
                      >
                        <Check className="w-3.5 h-3.5" />
                        Mark Delivered (+Loyalty)
                      </button>
                    )}
                  </div>
                </div>
              ))}
            </div>
          )}
        </>
      )}

      {tab === 'egg_bags' && (
        <div className="space-y-4">
          <label
            htmlFor="admin-deduct-egg-bag-inv"
            className="inline-flex items-center gap-2.5 text-xs font-semibold text-slate-200 gold-card px-4 py-2.5 rounded-xl cursor-pointer"
          >
            <input
              id="admin-deduct-egg-bag-inv"
              name="deductInventory"
              type="checkbox"
              checked={deductInv}
              onChange={(e) => setDeductInv(e.target.checked)}
              className="accent-[#22C55E]"
            />
            Also deduct claimed eggs from live farm inventory when fulfilling
          </label>

          {claims.length === 0 ? (
            <EmptyState icon={Gift} title="No Egg Bag Claims" subtitle="Customer loyalty claims will appear here." />
          ) : (
            <div className="space-y-3">
              {claims.map((c) => {
                const isPending = String(c.status || 'pending').toLowerCase() === 'pending';
                return (
                  <div
                    key={c.id}
                    className="gold-card rounded-2xl p-5 flex flex-wrap items-center justify-between gap-4"
                  >
                    <div>
                      <div className="flex items-center gap-2">
                        <span className="font-bold text-white">{c.customerName}</span>
                        <StatusBadge status={c.status} />
                      </div>
                      <div className="text-xs text-[#E5B842] font-semibold mt-1">
                        {formatInt(c.claimedCount)} Free Eggs &bull; {formatDateTime(c.createdAt)}
                      </div>
                    </div>
                    {isPending && (
                      <button
                        type="button"
                        disabled={busyId === c.id}
                        onClick={() => handleFulfillClaim(c)}
                        className="rounded-xl bg-[#198754] hover:bg-[#22C55E] text-white font-bold px-4 py-2 text-xs"
                      >
                        Mark Fulfilled
                      </button>
                    )}
                  </div>
                );
              })}
            </div>
          )}
        </div>
      )}

      {tab === 'bulk' && (
        <div className="space-y-3">
          {bulkOrders.length === 0 ? (
            <EmptyState icon={Package} title="No Legacy Bulk Orders" />
          ) : (
            bulkOrders.map((b) => (
              <div key={b.id} className="gold-card rounded-2xl p-4 flex items-center justify-between text-xs">
                <div>
                  <span className="font-bold text-white">{b.clientName}</span>
                  <span className="text-slate-400">
                    {' '}
                    &bull; {formatInt(b.eggQuantity)} eggs &bull; {formatLkr(b.totalPrice)}
                  </span>
                </div>
                <StatusBadge status={b.status} />
              </div>
            ))
          )}
        </div>
      )}
    </div>
  );
}
