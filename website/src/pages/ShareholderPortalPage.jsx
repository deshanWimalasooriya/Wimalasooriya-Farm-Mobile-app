import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import {
  Clock,
  DollarSign,
  Home,
  LogOut,
  MessageSquare,
  PieChart,
  Send,
  ShieldAlert,
  TrendingUp,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { useToast } from '../context/ToastContext';
import { StatusBadge } from '../components/CommonUI';
import {
  addDoc,
  collection,
  ensureParticipantChat,
  orderBy,
  sendSupportMessage,
  serverTimestamp,
  subscribeCollection,
  subscribeDoc,
  where,
} from '../services/farmService';
import { formatDateTime, formatInt, formatLkr, mapFirestoreError, parseDate } from '../utils/farmHelpers';
import { db } from '../config/firebase';

export default function ShareholderPortalPage() {
  const { userProfile, firebaseUser, logout } = useAuth();
  const { showSuccess, showError } = useToast();

  const [holder, setHolder] = useState(null);
  const [equityConfig, setEquityConfig] = useState(null);
  const [profitLogs, setProfitLogs] = useState([]);
  const [payouts, setPayouts] = useState([]);
  const [requests, setRequests] = useState([]);
  const [messages, setMessages] = useState([]);

  const [reqType, setReqType] = useState('buy_more');
  const [reqShares, setReqShares] = useState(100);
  const [reqNote, setReqNote] = useState('');
  const [submittingReq, setSubmittingReq] = useState(false);

  const [chatText, setChatText] = useState('');
  const [sendingChat, setSendingChat] = useState(false);

  const uid = firebaseUser?.uid || '';
  const chatId = uid ? `shareholder_${uid}` : '';

  useEffect(() => {
    if (!uid) return undefined;
    const unsubs = [
      subscribeDoc(['shareholders', uid], setHolder),
      subscribeDoc(['farm_settings', 'equity'], setEquityConfig),
      subscribeCollection('monthly_profit_logs', (list) => {
        list.sort(
          (a, b) =>
            (parseDate(b.confirmedAt)?.getTime() || 0) -
            (parseDate(a.confirmedAt)?.getTime() || 0)
        );
        setProfitLogs(list);
      }),
      subscribeCollection(
        'dividend_payouts',
        setPayouts,
        () => {},
        [where('shareholderUid', '==', uid)]
      ),
      subscribeCollection(
        'share_requests',
        (list) => {
          list.sort(
            (a, b) =>
              (parseDate(b.createdAt)?.getTime() || 0) -
              (parseDate(a.createdAt)?.getTime() || 0)
          );
          setRequests(list);
        },
        () => {},
        [where('shareholderUid', '==', uid)]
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
  }, [uid, chatId]);

  const handleSendChat = async (e) => {
    e.preventDefault();
    if (!chatText.trim() || !uid) return;
    setSendingChat(true);
    try {
      await ensureParticipantChat({
        uid,
        name: holder?.name || userProfile?.name || 'Shareholder',
        category: 'shareholder',
      });
      await sendSupportMessage({
        chatId,
        senderId: uid,
        senderName: holder?.name || userProfile?.name || 'Shareholder',
        senderRole: 'shareholder',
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

  const handleSubmitShareRequest = async (e) => {
    e.preventDefault();
    if (!db || !holder) return;
    setSubmittingReq(true);
    try {
      const sharePrice = Number(equityConfig?.sharePriceLkr || 100);
      await addDoc(collection(db, 'share_requests'), {
        shareholderUid: uid,
        shareholderName: holder.name || userProfile?.name || 'Shareholder',
        requestType: reqType,
        requestedShares: Math.max(1, Math.floor(Number(reqShares))),
        estimatedValueLkr: Math.max(1, Math.floor(Number(reqShares))) * sharePrice,
        note: reqNote.trim(),
        status: 'pending',
        adminResponseNote: '',
        createdAt: serverTimestamp(),
      });
      showSuccess('Share request submitted for Admin approval.');
      setReqNote('');
    } catch (err) {
      showError(mapFirestoreError(err));
    } finally {
      setSubmittingReq(false);
    }
  };

  const totalShares = Number(equityConfig?.totalShares || 50000);
  const ownedShares = Number(holder?.sharesOwned || 0);
  const ownershipPct = totalShares > 0 ? (ownedShares / totalShares) * 100 : 0;
  const userStatus = String(userProfile?.status || '').toLowerCase();
  const isApproved = Boolean(holder && holder.status === 'active');

  return (
    <div className="min-h-screen">
      <header className="sticky top-0 z-30 border-b border-[#D4AF37]/25 bg-[#071229]/90 backdrop-blur-lg">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 h-16 flex items-center justify-between gap-4">
          <div className="flex items-center gap-3">
            <img
              src="/logo.png"
              alt="Logo"
              className="w-9 h-9 rounded-full border border-[#D4AF37] object-cover"
            />
            <div>
              <div className="text-sm font-extrabold text-white">
                {holder?.name || userProfile?.name || 'Shareholder Account'}
              </div>
              <div className="text-[11px] text-[#E5B842]">
                Wimalasooriya Farms &bull; Investor Portal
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
        {!isApproved ? (
          <div className="grid lg:grid-cols-12 gap-6 items-start">
            <div className="lg:col-span-7 gold-card rounded-3xl p-8 space-y-4">
              {userStatus === 'rejected' ? (
                <>
                  <div className="w-12 h-12 rounded-2xl bg-red-500/15 border border-red-500/40 flex items-center justify-center text-red-400">
                    <ShieldAlert className="w-6 h-6" />
                  </div>
                  <h2 className="text-2xl font-extrabold text-white">
                    Registration Not Approved
                  </h2>
                  <p className="text-sm text-slate-300 leading-relaxed">
                    Your investor application was marked as rejected by Administration. Please reach
                    out via Investor Support Chat if you need assistance.
                  </p>
                </>
              ) : (
                <>
                  <div className="w-12 h-12 rounded-2xl bg-[#D4AF37]/15 border border-[#D4AF37]/40 flex items-center justify-center text-[#E5B842]">
                    <Clock className="w-6 h-6" />
                  </div>
                  <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-amber-500/15 border border-amber-500/40 text-amber-300 text-xs font-bold">
                    PENDING ADMIN VERIFICATION
                  </div>
                  <h2 className="text-2xl font-extrabold text-white">
                    Awaiting Shareholder Approval
                  </h2>
                  <p className="text-sm text-slate-300 leading-relaxed">
                    Thank you for registering with Wimalasooriya Farms! Once an Administrator reviews
                    and approves your account in the Admin Command Center, your equity portfolio and
                    dividend statements will unlock automatically in real time.
                  </p>
                </>
              )}
            </div>

            <div className="lg:col-span-5 gold-card rounded-2xl p-6 flex flex-col h-[420px]">
              <div className="flex items-center gap-2 pb-3 border-b border-white/10">
                <MessageSquare className="w-5 h-5 text-[#E5B842]" />
                <div>
                  <h3 className="text-base font-bold text-white">Investor Relations Support</h3>
                  <p className="text-[11px] text-slate-400">Message Admin directly</p>
                </div>
              </div>
              <div className="flex-1 overflow-y-auto py-3 space-y-2.5">
                {messages.length === 0 ? (
                  <p className="text-xs text-slate-400 text-center pt-10">
                    No messages yet. Ask about onboarding or share allocations.
                  </p>
                ) : (
                  messages.map((m) => {
                    const mine = m.senderId === uid;
                    return (
                      <div key={m.id} className={`flex ${mine ? 'justify-end' : 'justify-start'}`}>
                        <div
                          className={`max-w-[80%] rounded-2xl px-3.5 py-2 text-xs ${
                            mine
                              ? 'bg-[#D4AF37] text-[#071229] font-medium'
                              : 'bg-[#071229] border border-white/15 text-slate-100'
                          }`}
                        >
                          <div className="font-bold text-[10px] opacity-75 mb-0.5">{m.senderName}</div>
                          <div>{m.text}</div>
                        </div>
                      </div>
                    );
                  })
                )}
              </div>
              <form onSubmit={handleSendChat} className="pt-3 border-t border-white/10 flex gap-2">
                <label htmlFor="shareholder-pending-chat" className="sr-only">
                  Message Investor Desk
                </label>
                <input
                  id="shareholder-pending-chat"
                  name="pendingChatMessage"
                  type="text"
                  placeholder="Message investor desk..."
                  value={chatText}
                  onChange={(e) => setChatText(e.target.value)}
                  className="flex-1 rounded-xl bg-[#071229] border border-white/15 px-3.5 py-2 text-xs text-white"
                />
                <button type="submit" disabled={sendingChat} className="rounded-xl bg-[#D4AF37] text-[#071229] px-3.5 py-2">
                  <Send className="w-4 h-4" />
                </button>
              </form>
            </div>
          </div>
        ) : (
          <>
            {/* Unlocked Shareholder Portfolio KPIs */}
            <div className="grid sm:grid-cols-2 lg:grid-cols-4 gap-4">
              <div className="gold-card rounded-2xl p-5">
                <div className="text-xs text-slate-400 font-semibold uppercase">Shares Owned</div>
                <div className="text-2xl font-extrabold text-[#E5B842] mt-2 tabular-nums">
                  {formatInt(ownedShares)}
                </div>
                <div className="text-xs text-slate-400 mt-1">
                  Cert: {holder.certificateNo || 'Pending Allocation'}
                </div>
              </div>
              <div className="gold-card rounded-2xl p-5">
                <div className="text-xs text-slate-400 font-semibold uppercase">Ownership Share</div>
                <div className="text-2xl font-extrabold text-white mt-2 tabular-nums">
                  {ownershipPct.toFixed(2)}%
                </div>
                <div className="text-xs text-slate-400 mt-1">
                  Invested: {formatLkr(holder.totalInvestedLkr)}
                </div>
              </div>
              <div className="gold-card rounded-2xl p-5">
                <div className="text-xs text-slate-400 font-semibold uppercase">Unpaid Dividends</div>
                <div className="text-2xl font-extrabold text-emerald-400 mt-2 tabular-nums">
                  {formatLkr(holder.unpaidDividendBalanceLkr)}
                </div>
                <div className="text-xs text-slate-400 mt-1">
                  Min payout threshold: {formatLkr(equityConfig?.minDividendPayoutLkr || 5000)}
                </div>
              </div>
              <div className="gold-card rounded-2xl p-5">
                <div className="text-xs text-slate-400 font-semibold uppercase">Total Paid Out</div>
                <div className="text-2xl font-extrabold text-white mt-2 tabular-nums">
                  {formatLkr(holder.totalDividendsPaidLkr)}
                </div>
                <div className="text-xs text-slate-400 mt-1">
                  Total earned: {formatLkr(holder.totalDividendsEarnedLkr)}
                </div>
              </div>
            </div>

            <div className="grid lg:grid-cols-12 gap-6">
              {/* Profit Logs & Payouts */}
              <div className="lg:col-span-7 space-y-6">
                <div className="gold-card rounded-2xl p-6 space-y-4">
                  <div className="flex items-center gap-2">
                    <TrendingUp className="w-5 h-5 text-emerald-400" />
                    <h2 className="text-lg font-bold text-white">Confirmed Profit Distributions</h2>
                  </div>
                  {profitLogs.length === 0 ? (
                    <p className="text-xs text-slate-400">No profit distributions published yet.</p>
                  ) : (
                    <div className="space-y-2.5 max-h-60 overflow-y-auto">
                      {profitLogs.map((log) => (
                        <div
                          key={log.id}
                          className="rounded-xl bg-[#071229]/75 border border-white/10 p-3.5 flex items-center justify-between gap-3"
                        >
                          <div>
                            <div className="text-sm font-bold text-white">
                              {log.periodLabel || log.id}
                            </div>
                            <div className="text-xs text-slate-400">
                              Confirmed Profit: {formatLkr(log.confirmedProfit)} &bull; Pool:{' '}
                              {formatLkr(log.totalAllocatedInvestorPayout)}
                            </div>
                          </div>
                          <StatusBadge status={log.status || 'confirmed'} />
                        </div>
                      ))}
                    </div>
                  )}
                </div>

                <div className="gold-card rounded-2xl p-6 space-y-4">
                  <div className="flex items-center gap-2">
                    <DollarSign className="w-5 h-5 text-[#E5B842]" />
                    <h2 className="text-lg font-bold text-white">My Dividend Payouts</h2>
                  </div>
                  {payouts.length === 0 ? (
                    <p className="text-xs text-slate-400">No cycle payouts recorded for your account yet.</p>
                  ) : (
                    <div className="space-y-2">
                      {payouts.map((p) => (
                        <div
                          key={p.id}
                          className="rounded-xl bg-[#071229]/75 border border-white/10 p-3 flex items-center justify-between text-xs"
                        >
                          <div>
                            <div className="font-bold text-white">{p.periodLabel}</div>
                            <div className="text-slate-400">
                              {p.sharesSnapshot} shares ({Number(p.ownershipPct || 0).toFixed(2)}%)
                            </div>
                          </div>
                          <div className="flex items-center gap-2.5">
                            <span className="font-bold text-emerald-400">
                              {formatLkr(p.payoutAmountLkr)}
                            </span>
                            <StatusBadge status={p.status} />
                          </div>
                        </div>
                      ))}
                    </div>
                  )}
                </div>
              </div>

              {/* Share Requests + Support Chat */}
              <div className="lg:col-span-5 space-y-6">
                <form onSubmit={handleSubmitShareRequest} className="gold-card rounded-2xl p-6 space-y-3.5">
                  <div className="flex items-center gap-2">
                    <PieChart className="w-5 h-5 text-[#E5B842]" />
                    <h2 className="text-base font-bold text-white">Submit Share Request</h2>
                  </div>
                  <div className="grid grid-cols-2 gap-3">
                    <div>
                      <label htmlFor="shareholder-req-type" className="sr-only">
                        Request Type
                      </label>
                      <select
                        id="shareholder-req-type"
                        name="requestType"
                        value={reqType}
                        onChange={(e) => setReqType(e.target.value)}
                        className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
                      >
                        <option value="buy_more">Buy More Shares</option>
                        <option value="buyback_exit">Buyback / Exit</option>
                      </select>
                    </div>
                    <div>
                      <label htmlFor="shareholder-req-shares" className="sr-only">
                        Requested Shares
                      </label>
                      <input
                        id="shareholder-req-shares"
                        name="requestedShares"
                        type="number"
                        min={1}
                        value={reqShares}
                        onChange={(e) => setReqShares(Number(e.target.value))}
                        className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
                      />
                    </div>
                  </div>
                  <div>
                    <label htmlFor="shareholder-req-note" className="sr-only">
                      Note for Admin
                    </label>
                    <input
                      id="shareholder-req-note"
                      name="requestNote"
                      type="text"
                      placeholder="Optional note for Admin..."
                      value={reqNote}
                      onChange={(e) => setReqNote(e.target.value)}
                      className="w-full rounded-xl bg-[#071229] border border-white/15 px-3.5 py-2 text-xs text-white"
                    />
                  </div>
                  <button
                    type="submit"
                    disabled={submittingReq}
                    className="w-full rounded-xl bg-[#D4AF37] text-[#071229] font-bold py-2.5 text-xs"
                  >
                    {submittingReq ? 'Submitting...' : 'Send Request to Admin'}
                  </button>

                  {requests.length > 0 && (
                    <div className="pt-2 space-y-1.5 max-h-32 overflow-y-auto">
                      {requests.map((r) => (
                        <div
                          key={r.id}
                          className="flex items-center justify-between text-[11px] bg-[#071229]/70 px-3 py-2 rounded-lg"
                        >
                          <span>
                            {r.requestType === 'buy_more' ? 'Buy' : 'Sell'} {r.requestedShares} sh &bull;{' '}
                            {formatDateTime(r.createdAt)}
                          </span>
                          <StatusBadge status={r.status} />
                        </div>
                      ))}
                    </div>
                  )}
                </form>

                <div className="gold-card rounded-2xl p-5 flex flex-col h-[340px]">
                  <div className="flex items-center gap-2 pb-2.5 border-b border-white/10">
                    <MessageSquare className="w-4 h-4 text-[#E5B842]" />
                    <h3 className="text-sm font-bold text-white">Investor Support Chat</h3>
                  </div>
                  <div className="flex-1 overflow-y-auto py-3 space-y-2">
                    {messages.map((m) => {
                      const mine = m.senderId === uid;
                      return (
                        <div key={m.id} className={`flex ${mine ? 'justify-end' : 'justify-start'}`}>
                          <div
                            className={`max-w-[82%] rounded-2xl px-3 py-1.5 text-xs ${
                              mine
                                ? 'bg-[#D4AF37] text-[#071229]'
                                : 'bg-[#071229] border border-white/15 text-slate-100'
                            }`}
                          >
                            <div className="font-bold text-[10px] opacity-75">{m.senderName}</div>
                            <div>{m.text}</div>
                          </div>
                        </div>
                      );
                    })}
                  </div>
                  <form onSubmit={handleSendChat} className="pt-2 border-t border-white/10 flex gap-2">
                    <label htmlFor="shareholder-chat-msg" className="sr-only">
                      Support Message
                    </label>
                    <input
                      id="shareholder-chat-msg"
                      name="chatMessage"
                      type="text"
                      placeholder="Type a message..."
                      value={chatText}
                      onChange={(e) => setChatText(e.target.value)}
                      className="flex-1 rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
                    />
                    <button type="submit" disabled={sendingChat} className="rounded-xl bg-[#D4AF37] text-[#071229] px-3 py-2">
                      <Send className="w-4 h-4" />
                    </button>
                  </form>
                </div>
              </div>
            </div>
          </>
        )}
      </main>
    </div>
  );
}
