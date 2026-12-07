import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import {
  Award,
  Egg,
  Gift,
  Home,
  LogOut,
  MessageSquare,
  Send,
  ShoppingBag,
  Store,
  XCircle,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { useToast } from '../context/ToastContext';
import {
  LoadingSkeleton,
  LoyaltyBadgeChip,
  StatusBadge,
} from '../components/CommonUI';
import {
  doc,
  ensureParticipantChat,
  orderBy,
  placeCustomerOrder,
  sendSupportMessage,
  submitCustomerEggBagClaim,
  subscribeCollection,
  subscribeDoc,
  updateDoc,
  where,
} from '../services/farmService';
import {
  calculateLoyaltyTier,
  formatDateTime,
  formatInt,
  formatLkr,
  mapFirestoreError,
  parseDate,
} from '../utils/farmHelpers';
import { db } from '../config/firebase';

export default function CustomerPortalPage() {
  const { userProfile, firebaseUser, logout } = useAuth();
  const { showSuccess, showError } = useToast();

  const [inventory, setInventory] = useState(null);
  const [metrics, setMetrics] = useState(null);
  const [settings, setSettings] = useState(null);
  const [orders, setOrders] = useState([]);
  const [claims, setClaims] = useState([]);
  const [messages, setMessages] = useState([]);
  const [loading, setLoading] = useState(true);

  const [orderQty, setOrderQty] = useState(100);
  const [placingOrder, setPlacingOrder] = useState(false);
  const [claimQty, setClaimQty] = useState(1);
  const [claimingBag, setClaimingBag] = useState(false);
  const [chatText, setChatText] = useState('');
  const [sendingChat, setSendingChat] = useState(false);

  const uid = firebaseUser?.uid || '';
  const chatId = uid ? `customer_${uid}` : '';

  useEffect(() => {
    if (!uid) return undefined;
    const unsubs = [
      subscribeDoc(['farm_metrics', 'inventory'], setInventory),
      subscribeDoc(['farm_metrics', 'current'], setMetrics),
      subscribeDoc(['farm_settings', 'main_settings'], setSettings),
      subscribeCollection(
        'orders',
        (list) => {
          list.sort(
            (a, b) =>
              (parseDate(b.timestamp)?.getTime() || 0) -
              (parseDate(a.timestamp)?.getTime() || 0)
          );
          setOrders(list);
          setLoading(false);
        },
        (e) => showError(mapFirestoreError(e)),
        [where('customerId', '==', uid)]
      ),
      subscribeCollection(
        'egg_bag_claims',
        (list) => {
          list.sort(
            (a, b) =>
              (parseDate(b.createdAt)?.getTime() || 0) -
              (parseDate(a.createdAt)?.getTime() || 0)
          );
          setClaims(list);
        },
        () => {},
        [where('customerId', '==', uid)]
      ),
    ];

    if (db && chatId) {
      unsubs.push(
        subscribeCollection(
          `support_chats/${chatId}/messages`,
          setMessages,
          () => {},
          [orderBy('createdAt', 'asc')]
        )
      );
    }

    return () => unsubs.forEach((u) => u());
  }, [uid, chatId, showError]);

  const unitPrice = Number(settings?.unitEggPrice || metrics?.unitEggPrice || 40);
  const liveStock = Number(inventory?.totalEggs ?? metrics?.todayEggCount ?? 0);
  const lifetimeEggs = Number(userProfile?.lifetimeEggsPurchased || 0);
  const eggBagBalance = Number(userProfile?.eggBagBalance || 0);
  const carryOver = Number(userProfile?.eggBagCarryOver || 0);
  const totalClaimed = Number(userProfile?.totalEggBagClaimed || 0);
  const tier =
    userProfile?.loyaltyTier && userProfile.loyaltyTier !== 'None'
      ? userProfile.loyaltyTier
      : calculateLoyaltyTier(lifetimeEggs);

  const handlePlaceOrder = async (e) => {
    e.preventDefault();
    setPlacingOrder(true);
    try {
      await placeCustomerOrder({
        customer: { ...userProfile, uid },
        quantity: orderQty,
        unitPrice,
      });
      showSuccess(`Order for ${formatInt(orderQty)} eggs placed successfully!`);
    } catch (err) {
      showError(mapFirestoreError(err));
    } finally {
      setPlacingOrder(false);
    }
  };

  const handleCancelOrder = async (order) => {
    try {
      await updateDoc(doc(db, 'orders', order.id), { status: 'Cancelled' });
      showSuccess('Order cancelled.');
    } catch (err) {
      showError(mapFirestoreError(err));
    }
  };

  const handleClaimEggBag = async (e) => {
    e.preventDefault();
    setClaimingBag(true);
    try {
      await submitCustomerEggBagClaim({
        customer: { ...userProfile, uid },
        claimedCount: claimQty,
      });
      showSuccess(`Claimed ${claimQty} free Egg Bag egg(s)! Pending farm dispatch.`);
      setClaimQty(1);
    } catch (err) {
      showError(mapFirestoreError(err));
    } finally {
      setClaimingBag(false);
    }
  };

  const handleSendChat = async (e) => {
    e.preventDefault();
    if (!chatText.trim() || !uid) return;
    setSendingChat(true);
    try {
      await ensureParticipantChat({
        uid,
        name: userProfile?.shopName || userProfile?.name || 'Customer',
        category: 'customer',
      });
      await sendSupportMessage({
        chatId,
        senderId: uid,
        senderName: userProfile?.shopName || userProfile?.name || 'Customer',
        senderRole: 'customer',
        text: chatText,
        incrementAdminUnread: true,
      });
      setChatText('');
    } catch (err) {
      showError(mapFirestoreError(err));
    } finally {
      setSendingChat(false);
    }
  };

  return (
    <div className="min-h-screen">
      {/* Header */}
      <header className="sticky top-0 z-30 border-b border-[#D4AF37]/25 bg-[#071229]/90 backdrop-blur-lg">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 h-16 flex items-center justify-between gap-4">
          <div className="flex items-center gap-3">
            <img
              src="/logo.png"
              alt="Logo"
              className="w-9 h-9 rounded-full border border-[#D4AF37] object-cover"
            />
            <div>
              <div className="text-sm font-extrabold text-white flex items-center gap-2">
                {userProfile?.shopName || userProfile?.name || 'Commercial Shop'}
                <LoyaltyBadgeChip lifetimeEggs={lifetimeEggs} tierOverride={tier} />
              </div>
              <div className="text-[11px] text-slate-400">
                Wimalasooriya Farms &bull; Customer Wholesale Portal
              </div>
            </div>
          </div>

          <div className="flex items-center gap-2">
            <Link
              to="/"
              className="inline-flex items-center gap-1.5 rounded-xl border border-white/15 px-3 py-2 text-xs font-semibold text-slate-200 hover:bg-white/10"
            >
              <Home className="w-3.5 h-3.5" />
              Website
            </Link>
            <button
              type="button"
              onClick={logout}
              className="inline-flex items-center gap-1.5 rounded-xl border border-red-500/40 px-3 py-2 text-xs font-semibold text-red-300 hover:bg-red-500/10"
            >
              <LogOut className="w-3.5 h-3.5" />
              Sign Out
            </button>
          </div>
        </div>
      </header>

      <main className="max-w-7xl mx-auto px-4 sm:px-6 py-8 space-y-6">
        {/* Top KPIs */}
        <div className="grid sm:grid-cols-2 lg:grid-cols-4 gap-4">
          <div className="gold-card rounded-2xl p-5">
            <div className="text-xs text-slate-400 font-semibold uppercase">Live Egg Rate</div>
            <div className="text-2xl font-extrabold text-[#E5B842] mt-2 tabular-nums">
              {formatLkr(unitPrice)}
            </div>
            <div className="text-xs text-slate-400 mt-1">
              Live Farm Stock: {formatInt(liveStock)} eggs
            </div>
          </div>
          <div className="gold-card rounded-2xl p-5">
            <div className="text-xs text-slate-400 font-semibold uppercase">Loyalty Status</div>
            <div className="mt-2 flex items-center gap-2">
              <Award className="w-6 h-6 text-[#E5B842]" />
              <span className="text-2xl font-extrabold text-white">
                {tier === 'None' ? 'Starter' : tier}
              </span>
            </div>
            <div className="text-xs text-slate-400 mt-1 tabular-nums">
              {formatInt(lifetimeEggs)} lifetime eggs delivered
            </div>
          </div>
          <div className="gold-card rounded-2xl p-5">
            <div className="text-xs text-slate-400 font-semibold uppercase">My Egg Bag</div>
            <div className="text-2xl font-extrabold text-emerald-400 mt-2 tabular-nums">
              {formatInt(eggBagBalance)} Free Eggs
            </div>
            <div className="text-xs text-slate-400 mt-1">
              Progress to next free egg: {carryOver}/100 ({formatInt(totalClaimed)} claimed)
            </div>
          </div>
          <div className="gold-card rounded-2xl p-5">
            <div className="text-xs text-slate-400 font-semibold uppercase">Orders Placed</div>
            <div className="text-2xl font-extrabold text-white mt-2 tabular-nums">
              {orders.length}
            </div>
            <div className="text-xs text-slate-400 mt-1">
              {orders.filter((o) => o.status === 'Pending').length} pending approval
            </div>
          </div>
        </div>

        {/* Order Form + Egg Bag Claim */}
        <div className="grid lg:grid-cols-12 gap-6">
          <form onSubmit={handlePlaceOrder} className="lg:col-span-7 gold-card rounded-2xl p-6 space-y-4">
            <div className="flex items-center gap-2.5">
              <ShoppingBag className="w-5 h-5 text-[#E5B842]" />
              <h2 className="text-lg font-bold text-white">Place Wholesale Egg Order</h2>
            </div>
            <p className="text-xs text-slate-400">
              Minimum order: 50 eggs. Loyalty points &amp; My Egg Bag bonuses credit automatically upon delivery.
            </p>
            <div className="grid sm:grid-cols-2 gap-4 items-end">
              <div>
                <label htmlFor="customer-order-qty" className="block text-xs font-semibold text-slate-300 mb-1.5">
                  Egg Quantity *
                </label>
                <input
                  id="customer-order-qty"
                  name="orderQuantity"
                  type="number"
                  min={50}
                  step={10}
                  required
                  value={orderQty}
                  onChange={(e) => setOrderQty(Number(e.target.value))}
                  className="w-full rounded-xl bg-[#071229] border border-white/15 px-4 py-2.5 text-sm font-bold text-white focus:border-[#D4AF37] outline-none"
                />
              </div>
              <div className="rounded-xl bg-[#071229]/80 border border-white/10 px-4 py-2.5">
                <div className="text-[11px] text-slate-400">Estimated Total</div>
                <div className="text-lg font-extrabold text-emerald-400 tabular-nums">
                  {formatLkr(orderQty * unitPrice)}
                </div>
              </div>
            </div>
            <button
              type="submit"
              disabled={placingOrder}
              className="rounded-xl bg-gradient-to-r from-[#D4AF37] to-[#E5B842] text-[#071229] font-extrabold px-6 py-3 text-sm hover:brightness-105 transition disabled:opacity-60"
            >
              {placingOrder ? 'Placing Order...' : 'Submit Wholesale Order'}
            </button>
          </form>

          <form onSubmit={handleClaimEggBag} className="lg:col-span-5 gold-card rounded-2xl p-6 space-y-4">
            <div className="flex items-center gap-2.5">
              <Gift className="w-5 h-5 text-emerald-400" />
              <h2 className="text-lg font-bold text-white">Claim Free Egg Bag Rewards</h2>
            </div>
            <p className="text-xs text-slate-400">
              You earn 1 free egg per 100 eggs purchased. Available balance:{' '}
              <strong className="text-emerald-300">{eggBagBalance} eggs</strong>.
            </p>
            <div className="flex gap-3">
              <label htmlFor="customer-claim-qty" className="sr-only">
                Free Eggs to Claim
              </label>
              <input
                id="customer-claim-qty"
                name="claimQuantity"
                type="number"
                min={1}
                max={Math.max(1, eggBagBalance)}
                disabled={eggBagBalance <= 0}
                value={claimQty}
                onChange={(e) => setClaimQty(Number(e.target.value))}
                className="flex-1 rounded-xl bg-[#071229] border border-white/15 px-4 py-2.5 text-sm font-bold text-white disabled:opacity-40"
              />
              <button
                type="submit"
                disabled={claimingBag || eggBagBalance <= 0}
                className="rounded-xl bg-[#198754] hover:bg-[#22C55E] text-white font-bold px-5 py-2.5 text-sm disabled:opacity-40 transition"
              >
                {claimingBag ? 'Claiming...' : 'Claim Free Eggs'}
              </button>
            </div>

            {claims.length > 0 && (
              <div className="pt-2 space-y-2 max-h-36 overflow-y-auto">
                {claims.slice(0, 4).map((c) => (
                  <div
                    key={c.id}
                    className="flex items-center justify-between text-xs rounded-xl bg-[#071229]/70 px-3 py-2 border border-white/5"
                  >
                    <span>
                      <strong>{c.claimedCount} eggs</strong> &bull; {formatDateTime(c.createdAt)}
                    </span>
                    <StatusBadge status={c.status} />
                  </div>
                ))}
              </div>
            )}
          </form>
        </div>

        {/* Order History & Support Chat */}
        <div className="grid lg:grid-cols-12 gap-6">
          <div className="lg:col-span-7 gold-card rounded-2xl p-6 space-y-4">
            <div className="flex items-center gap-2">
              <Store className="w-5 h-5 text-[#E5B842]" />
              <h2 className="text-lg font-bold text-white">Order History</h2>
            </div>

            {loading ? (
              <LoadingSkeleton rows={4} />
            ) : orders.length === 0 ? (
              <div className="text-sm text-slate-400 py-8 text-center">
                No wholesale orders placed yet.
              </div>
            ) : (
              <div className="space-y-3 max-h-[420px] overflow-y-auto pr-1">
                {orders.map((o) => (
                  <div
                    key={o.id}
                    className="rounded-xl bg-[#071229]/75 border border-white/10 p-4 flex flex-wrap items-center justify-between gap-3"
                  >
                    <div>
                      <div className="text-sm font-bold text-white flex items-center gap-2">
                        <Egg className="w-4 h-4 text-[#E5B842]" />
                        {formatInt(o.quantity)} Eggs &bull; {formatLkr(o.totalPrice)}
                      </div>
                      <div className="text-xs text-slate-400 mt-0.5">
                        #{o.id.slice(0, 8)} &bull; {formatDateTime(o.timestamp)}
                        {o.earnedBagEggs > 0 && (
                          <span className="text-emerald-400 font-semibold">
                            {' '}
                            &bull; +{o.earnedBagEggs} Egg Bag
                          </span>
                        )}
                      </div>
                    </div>
                    <div className="flex items-center gap-2">
                      <StatusBadge status={o.status} />
                      {o.status === 'Pending' && (
                        <button
                          type="button"
                          onClick={() => handleCancelOrder(o)}
                          className="inline-flex items-center gap-1 text-xs text-red-400 hover:text-red-300 font-semibold"
                        >
                          <XCircle className="w-3.5 h-3.5" />
                          Cancel
                        </button>
                      )}
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>

          <div className="lg:col-span-5 gold-card rounded-2xl p-6 flex flex-col h-[480px]">
            <div className="flex items-center gap-2 pb-3 border-b border-white/10">
              <MessageSquare className="w-5 h-5 text-emerald-400" />
              <div>
                <h2 className="text-base font-bold text-white">Live Farm Support Chat</h2>
                <p className="text-[11px] text-slate-400">Direct line to Wimalasooriya Dispatch</p>
              </div>
            </div>

            <div className="flex-1 overflow-y-auto py-3 space-y-2.5">
              {messages.length === 0 ? (
                <p className="text-xs text-slate-400 text-center pt-10">
                  Send a message for delivery updates or wholesale questions.
                </p>
              ) : (
                messages.map((m) => {
                  const mine = m.senderId === uid;
                  return (
                    <div key={m.id} className={`flex ${mine ? 'justify-end' : 'justify-start'}`}>
                      <div
                        className={`max-w-[80%] rounded-2xl px-3.5 py-2 text-xs ${
                          mine
                            ? 'bg-[#198754] text-white'
                            : 'bg-[#071229] border border-[#D4AF37]/30 text-slate-100'
                        }`}
                      >
                        <div className="font-bold text-[10px] opacity-75 mb-0.5">
                          {m.senderName}
                        </div>
                        <div>{m.text}</div>
                      </div>
                    </div>
                  );
                })
              )}
            </div>

            <form onSubmit={handleSendChat} className="pt-3 border-t border-white/10 flex gap-2">
              <label htmlFor="customer-chat-msg" className="sr-only">
                Support Chat Message
              </label>
              <input
                id="customer-chat-msg"
                name="chatMessage"
                type="text"
                placeholder="Type a message..."
                value={chatText}
                onChange={(e) => setChatText(e.target.value)}
                className="flex-1 rounded-xl bg-[#071229] border border-white/15 px-3.5 py-2 text-xs text-white focus:border-[#D4AF37] outline-none"
              />
              <button
                type="submit"
                disabled={sendingChat}
                className="rounded-xl bg-[#D4AF37] text-[#071229] px-3.5 py-2 font-bold"
              >
                <Send className="w-4 h-4" />
              </button>
            </form>
          </div>
        </div>
      </main>
    </div>
  );
}
