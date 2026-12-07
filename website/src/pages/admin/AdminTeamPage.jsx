import { useEffect, useState } from 'react';
import { BadgeCheck, CreditCard, DollarSign, Plus, Printer, Users } from 'lucide-react';
import { QRCodeSVG } from 'qrcode.react';
import { EmptyState, Modal, StatusBadge } from '../../components/CommonUI';
import { useToast } from '../../context/ToastContext';
import {
  payWorkerSalary,
  saveWorker,
  subscribeCollection,
  subscribeDoc,
} from '../../services/farmService';
import { formatLkr, mapFirestoreError } from '../../utils/farmHelpers';

export default function AdminTeamPage() {
  const { showSuccess, showError } = useToast();
  const [workers, setWorkers] = useState([]);
  const [groups, setGroups] = useState([]);
  const [settings, setSettings] = useState(null);
  const [addOpen, setAddOpen] = useState(false);
  const [idCardWorker, setIdCardWorker] = useState(null);

  const [form, setForm] = useState({
    name: '',
    nic: '',
    phone: '',
    role: 'Collector',
    monthlySalary: 45000,
  });

  useEffect(() => {
    const unsubs = [
      subscribeCollection('workers', setWorkers),
      subscribeCollection('labor_groups', setGroups),
      subscribeDoc(['farm_settings', 'main_settings'], setSettings),
    ];
    return () => unsubs.forEach((u) => u());
  }, []);

  const currentMonthYear = new Date().toLocaleDateString('en-US', {
    month: 'long',
    year: 'numeric',
  });

  const handleAddWorker = async (e) => {
    e.preventDefault();
    try {
      await saveWorker(form, workers.length);
      showSuccess(`Registered worker ${form.name}`);
      setAddOpen(false);
      setForm({ name: '', nic: '', phone: '', role: 'Collector', monthlySalary: 45000 });
    } catch (err) {
      showError(mapFirestoreError(err));
    }
  };

  const handlePay = async (worker) => {
    try {
      await payWorkerSalary(worker, currentMonthYear);
      showSuccess(`Paid ${formatLkr(worker.monthlySalary, 0)} to ${worker.name}`);
    } catch (err) {
      showError(mapFirestoreError(err));
    }
  };

  const companyName = settings?.companyName || 'Wimalasooriya Farms (Pvt) Ltd';
  const address = settings?.address || 'Kurunegala, Sri Lanka';
  const hotline = settings?.contactNumber || '+94 77 123 4567';

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-extrabold text-white">
            Team, Labor &amp; Digital Worker ID Cards
          </h1>
          <p className="text-sm text-slate-400">
            {workers.length} staff members &bull; {groups.length} labor groups &bull; One-click payroll &amp; CR80 QR ID cards.
          </p>
        </div>

        <button
          type="button"
          onClick={() => setAddOpen(true)}
          className="inline-flex items-center gap-2 rounded-xl bg-[#D4AF37] text-[#071229] font-extrabold px-4 py-2.5 text-xs"
        >
          <Plus className="w-4 h-4" />
          Add Worker
        </button>
      </div>

      {workers.length === 0 ? (
        <EmptyState icon={Users} title="No Workers Registered" />
      ) : (
        <div className="grid md:grid-cols-2 lg:grid-cols-3 gap-4">
          {workers.map((w) => {
            const paidThisMonth = w.lastPaidMonth === currentMonthYear;
            return (
              <div key={w.id} className="gold-card rounded-2xl p-5 space-y-3">
                <div className="flex items-start justify-between gap-2">
                  <div>
                    <h3 className="text-base font-bold text-white">{w.name}</h3>
                    <p className="text-xs text-[#E5B842] font-semibold">
                      {w.role} &bull; {w.workerId || w.id}
                    </p>
                  </div>
                  <StatusBadge status={paidThisMonth ? 'Paid' : 'Due'} />
                </div>

                <div className="text-xs text-slate-300 space-y-1">
                  <div>Phone: {w.phone || '—'}</div>
                  <div>NIC: {w.nic || '—'}</div>
                  <div>Team: {w.groupName || 'Main'}</div>
                  <div className="font-bold text-white">
                    Salary: {formatLkr(w.monthlySalary, 0)} / month
                  </div>
                </div>

                <div className="flex gap-2 pt-2 border-t border-white/10">
                  <button
                    type="button"
                    onClick={() => handlePay(w)}
                    className="flex-1 inline-flex items-center justify-center gap-1 rounded-xl bg-[#198754] hover:bg-[#22C55E] text-white font-bold py-2 text-xs"
                  >
                    <DollarSign className="w-3.5 h-3.5" />
                    Pay {currentMonthYear.split(' ')[0]}
                  </button>
                  <button
                    type="button"
                    onClick={() => setIdCardWorker(w)}
                    className="inline-flex items-center gap-1 rounded-xl border border-[#D4AF37]/50 text-[#E5B842] px-3 py-2 text-xs font-bold"
                  >
                    <CreditCard className="w-3.5 h-3.5" />
                    ID Card
                  </button>
                </div>
              </div>
            );
          })}
        </div>
      )}

      <Modal open={addOpen} onClose={() => setAddOpen(false)} title="Register Farm Worker">
        <form onSubmit={handleAddWorker} className="space-y-3.5">
          <div>
            <label htmlFor="team-worker-name" className="sr-only">
              Full Name
            </label>
            <input
              id="team-worker-name"
              name="workerName"
              type="text"
              required
              placeholder="Full Name *"
              value={form.name}
              onChange={(e) => setForm({ ...form, name: e.target.value })}
              className="w-full rounded-xl bg-[#071229] border border-white/15 px-3.5 py-2.5 text-sm text-white"
            />
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div>
              <label htmlFor="team-worker-role" className="sr-only">
                Role
              </label>
              <select
                id="team-worker-role"
                name="workerRole"
                value={form.role}
                onChange={(e) => setForm({ ...form, role: e.target.value })}
                className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2.5 text-sm text-white"
              >
                {['Collector', 'Driver', 'Supervisor', 'Manager'].map((r) => (
                  <option key={r} value={r}>
                    {r}
                  </option>
                ))}
              </select>
            </div>
            <div>
              <label htmlFor="team-worker-salary" className="sr-only">
                Monthly Salary LKR
              </label>
              <input
                id="team-worker-salary"
                name="monthlySalary"
                type="number"
                min={0}
                required
                placeholder="Monthly Salary (LKR)"
                value={form.monthlySalary}
                onChange={(e) => setForm({ ...form, monthlySalary: Number(e.target.value) })}
                className="w-full rounded-xl bg-[#071229] border border-white/15 px-3 py-2.5 text-sm text-white"
              />
            </div>
          </div>
          <div>
            <label htmlFor="team-worker-nic" className="sr-only">
              NIC Number
            </label>
            <input
              id="team-worker-nic"
              name="workerNic"
              type="text"
              placeholder="NIC Number"
              value={form.nic}
              onChange={(e) => setForm({ ...form, nic: e.target.value })}
              className="w-full rounded-xl bg-[#071229] border border-white/15 px-3.5 py-2.5 text-sm text-white"
            />
          </div>
          <div>
            <label htmlFor="team-worker-phone" className="sr-only">
              Phone Number
            </label>
            <input
              id="team-worker-phone"
              name="workerPhone"
              type="tel"
              placeholder="Phone Number"
              value={form.phone}
              onChange={(e) => setForm({ ...form, phone: e.target.value })}
              className="w-full rounded-xl bg-[#071229] border border-white/15 px-3.5 py-2.5 text-sm text-white"
            />
          </div>
          <button type="submit" className="w-full rounded-xl bg-[#D4AF37] text-[#071229] font-extrabold py-2.5 text-sm">
            Save Worker
          </button>
        </form>
      </Modal>

      {/* Printable Digital Worker ID Card Preview matching worker_id_card_preview.dart */}
      <Modal
        open={Boolean(idCardWorker)}
        onClose={() => setIdCardWorker(null)}
        title="Digital Worker ID Card Preview"
        maxWidth="max-w-md"
      >
        {idCardWorker && (
          <div className="flex flex-col items-center gap-4">
            <div className="w-[300px] rounded-2xl overflow-hidden border-2 border-[#D4AF37] bg-gradient-to-b from-[#0B1B3D] to-[#071229] text-white shadow-2xl">
              <div className="bg-[#0B3D2E] px-4 py-3 flex items-center gap-3 border-b border-[#D4AF37]/40">
                <img
                  src="/logo.png"
                  alt="Logo"
                  className="w-10 h-10 rounded-full border border-[#D4AF37] object-cover"
                />
                <div className="min-w-0">
                  <div className="text-[11px] font-extrabold uppercase tracking-wider text-[#E5B842] truncate">
                    {companyName}
                  </div>
                  <div className="text-[10px] font-bold tracking-widest text-white/90">
                    EMPLOYEE IDENTITY CARD
                  </div>
                </div>
              </div>

              <div className="p-5 text-center space-y-2">
                <div className="w-16 h-16 mx-auto rounded-full bg-[#16264C] border-2 border-[#D4AF37] flex items-center justify-center text-2xl font-extrabold text-[#E5B842]">
                  {idCardWorker.name?.[0]?.toUpperCase() || 'W'}
                </div>
                <div className="text-base font-extrabold tracking-wide uppercase">
                  {idCardWorker.name}
                </div>
                <div className="inline-flex items-center gap-1 px-3 py-0.5 rounded-full bg-[#D4AF37] text-[#071229] text-[10px] font-extrabold uppercase">
                  <BadgeCheck className="w-3 h-3" />
                  {idCardWorker.role}
                </div>
                <div className="text-xs text-slate-300 space-y-0.5 pt-1">
                  <div>
                    <strong>EMP ID:</strong> {idCardWorker.workerId || idCardWorker.id}
                  </div>
                  {idCardWorker.nic && (
                    <div>
                      <strong>NIC:</strong> {idCardWorker.nic}
                    </div>
                  )}
                  <div>
                    <strong>Team:</strong> {idCardWorker.groupName || 'Main'}
                  </div>
                </div>

                <div className="pt-3 flex flex-col items-center">
                  <div className="bg-white p-2.5 rounded-xl">
                    <QRCodeSVG
                      size={110}
                      value={
                        idCardWorker.qrPayload ||
                        JSON.stringify({
                          empId: idCardWorker.workerId || idCardWorker.id,
                          name: idCardWorker.name,
                          nic: idCardWorker.nic || '',
                          role: idCardWorker.role,
                          group: idCardWorker.groupName || 'Unassigned',
                          phone: idCardWorker.phone || '',
                        })
                      }
                    />
                  </div>
                  <span className="text-[10px] text-slate-400 mt-1.5">
                    Scan to Verify Official Credentials
                  </span>
                </div>
              </div>

              <div className="bg-[#0B1B3D] border-t border-white/10 px-4 py-2.5 text-center text-[9px] text-slate-300">
                <div>Authorized by {companyName}</div>
                <div className="text-[#E5B842]">
                  {address} &bull; Hotline: {hotline}
                </div>
              </div>
            </div>

            <button
              type="button"
              onClick={() => window.print()}
              className="no-print inline-flex items-center gap-2 rounded-xl bg-[#D4AF37] text-[#071229] font-extrabold px-5 py-2.5 text-xs"
            >
              <Printer className="w-4 h-4" />
              Print Worker ID Card
            </button>
          </div>
        )}
      </Modal>
    </div>
  );
}
