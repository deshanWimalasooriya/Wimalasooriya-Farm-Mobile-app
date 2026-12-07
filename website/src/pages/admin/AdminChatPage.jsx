import { useEffect, useState } from 'react';
import { CheckCircle2, MessageSquare, Send } from 'lucide-react';
import { StatusBadge } from '../../components/CommonUI';
import { useAuth } from '../../context/AuthContext';
import { useToast } from '../../context/ToastContext';
import {
  markSupportChatReadByAdmin,
  orderBy,
  sendSupportMessage,
  subscribeCollection,
  toggleSupportChatStatus,
} from '../../services/farmService';
import { formatDateTime, mapFirestoreError, parseDate } from '../../utils/farmHelpers';

export default function AdminChatPage() {
  const { firebaseUser, userProfile } = useAuth();
  const { showError } = useToast();
  const [chats, setChats] = useState([]);
  const [filter, setFilter] = useState('All');
  const [selectedChatId, setSelectedChatId] = useState(null);
  const [messages, setMessages] = useState([]);
  const [text, setText] = useState('');
  const [sending, setSending] = useState(false);

  useEffect(() => {
    return subscribeCollection('support_chats', (list) => {
      list.sort(
        (a, b) =>
          (parseDate(b.lastMessageAt || b.createdAt)?.getTime() || 0) -
          (parseDate(a.lastMessageAt || a.createdAt)?.getTime() || 0)
      );
      setChats(list);
    });
  }, []);

  useEffect(() => {
    if (!selectedChatId) {
      setMessages([]);
      return undefined;
    }
    markSupportChatReadByAdmin(selectedChatId).catch(() => {});
    return subscribeCollection(
      `support_chats/${selectedChatId}/messages`,
      setMessages,
      () => {},
      [orderBy('createdAt', 'asc')]
    );
  }, [selectedChatId]);

  const filteredChats = chats.filter((c) => {
    const cat = String(c.category || '').toLowerCase();
    if (filter === 'Customers') return cat === 'customer';
    if (filter === 'Shareholders') return cat === 'shareholder';
    if (filter === 'Internal') return cat === 'internal';
    return true;
  });

  const activeChat = chats.find((c) => c.id === selectedChatId) || null;

  const handleSend = async (e) => {
    e.preventDefault();
    if (!text.trim() || !selectedChatId) return;
    setSending(true);
    try {
      await sendSupportMessage({
        chatId: selectedChatId,
        senderId: firebaseUser?.uid || 'admin',
        senderName: userProfile?.name || 'Admin',
        senderRole: 'admin',
        text,
        incrementAdminUnread: false,
      });
      setText('');
    } catch (err) {
      showError(mapFirestoreError(err));
    } finally {
      setSending(false);
    }
  };

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-extrabold text-white">Live Support Chat Hub</h1>
          <p className="text-sm text-slate-400">
            Real-time customer, shareholder, and internal operations threads.
          </p>
        </div>
        <div className="flex gap-2">
          {['All', 'Customers', 'Shareholders', 'Internal'].map((f) => (
            <button
              key={f}
              type="button"
              onClick={() => setFilter(f)}
              className={`px-3 py-1.5 rounded-full text-xs font-bold ${
                filter === f
                  ? 'bg-[#D4AF37] text-[#071229]'
                  : 'bg-[#16264C] text-slate-300 border border-white/10'
              }`}
            >
              {f}
            </button>
          ))}
        </div>
      </div>

      <div className="grid lg:grid-cols-12 gap-4 h-[620px]">
        {/* Threads List */}
        <div className="lg:col-span-4 gold-card rounded-2xl p-3 overflow-y-auto space-y-2">
          {filteredChats.length === 0 ? (
            <p className="text-xs text-slate-400 text-center py-10">No conversations found.</p>
          ) : (
            filteredChats.map((c) => {
              const selected = c.id === selectedChatId;
              return (
                <button
                  key={c.id}
                  type="button"
                  onClick={() => setSelectedChatId(c.id)}
                  className={`w-full text-left p-3.5 rounded-xl border transition ${
                    selected
                      ? 'bg-[#D4AF37]/15 border-[#D4AF37]'
                      : 'bg-[#071229]/70 border-white/5 hover:border-white/20'
                  }`}
                >
                  <div className="flex items-center justify-between gap-2">
                    <span className="text-sm font-bold text-white truncate">{c.title}</span>
                    {Number(c.unreadByAdmin || 0) > 0 && (
                      <span className="px-2 py-0.5 rounded-full text-[10px] font-bold bg-red-500 text-white">
                        {c.unreadByAdmin}
                      </span>
                    )}
                  </div>
                  <div className="flex items-center justify-between gap-2 mt-1">
                    <span className="text-xs text-slate-400 truncate">
                      {c.lastMessage || 'No messages yet'}
                    </span>
                    <StatusBadge status={c.category} />
                  </div>
                </button>
              );
            })
          )}
        </div>

        {/* Active Thread */}
        <div className="lg:col-span-8 gold-card rounded-2xl p-5 flex flex-col">
          {!activeChat ? (
            <div className="flex-1 flex flex-col items-center justify-center text-slate-400">
              <MessageSquare className="w-10 h-10 text-[#E5B842] mb-2" />
              <p className="text-sm font-semibold">Select a conversation to reply</p>
            </div>
          ) : (
            <>
              <div className="pb-3 border-b border-white/10 flex items-center justify-between gap-3">
                <div>
                  <h2 className="text-base font-bold text-white">{activeChat.title}</h2>
                  <p className="text-[11px] text-slate-400">
                    {activeChat.category} &bull; Last active {formatDateTime(activeChat.lastMessageAt)}
                  </p>
                </div>
                <button
                  type="button"
                  onClick={() => toggleSupportChatStatus(activeChat.id, activeChat.status)}
                  className="inline-flex items-center gap-1.5 rounded-xl border border-emerald-500/40 px-3 py-1.5 text-xs font-bold text-emerald-300"
                >
                  <CheckCircle2 className="w-3.5 h-3.5" />
                  {activeChat.status === 'resolved' ? 'Reopen Thread' : 'Mark Resolved'}
                </button>
              </div>

              <div className="flex-1 overflow-y-auto py-4 space-y-2.5">
                {messages.map((m) => {
                  const isAdminMsg = String(m.senderRole || '').toLowerCase() === 'admin';
                  return (
                    <div
                      key={m.id}
                      className={`flex ${isAdminMsg ? 'justify-end' : 'justify-start'}`}
                    >
                      <div
                        className={`max-w-[75%] rounded-2xl px-4 py-2.5 text-xs ${
                          isAdminMsg
                            ? 'bg-[#D4AF37] text-[#071229] font-medium'
                            : 'bg-[#071229] border border-white/15 text-slate-100'
                        }`}
                      >
                        <div className="font-bold text-[10px] opacity-75 mb-0.5">
                          {m.senderName} ({m.senderRole})
                        </div>
                        <div>{m.text}</div>
                      </div>
                    </div>
                  );
                })}
              </div>

              <form onSubmit={handleSend} className="pt-3 border-t border-white/10 flex gap-2">
                <label htmlFor="admin-chat-reply" className="sr-only">
                  Admin Chat Reply
                </label>
                <input
                  id="admin-chat-reply"
                  name="adminReply"
                  type="text"
                  placeholder="Write your reply..."
                  value={text}
                  onChange={(e) => setText(e.target.value)}
                  className="flex-1 rounded-xl bg-[#071229] border border-white/15 px-4 py-2.5 text-sm text-white outline-none focus:border-[#D4AF37]"
                />
                <button
                  type="submit"
                  disabled={sending}
                  className="rounded-xl bg-[#198754] hover:bg-[#22C55E] text-white px-5 py-2.5 font-bold"
                >
                  <Send className="w-4 h-4" />
                </button>
              </form>
            </>
          )}
        </div>
      </div>
    </div>
  );
}
