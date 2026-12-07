import { useEffect, useState } from 'react';
import { Inbox, Mail, MapPin, MessageCircle, Phone } from 'lucide-react';
import { EmptyState, StatusBadge } from '../../components/CommonUI';
import { useToast } from '../../context/ToastContext';
import { subscribeCollection, updateWebInquiryStatus } from '../../services/farmService';
import { formatDateTime, mapFirestoreError, parseDate } from '../../utils/farmHelpers';

export default function AdminInquiriesPage() {
  const { showSuccess, showError } = useToast();
  const [inquiries, setInquiries] = useState([]);
  const [filter, setFilter] = useState('all');

  useEffect(() => {
    return subscribeCollection('web_inquiries', (list) => {
      list.sort(
        (a, b) =>
          (parseDate(b.createdAt)?.getTime() || 0) -
          (parseDate(a.createdAt)?.getTime() || 0)
      );
      setInquiries(list);
    });
  }, []);

  const filtered = inquiries.filter(
    (i) => filter === 'all' || (i.status || 'new') === filter
  );

  const handleStatus = async (id, nextStatus) => {
    try {
      await updateWebInquiryStatus(id, nextStatus);
      showSuccess(`Inquiry marked as ${nextStatus}`);
    } catch (err) {
      showError(mapFirestoreError(err));
    }
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-extrabold text-white">Website Inquiries Inbox</h1>
          <p className="text-sm text-slate-400">
            Wholesale supply and shareholder leads submitted via the public landing page.
          </p>
        </div>

        <div className="flex gap-2">
          {['all', 'new', 'contacted', 'resolved'].map((st) => (
            <button
              key={st}
              type="button"
              onClick={() => setFilter(st)}
              className={`px-3 py-1.5 rounded-full text-xs font-bold uppercase ${
                filter === st
                  ? 'bg-[#D4AF37] text-[#071229]'
                  : 'bg-[#16264C] text-slate-300 border border-white/10'
              }`}
            >
              {st}
            </button>
          ))}
        </div>
      </div>

      {filtered.length === 0 ? (
        <EmptyState
          icon={Inbox}
          title="No Website Inquiries"
          subtitle="Submissions from the public inquiry form appear here automatically."
        />
      ) : (
        <div className="space-y-3">
          {filtered.map((inq) => {
            const waDigits = String(inq.phone || '').replace(/[^0-9]/g, '');
            return (
              <div key={inq.id} className="gold-card rounded-2xl p-5 space-y-3">
                <div className="flex flex-wrap items-start justify-between gap-3">
                  <div>
                    <div className="flex items-center gap-2.5">
                      <span className="text-base font-bold text-white">{inq.name}</span>
                      <StatusBadge status={inq.status || 'new'} />
                      <span className="px-2 py-0.5 rounded-md bg-white/10 text-[11px] font-semibold text-[#E5B842]">
                        {inq.inquiryType}
                      </span>
                    </div>
                    <div className="flex flex-wrap gap-4 text-xs text-slate-300 mt-1.5">
                      <span className="flex items-center gap-1">
                        <Phone className="w-3.5 h-3.5 text-emerald-400" />
                        {inq.phone}
                      </span>
                      {inq.email && (
                        <span className="flex items-center gap-1">
                          <Mail className="w-3.5 h-3.5 text-sky-400" />
                          {inq.email}
                        </span>
                      )}
                      {inq.city && (
                        <span className="flex items-center gap-1">
                          <MapPin className="w-3.5 h-3.5 text-[#E5B842]" />
                          {inq.city}
                        </span>
                      )}
                    </div>
                  </div>
                  <span className="text-xs text-slate-400">
                    {formatDateTime(inq.createdAt)}
                  </span>
                </div>

                <p className="text-sm text-slate-200 bg-[#071229]/75 p-3.5 rounded-xl border border-white/5">
                  {inq.message}
                </p>

                <div className="flex flex-wrap items-center justify-between gap-2 pt-1">
                  <div className="flex gap-2">
                    <a
                      href={`tel:${inq.phone}`}
                      className="inline-flex items-center gap-1.5 rounded-xl bg-[#198754] text-white font-bold px-3.5 py-2 text-xs"
                    >
                      <Phone className="w-3.5 h-3.5" />
                      Call
                    </a>
                    {waDigits && (
                      <a
                        href={`https://wa.me/${waDigits}`}
                        target="_blank"
                        rel="noreferrer"
                        className="inline-flex items-center gap-1.5 rounded-xl border border-emerald-500/40 text-emerald-300 font-bold px-3.5 py-2 text-xs"
                      >
                        <MessageCircle className="w-3.5 h-3.5" />
                        WhatsApp
                      </a>
                    )}
                  </div>

                  <div className="flex gap-2">
                    {['new', 'contacted', 'resolved'].map((st) => (
                      <button
                        key={st}
                        type="button"
                        onClick={() => handleStatus(inq.id, st)}
                        className={`px-3 py-1.5 rounded-xl text-xs font-bold uppercase ${
                          (inq.status || 'new') === st
                            ? 'bg-[#D4AF37] text-[#071229]'
                            : 'border border-white/15 text-slate-300 hover:bg-white/10'
                        }`}
                      >
                        {st}
                      </button>
                    ))}
                  </div>
                </div>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
}
