import { useEffect, useMemo, useState } from 'react';
import { Download, Egg, PlusCircle, TrendingUp } from 'lucide-react';
import { StatCard, StatusBadge } from '../../components/CommonUI';
import { useAuth } from '../../context/AuthContext';
import { useToast } from '../../context/ToastContext';
import {
  addDoc,
  collection,
  recordEggSale,
  recordExpenseTransaction,
  serverTimestamp,
  subscribeCollection,
  subscribeDoc,
} from '../../services/farmService';
import {
  exportCsv,
  formatDateTime,
  formatInt,
  formatLkr,
  mapFirestoreError,
  parseDate,
} from '../../utils/farmHelpers';
import { db } from '../../config/firebase';

export default function AdminFinancePage() {
  const { userProfile } = useAuth();
  const { showSuccess, showError } = useToast();

  const [tab, setTab] = useState('ledger'); // 'ledger' | 'dividends'
  const [ledger, setLedger] = useState([]);
  const [profitLogs, setProfitLogs] = useState([]);
  const [cycles, setCycles] = useState([]);
  const [payouts, setPayouts] = useState([]);
  const [vehicles, setVehicles] = useState([]);
  const [settings, setSettings] = useState(null);
  const [equityConfig, setEquityConfig] = useState(null);

  const [saleQty, setSaleQty] = useState(100);
  const [salePrice, setSalePrice] = useState(40);
  const [saleDesc, setSaleDesc] = useState('');

  const [expCategory, setExpCategory] = useState('Food & Meds');
  const [expAmount, setExpAmount] = useState('');
  const [expDesc, setExpDesc] = useState('');
  const [expVehicleId, setExpVehicleId] = useState('');
  const [expOdometer, setExpOdometer] = useState('');
  const [expPackets, setExpPackets] = useState(0);

  const [cycleLabel, setCycleLabel] = useState('');
  const [cycleProfit, setCycleProfit] = useState('');
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    const unsubs = [
      subscribeDoc(['farm_settings', 'main_settings'], (d) => {
        setSettings(d);
        if (d?.unitEggPrice) setSalePrice(Number(d.unitEggPrice));
      }),
      subscribeDoc(['farm_settings', 'equity'], setEquityConfig),
      subscribeCollection('vehicles', setVehicles),
      subscribeCollection('financial_ledger', (list) => {
        list.sort(
          (a, b) =>
            (parseDate(b.timestamp)?.getTime() || 0) -
            (parseDate(a.timestamp)?.getTime() || 0)
        );
        setLedger(list);
      }),
      subscribeCollection('monthly_profit_logs', (list) => {
        list.sort(
          (a, b) =>
            (parseDate(b.confirmedAt)?.getTime() || 0) -
            (parseDate(a.confirmedAt)?.getTime() || 0)
        );
        setProfitLogs(list);
      }),
      subscribeCollection('dividend_cycles', (list) => {
        list.sort(
          (a, b) =>
            (parseDate(b.declaredAt)?.getTime() || 0) -
            (parseDate(a.declaredAt)?.getTime() || 0)
        );
        setCycles(list);
      }),
      subscribeCollection('dividend_payouts', setPayouts),
    ];
    return () => unsubs.forEach((u) => u());
  }, []);

  const totals = useMemo(() => {
    let income = 0;
    let expense = 0;
    ledger.forEach((tx) => {
      if (tx.type === 'income') income += Number(tx.amount || 0);
      if (tx.type === 'expense') expense += Number(tx.amount || 0);
    });
    return { income, expense, net: income - expense };
  }, [ledger]);

  const handleEggSale = async (e) => {
    e.preventDefault();
    setBusy(true);
    try {
      await recordEggSale({
        eggQuantity: saleQty,
        unitPrice: salePrice,
        saleDescription: saleDesc,
        loggedBy: userProfile?.name || 'Admin Web',
      });
      showSuccess(`Recorded egg sale (${formatInt(saleQty)} eggs).`);
      setSaleDesc('');
    } catch (err) {
      showError(mapFirestoreError(err));
    } finally {
      setBusy(false);
    }
  };

  const handleExpense = async (e) => {
    e.preventDefault();
    setBusy(true);
    try {
      const selectedV = vehicles.find((v) => v.id === expVehicleId);
      await recordExpenseTransaction({
        category: expCategory,
        amount: expAmount,
        description: expDesc,
        vehicleId: selectedV?.id || null,
        regNumber: selectedV?.regNumber || null,
        odometer: expOdometer || null,
        feedType: expCategory === 'Food & Meds' ? 'feed' : null,
        packetCount: expPackets,
      });
      showSuccess(`Expense recorded under ${expCategory}.`);
      setExpAmount('');
      setExpDesc('');
    } catch (err) {
      showError(mapFirestoreError(err));
    } finally {
      setBusy(false);
    }
  };

  const handleDeclareCycle = async (e) => {
    e.preventDefault();
    if (!db) return;
    setBusy(true);
    try {
      const profit = Number(cycleProfit || 0);
      const poolPct = Number(equityConfig?.investorPoolPercent || 20);
      const totalShares = Number(equityConfig?.totalShares || 50000);
      const investorPayout = profit * (poolPct / 100);
      const divPerShare = totalShares > 0 ? investorPayout / totalShares : 0;

      await addDoc(collection(db, 'dividend_cycles'), {
        periodLabel: cycleLabel.trim(),
        grossRevenue: totals.income,
        operatingExpenses: totals.expense,
        directorSalary: 0,
        retainedReserve: 0,
        taxAndAuditProvision: 0,
        distributableProfit: profit,
        investorPoolPercent: poolPct,
        investorPoolPayout: investorPayout,
        dividendPerShare: divPerShare,
        status: 'declared',
        declaredAt: serverTimestamp(),
        declaredBy: userProfile?.name || 'Admin',
      });
      showSuccess(`Dividend cycle "${cycleLabel}" declared.`);
      setCycleLabel('');
      setCycleProfit('');
    } catch (err) {
      showError(mapFirestoreError(err));
    } finally {
      setBusy(false);
    }
  };

  const handleExportCsv = () => {
    exportCsv(
      `wimalasooriya_ledger_${new Date().toISOString().slice(0, 10)}.csv`,
      ['Date', 'Type', 'Category', 'Description', 'Amount (LKR)'],
      ledger.map((tx) => [
        formatDateTime(tx.timestamp),
        tx.type,
        tx.category,
        tx.description,
        Number(tx.amount || 0).toFixed(2),
      ])
    );
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-extrabold text-white">
            Finance, Ledger &amp; Dividend Cycles
          </h1>
          <p className="text-sm text-slate-400">
            Track farm revenue, operational expenses, profit logs, and shareholder dividend cycles.
          </p>
        </div>
        <div className="flex gap-2">
          <button
            type="button"
            onClick={() => setTab('ledger')}
            className={`px-4 py-2 rounded-xl text-xs font-bold ${
              tab === 'ledger'
                ? 'bg-[#D4AF37] text-[#071229]'
                : 'border border-white/15 text-slate-300'
            }`}
          >
            Financial Ledger
          </button>
          <button
            type="button"
            onClick={() => setTab('dividends')}
            className={`px-4 py-2 rounded-xl text-xs font-bold ${
              tab === 'dividends'
                ? 'bg-[#D4AF37] text-[#071229]'
                : 'border border-white/15 text-slate-300'
            }`}
          >
            Profit Logs &amp; Dividends
          </button>
          <button
            type="button"
            onClick={handleExportCsv}
            className="inline-flex items-center gap-1.5 px-4 py-2 rounded-xl bg-[#0B3D2E] border border-emerald-500/40 text-emerald-300 text-xs font-bold"
          >
            <Download className="w-3.5 h-3.5" />
            Export CSV
          </button>
        </div>
      </div>

      <div className="grid sm:grid-cols-3 gap-4">
        <StatCard label="Total Income" value={formatLkr(totals.income)} accent="emerald" />
        <StatCard label="Total Expenses" value={formatLkr(totals.expense)} accent="red" />
        <StatCard
          label="Net Farm Profit"
          value={formatLkr(totals.net)}
          sub={`Default Egg Rate: ${formatLkr(settings?.unitEggPrice || 40)}`}
          accent="gold"
        />
      </div>

      {tab === 'ledger' ? (
        <>
          <div className="grid lg:grid-cols-2 gap-6">
            <form onSubmit={handleEggSale} className="gold-card rounded-2xl p-5 space-y-3.5">
              <h3 className="text-sm font-bold text-white flex items-center gap-2">
                <Egg className="w-4 h-4 text-[#E5B842]" />
                Record Direct Egg Sale
              </h3>
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label htmlFor="fin-sale-qty" className="sr-only">
                    Egg Quantity
                  </label>
                  <input
                    id="fin-sale-qty"
                    name="saleQuantity"
                    type="number"
                    min={1}
                    required
                    value={saleQty}
                    onChange={(e) => setSaleQty(Number(e.target.value))}
                    placeholder="Egg quantity"
                    className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
                  />
                </div>
                <div>
                  <label htmlFor="fin-sale-price" className="sr-only">
                    Unit Price LKR
                  </label>
                  <input
                    id="fin-sale-price"
                    name="saleUnitPrice"
                    type="number"
                    step="0.01"
                    min={1}
                    required
                    value={salePrice}
                    onChange={(e) => setSalePrice(Number(e.target.value))}
                    placeholder="Unit price (LKR)"
                    className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
                  />
                </div>
              </div>
              <div>
                <label htmlFor="fin-sale-desc" className="sr-only">
                  Sale Note
                </label>
                <input
                  id="fin-sale-desc"
                  name="saleDescription"
                  type="text"
                  value={saleDesc}
                  onChange={(e) => setSaleDesc(e.target.value)}
                  placeholder="Customer / batch note (optional)"
                  className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
                />
              </div>
              <button
                type="submit"
                disabled={busy}
                className="w-full rounded-xl bg-[#198754] hover:bg-[#22C55E] text-white font-bold py-2.5 text-xs"
              >
                Record Income ({formatLkr(saleQty * salePrice)})
              </button>
            </form>

            <form onSubmit={handleExpense} className="gold-card rounded-2xl p-5 space-y-3.5">
              <h3 className="text-sm font-bold text-white flex items-center gap-2">
                <PlusCircle className="w-4 h-4 text-red-400" />
                Record Farm Expense
              </h3>
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label htmlFor="fin-exp-category" className="sr-only">
                    Expense Category
                  </label>
                  <select
                    id="fin-exp-category"
                    name="expenseCategory"
                    value={expCategory}
                    onChange={(e) => setExpCategory(e.target.value)}
                    className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
                  >
                    <option value="Food & Meds">Food &amp; Meds</option>
                    <option value="Maintenance">Maintenance</option>
                    <option value="Other">Other</option>
                  </select>
                </div>
                <div>
                  <label htmlFor="fin-exp-amount" className="sr-only">
                    Expense Amount LKR
                  </label>
                  <input
                    id="fin-exp-amount"
                    name="expenseAmount"
                    type="number"
                    step="0.01"
                    min={1}
                    required
                    value={expAmount}
                    onChange={(e) => setExpAmount(e.target.value)}
                    placeholder="Amount (LKR) *"
                    className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
                  />
                </div>
              </div>
              {expCategory === 'Maintenance' && (
                <div className="grid grid-cols-2 gap-3">
                  <div>
                    <label htmlFor="fin-exp-vehicle" className="sr-only">
                      Maintenance Vehicle
                    </label>
                    <select
                      id="fin-exp-vehicle"
                      name="expenseVehicle"
                      value={expVehicleId}
                      onChange={(e) => setExpVehicleId(e.target.value)}
                      className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
                    >
                      <option value="">Factory / General</option>
                      {vehicles.map((v) => (
                        <option key={v.id} value={v.id}>
                          {v.regNumber}
                        </option>
                      ))}
                    </select>
                  </div>
                  <div>
                    <label htmlFor="fin-exp-odometer" className="sr-only">
                      Odometer km
                    </label>
                    <input
                      id="fin-exp-odometer"
                      name="expenseOdometer"
                      type="number"
                      value={expOdometer}
                      onChange={(e) => setExpOdometer(e.target.value)}
                      placeholder="Odometer (km)"
                      className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
                    />
                  </div>
                </div>
              )}
              {expCategory === 'Food & Meds' && (
                <div>
                  <label htmlFor="fin-exp-packets" className="sr-only">
                    Feed Packets Count
                  </label>
                  <input
                    id="fin-exp-packets"
                    name="expensePackets"
                    type="number"
                    min={0}
                    value={expPackets}
                    onChange={(e) => setExpPackets(Number(e.target.value))}
                    placeholder="Feed packets to add to stock"
                    className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
                  />
                </div>
              )}
              <div>
                <label htmlFor="fin-exp-desc" className="sr-only">
                  Expense Description
                </label>
                <input
                  id="fin-exp-desc"
                  name="expenseDescription"
                  type="text"
                  required
                  value={expDesc}
                  onChange={(e) => setExpDesc(e.target.value)}
                  placeholder="Expense description *"
                  className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
                />
              </div>
              <button
                type="submit"
                disabled={busy}
                className="w-full rounded-xl border border-red-500/50 text-red-300 hover:bg-red-500/10 font-bold py-2.5 text-xs"
              >
                Save Expense Entry
              </button>
            </form>
          </div>

          <div className="gold-card rounded-2xl p-5 overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead>
                <tr className="border-b border-white/10 text-slate-400 uppercase">
                  <th className="py-2.5 pr-4">Date</th>
                  <th className="py-2.5 pr-4">Category</th>
                  <th className="py-2.5 pr-4">Description</th>
                  <th className="py-2.5 text-right">Amount</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-white/5">
                {ledger.slice(0, 40).map((tx) => (
                  <tr key={tx.id}>
                    <td className="py-3 pr-4 text-slate-400 whitespace-nowrap">
                      {formatDateTime(tx.timestamp)}
                    </td>
                    <td className="py-3 pr-4">
                      <StatusBadge status={tx.category} />
                    </td>
                    <td className="py-3 pr-4 text-slate-200">{tx.description}</td>
                    <td
                      className={`py-3 text-right font-bold tabular-nums ${
                        tx.type === 'income' ? 'text-emerald-400' : 'text-red-400'
                      }`}
                    >
                      {tx.type === 'income' ? '+' : '-'} {formatLkr(tx.amount)}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </>
      ) : (
        <div className="grid lg:grid-cols-12 gap-6">
          <form onSubmit={handleDeclareCycle} className="lg:col-span-4 gold-card rounded-2xl p-5 space-y-3.5">
            <h3 className="text-sm font-bold text-white flex items-center gap-2">
              <TrendingUp className="w-4 h-4 text-[#E5B842]" />
              Declare Dividend Cycle
            </h3>
            <label htmlFor="fin-cycle-label" className="sr-only">
              Dividend Cycle Period Label
            </label>
            <input
              id="fin-cycle-label"
              name="cycleLabel"
              type="text"
              required
              placeholder="Period Label (e.g. Q4 2026)"
              value={cycleLabel}
              onChange={(e) => setCycleLabel(e.target.value)}
              className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
            />
            <label htmlFor="fin-cycle-profit" className="sr-only">
              Distributable Profit LKR
            </label>
            <input
              id="fin-cycle-profit"
              name="cycleProfit"
              type="number"
              min={1}
              required
              placeholder="Distributable Profit (LKR)"
              value={cycleProfit}
              onChange={(e) => setCycleProfit(e.target.value)}
              className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2 text-xs text-white"
            />
            <button
              type="submit"
              disabled={busy}
              className="w-full rounded-xl bg-[#D4AF37] text-[#071229] font-extrabold py-2.5 text-xs"
            >
              Declare Cycle
            </button>
          </form>

          <div className="lg:col-span-8 space-y-6">
            <div className="gold-card rounded-2xl p-5 space-y-3">
              <h3 className="text-sm font-bold text-white">Confirmed Monthly / Quarterly Profit Logs</h3>
              {profitLogs.length === 0 ? (
                <p className="text-xs text-slate-400">No monthly profit logs recorded yet.</p>
              ) : (
                <div className="space-y-2 max-h-56 overflow-y-auto">
                  {profitLogs.map((p) => (
                    <div key={p.id} className="flex items-center justify-between text-xs bg-[#071229]/75 px-3.5 py-2.5 rounded-xl">
                      <div>
                        <span className="font-bold text-white">{p.periodLabel || p.id}</span>
                        <span className="text-slate-400"> &bull; Confirmed: {formatLkr(p.confirmedProfit)}</span>
                      </div>
                      <span className="font-bold text-emerald-400">
                        Pool: {formatLkr(p.totalAllocatedInvestorPayout)}
                      </span>
                    </div>
                  ))}
                </div>
              )}
            </div>

            <div className="gold-card rounded-2xl p-5 space-y-3">
              <h3 className="text-sm font-bold text-white">
                Dividend Cycles ({cycles.length}) &amp; Payouts ({payouts.length})
              </h3>
              <div className="space-y-2 max-h-56 overflow-y-auto">
                {cycles.map((c) => (
                  <div key={c.id} className="flex items-center justify-between text-xs bg-[#071229]/75 px-3.5 py-2.5 rounded-xl">
                    <div>
                      <span className="font-bold text-white">{c.periodLabel}</span>
                      <span className="text-slate-400"> &bull; Pool: {formatLkr(c.investorPoolPayout)}</span>
                    </div>
                    <StatusBadge status={c.status} />
                  </div>
                ))}
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
