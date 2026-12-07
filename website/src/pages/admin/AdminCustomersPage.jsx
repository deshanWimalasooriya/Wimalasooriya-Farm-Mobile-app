import { useEffect, useState } from 'react';
import { Edit3, MapPin, Phone, Search, Store } from 'lucide-react';
import {
  EmptyState,
  LoyaltyBadgeChip,
  Modal,
  StatusBadge,
} from '../../components/CommonUI';
import ShopMap from '../../components/ShopMap';
import { useToast } from '../../context/ToastContext';
import { db } from '../../config/firebase';
import { doc, logActivity, serverTimestamp, subscribeCollection, updateDoc } from '../../services/farmService';
import { formatDateTime, formatInt, formatLkr, mapFirestoreError, parseDate } from '../../utils/farmHelpers';

export default function AdminCustomersPage() {
  const { showSuccess, showError } = useToast();
  const [customers, setCustomers] = useState([]);
  const [orders, setOrders] = useState([]);
  const [claims, setClaims] = useState([]);
  const [search, setSearch] = useState('');
  const [showMap, setShowMap] = useState(true);
  const [selectedShop, setSelectedShop] = useState(null);
  const [editingShop, setEditingShop] = useState(false);
  const [editForm, setEditForm] = useState({
    shopName: '',
    shopAddress: '',
    phone: '',
    latitude: '',
    longitude: '',
  });
  const [savingShop, setSavingShop] = useState(false);

  useEffect(() => {
    const unsubs = [
      subscribeCollection('users', (list) => {
        setCustomers(
          list.filter((u) => String(u.role || '').toLowerCase().includes('customer'))
        );
      }),
      subscribeCollection('orders', setOrders),
      subscribeCollection('egg_bag_claims', setClaims),
    ];
    return () => unsubs.forEach((u) => u());
  }, []);

  const filtered = customers.filter((c) => {
    const q = search.toLowerCase();
    return (
      !q ||
      (c.shopName || '').toLowerCase().includes(q) ||
      (c.name || '').toLowerCase().includes(q) ||
      (c.shopAddress || '').toLowerCase().includes(q)
    );
  });

  const selectedOrders = selectedShop
    ? orders
        .filter((o) => o.customerId === selectedShop.id)
        .sort(
          (a, b) =>
            (parseDate(b.timestamp)?.getTime() || 0) -
            (parseDate(a.timestamp)?.getTime() || 0)
        )
    : [];
  const selectedClaims = selectedShop
    ? claims.filter((c) => c.customerId === selectedShop.id)
    : [];

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-extrabold text-white">
            Customers Registry, History &amp; Route Map
          </h1>
          <p className="text-sm text-slate-400">
            Inspect commercial shops, loyalty tiers, Egg Bag balances, and GPS delivery routes.
          </p>
        </div>

        <button
          type="button"
          onClick={() => setShowMap((v) => !v)}
          className="inline-flex items-center gap-2 rounded-xl border border-[#D4AF37]/40 px-4 py-2 text-xs font-bold text-[#E5B842]"
        >
          <MapPin className="w-4 h-4" />
          {showMap ? 'Hide Route Map' : 'Show Route Map'}
        </button>
      </div>

      {showMap && <ShopMap shops={filtered} onSelectShop={setSelectedShop} />}

      <div className="relative max-w-md">
        <label htmlFor="admin-customer-search" className="sr-only">
          Search Shops
        </label>
        <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-3" />
        <input
          id="admin-customer-search"
          name="customerSearch"
          type="text"
          placeholder="Search shop name, owner, or town..."
          value={search}
          onChange={(e) => setSearch(e.target.value)}
          className="w-full rounded-xl bg-[#16264C] border border-white/15 pl-10 pr-4 py-2 text-sm text-white outline-none focus:border-[#D4AF37]"
        />
      </div>

      {filtered.length === 0 ? (
        <EmptyState icon={Store} title="No Shops Found" />
      ) : (
        <div className="grid md:grid-cols-2 lg:grid-cols-3 gap-4">
          {filtered.map((shop) => (
            <div
              key={shop.id}
              onClick={() => setSelectedShop(shop)}
              className="gold-card gold-card-hover rounded-2xl p-5 cursor-pointer space-y-3"
            >
              <div className="flex items-start justify-between gap-2">
                <div>
                  <h3 className="text-base font-bold text-white">
                    {shop.shopName || shop.name}
                  </h3>
                  <p className="text-xs text-slate-400">{shop.name}</p>
                </div>
                <LoyaltyBadgeChip
                  lifetimeEggs={shop.lifetimeEggsPurchased}
                  tierOverride={shop.loyaltyTier}
                />
              </div>

              <div className="text-xs text-slate-300 space-y-1">
                <div className="flex items-center gap-1.5">
                  <MapPin className="w-3.5 h-3.5 text-[#E5B842] shrink-0" />
                  <span className="truncate">{shop.shopAddress || 'No address saved'}</span>
                </div>
                <div className="flex items-center gap-1.5">
                  <Phone className="w-3.5 h-3.5 text-emerald-400 shrink-0" />
                  <span>{shop.phone || 'No phone'}</span>
                </div>
              </div>

              <div className="pt-2 border-t border-white/10 flex items-center justify-between text-xs">
                <span className="text-emerald-400 font-bold">
                  Egg Bag: {formatInt(shop.eggBagBalance || 0)} free
                </span>
                <span className="text-slate-400">
                  {formatInt(shop.lifetimeEggsPurchased || 0)} bought
                </span>
              </div>
            </div>
          ))}
        </div>
      )}

      <Modal
        open={Boolean(selectedShop)}
        onClose={() => {
          setSelectedShop(null);
          setEditingShop(false);
        }}
        title={selectedShop?.shopName || selectedShop?.name || 'Customer History'}
        subtitle={selectedShop?.shopAddress || selectedShop?.email}
        maxWidth="max-w-2xl"
      >
        {selectedShop && (
          <div className="space-y-4">
            <div className="grid grid-cols-3 gap-3 text-xs">
              <div className="rounded-xl bg-[#071229] p-3 border border-white/10">
                <div className="text-slate-400">Loyalty Tier</div>
                <div className="mt-1">
                  <LoyaltyBadgeChip
                    lifetimeEggs={selectedShop.lifetimeEggsPurchased}
                    tierOverride={selectedShop.loyaltyTier}
                  />
                </div>
              </div>
              <div className="rounded-xl bg-[#071229] p-3 border border-white/10">
                <div className="text-slate-400">Egg Bag Balance</div>
                <div className="text-base font-bold text-emerald-400 mt-1">
                  {formatInt(selectedShop.eggBagBalance || 0)} eggs
                </div>
              </div>
              <div className="rounded-xl bg-[#071229] p-3 border border-white/10">
                <div className="text-slate-400">Total Claimed</div>
                <div className="text-base font-bold text-white mt-1">
                  {formatInt(selectedShop.totalEggBagClaimed || 0)} eggs
                </div>
              </div>
            </div>

            <div className="flex flex-wrap gap-2">
              {selectedShop.phone && (
                <a
                  href={`tel:${selectedShop.phone}`}
                  className="inline-flex items-center gap-2 rounded-xl bg-[#198754] text-white font-bold px-4 py-2 text-xs"
                >
                  <Phone className="w-3.5 h-3.5" />
                  Call {selectedShop.phone}
                </a>
              )}
              <button
                type="button"
                onClick={() => {
                  setEditForm({
                    shopName: selectedShop.shopName || selectedShop.name || '',
                    shopAddress: selectedShop.shopAddress || '',
                    phone: selectedShop.phone || '',
                    latitude: selectedShop.latitude ?? '',
                    longitude: selectedShop.longitude ?? '',
                  });
                  setEditingShop((v) => !v);
                }}
                className="inline-flex items-center gap-2 rounded-xl border border-[#D4AF37]/50 text-[#E5B842] font-bold px-4 py-2 text-xs"
              >
                <Edit3 className="w-3.5 h-3.5" />
                {editingShop ? 'Cancel Edit' : 'Edit Shop Details'}
              </button>
            </div>

            {editingShop && (
              <form
                onSubmit={async (e) => {
                  e.preventDefault();
                  if (!db || !selectedShop) return;
                  setSavingShop(true);
                  try {
                    const patch = {
                      shopName: editForm.shopName.trim(),
                      shopAddress: editForm.shopAddress.trim(),
                      phone: editForm.phone.trim(),
                      latitude: editForm.latitude !== '' ? Number(editForm.latitude) : null,
                      longitude: editForm.longitude !== '' ? Number(editForm.longitude) : null,
                      updatedAt: serverTimestamp(),
                    };
                    await updateDoc(doc(db, 'users', selectedShop.id), patch);
                    await logActivity({
                      action: 'customer_shop_updated',
                      category: 'Orders',
                      title: 'Shop Profile Updated',
                      description: `Updated ${patch.shopName || selectedShop.name}`,
                      targetId: selectedShop.id,
                    });
                    setSelectedShop((prev) => (prev ? { ...prev, ...patch } : null));
                    setEditingShop(false);
                    showSuccess('Shop details updated.');
                  } catch (err) {
                    showError(mapFirestoreError(err));
                  } finally {
                    setSavingShop(false);
                  }
                }}
                className="rounded-xl bg-[#071229] border border-[#D4AF37]/30 p-4 space-y-3"
              >
                <div className="grid sm:grid-cols-2 gap-3">
                  <div>
                    <label htmlFor="edit-shop-name" className="block text-xs text-slate-300 mb-1">
                      Shop Name
                    </label>
                    <input
                      id="edit-shop-name"
                      name="shopName"
                      type="text"
                      required
                      value={editForm.shopName}
                      onChange={(e) => setEditForm({ ...editForm, shopName: e.target.value })}
                      className="w-full rounded-xl bg-[#16264C] border border-white/15 px-3 py-2 text-xs text-white"
                    />
                  </div>
                  <div>
                    <label htmlFor="edit-shop-phone" className="block text-xs text-slate-300 mb-1">
                      Phone Number
                    </label>
                    <input
                      id="edit-shop-phone"
                      name="shopPhone"
                      type="tel"
                      value={editForm.phone}
                      onChange={(e) => setEditForm({ ...editForm, phone: e.target.value })}
                      className="w-full rounded-xl bg-[#16264C] border border-white/15 px-3 py-2 text-xs text-white"
                    />
                  </div>
                  <div className="sm:col-span-2">
                    <label htmlFor="edit-shop-address" className="block text-xs text-slate-300 mb-1">
                      Shop Address
                    </label>
                    <input
                      id="edit-shop-address"
                      name="shopAddress"
                      type="text"
                      value={editForm.shopAddress}
                      onChange={(e) => setEditForm({ ...editForm, shopAddress: e.target.value })}
                      className="w-full rounded-xl bg-[#16264C] border border-white/15 px-3 py-2 text-xs text-white"
                    />
                  </div>
                  <div>
                    <label htmlFor="edit-shop-lat" className="block text-xs text-slate-300 mb-1">
                      Latitude
                    </label>
                    <input
                      id="edit-shop-lat"
                      name="shopLatitude"
                      type="number"
                      step="any"
                      value={editForm.latitude}
                      onChange={(e) => setEditForm({ ...editForm, latitude: e.target.value })}
                      className="w-full rounded-xl bg-[#16264C] border border-white/15 px-3 py-2 text-xs text-white"
                    />
                  </div>
                  <div>
                    <label htmlFor="edit-shop-lng" className="block text-xs text-slate-300 mb-1">
                      Longitude
                    </label>
                    <input
                      id="edit-shop-lng"
                      name="shopLongitude"
                      type="number"
                      step="any"
                      value={editForm.longitude}
                      onChange={(e) => setEditForm({ ...editForm, longitude: e.target.value })}
                      className="w-full rounded-xl bg-[#16264C] border border-white/15 px-3 py-2 text-xs text-white"
                    />
                  </div>
                </div>
                <button
                  type="submit"
                  disabled={savingShop}
                  className="rounded-xl bg-[#D4AF37] text-[#071229] font-extrabold px-4 py-2 text-xs"
                >
                  {savingShop ? 'Saving...' : 'Save Shop Changes'}
                </button>
              </form>
            )}

            <div>
              <h4 className="text-xs font-bold uppercase text-slate-400 mb-2">
                Order History ({selectedOrders.length})
              </h4>
              {selectedOrders.length === 0 ? (
                <p className="text-xs text-slate-400">No orders placed yet.</p>
              ) : (
                <div className="space-y-2 max-h-56 overflow-y-auto">
                  {selectedOrders.map((o) => (
                    <div key={o.id} className="flex items-center justify-between text-xs bg-[#071229] px-3 py-2 rounded-xl">
                      <span>
                        {formatInt(o.quantity)} eggs &bull; {formatLkr(o.totalPrice)} &bull;{' '}
                        {formatDateTime(o.timestamp)}
                      </span>
                      <StatusBadge status={o.status} />
                    </div>
                  ))}
                </div>
              )}
            </div>

            {selectedClaims.length > 0 && (
              <div>
                <h4 className="text-xs font-bold uppercase text-slate-400 mb-2">
                  Egg Bag Claims ({selectedClaims.length})
                </h4>
                <div className="space-y-1.5">
                  {selectedClaims.map((c) => (
                    <div key={c.id} className="flex items-center justify-between text-xs bg-[#071229] px-3 py-2 rounded-xl">
                      <span>{c.claimedCount} eggs &bull; {formatDateTime(c.createdAt)}</span>
                      <StatusBadge status={c.status} />
                    </div>
                  ))}
                </div>
              </div>
            )}
          </div>
        )}
      </Modal>
    </div>
  );
}
