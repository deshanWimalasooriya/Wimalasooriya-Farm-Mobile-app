import {
  addDoc,
  arrayUnion,
  collection,
  deleteDoc,
  doc,
  increment,
  onSnapshot,
  orderBy,
  query,
  runTransaction,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
} from 'firebase/firestore';
import { auth, db } from '../config/firebase';
import { calculateLoyaltyTier, computeEggBagDelta } from '../utils/farmHelpers';

function requireDb() {
  if (!db) {
    throw new Error('Firebase Firestore is not configured. Check website/.env.');
  }
  return db;
}

export async function logActivity({
  action,
  category,
  title,
  description,
  targetId = '',
  metadata = null,
  actorName = '',
}) {
  try {
    const database = requireDb();
    const user = auth?.currentUser;
    const payload = {
      action,
      category,
      title,
      description,
      performedByUid: user?.uid || 'system',
      performedByName:
        actorName || user?.displayName || user?.email?.split('@')[0] || 'Admin',
      createdAt: serverTimestamp(),
    };
    if (targetId) payload.targetId = targetId;
    if (metadata && Object.keys(metadata).length > 0) payload.metadata = metadata;
    await addDoc(collection(database, 'activity_logs'), payload);
  } catch {
    // Crash-proof audit logging: never block or roll back primary farm writes
  }
}

export function subscribeDoc(pathSegments, onData, onError) {
  if (!db) {
    onData(null);
    return () => {};
  }
  const ref = doc(db, ...pathSegments);
  return onSnapshot(
    ref,
    (snap) => onData(snap.exists() ? { id: snap.id, ...snap.data() } : null),
    (err) => onError?.(err)
  );
}

export function subscribeCollection(
  collectionName,
  onData,
  onError,
  constraints = []
) {
  if (!db) {
    onData([]);
    return () => {};
  }
  const q =
    constraints.length > 0
      ? query(collection(db, collectionName), ...constraints)
      : collection(db, collectionName);
  return onSnapshot(
    q,
    (snap) => onData(snap.docs.map((d) => ({ id: d.id, ...d.data() }))),
    (err) => onError?.(err)
  );
}

// ==================== PUBLIC INQUIRIES ====================
export async function submitWebInquiry(form) {
  const database = requireDb();
  await addDoc(collection(database, 'web_inquiries'), {
    inquiryType: form.inquiryType || 'Wholesale Supply',
    name: form.name.trim(),
    phone: form.phone.trim(),
    email: (form.email || '').trim().toLowerCase(),
    city: (form.city || '').trim(),
    message: form.message.trim(),
    status: 'new',
    createdAt: serverTimestamp(),
  });
}

export async function updateWebInquiryStatus(inquiryId, status) {
  const database = requireDb();
  await updateDoc(doc(database, 'web_inquiries', inquiryId), {
    status,
    updatedAt: serverTimestamp(),
  });
  await logActivity({
    action: 'web_inquiry_updated',
    category: 'Support',
    title: 'Website Inquiry Updated',
    description: `Marked inquiry ${inquiryId.slice(0, 8)} as ${status}`,
    targetId: inquiryId,
  });
}

// ==================== FLOCK & EGG PRODUCTION ====================
export async function recordFlockChange({ action, count, reason, loggedBy }) {
  const database = requireDb();
  const qty = Math.floor(Number(count));
  if (qty <= 0) throw new Error('Hen count must be greater than zero.');
  const currentRef = doc(database, 'farm_metrics', 'current');
  const ledgerRef = doc(collection(database, 'flock_ledger'));

  await runTransaction(database, async (tx) => {
    const snap = await tx.get(currentRef);
    const currentHens = Number(snap.data()?.currentHenCount || 0);
    const nextHens = action === 'add' ? currentHens + qty : Math.max(0, currentHens - qty);
    tx.set(
      currentRef,
      { currentHenCount: nextHens, updatedAt: serverTimestamp() },
      { merge: true }
    );
    tx.set(ledgerRef, {
      action,
      count: qty,
      reason: reason || (action === 'add' ? 'New Batch' : 'Natural Death'),
      loggedBy: loggedBy || 'Admin Web',
      timestamp: serverTimestamp(),
    });
  });

  await logActivity({
    action: action === 'add' ? 'flock_added' : 'flock_removed',
    category: 'Flock',
    title: action === 'add' ? 'Flock Batch Added' : 'Flock Count Deducted',
    description: `${action === 'add' ? '+' : '-'}${qty} hens (${reason})`,
    targetId: ledgerRef.id,
  });
}

export async function recordEggYield({ producedCount, loggedBy }) {
  const database = requireDb();
  const qty = Math.floor(Number(producedCount));
  if (qty <= 0) throw new Error('Collected egg count must be greater than zero.');
  const invRef = doc(database, 'farm_metrics', 'inventory');
  const curRef = doc(database, 'farm_metrics', 'current');
  const logRef = doc(collection(database, 'egg_logs'));

  await runTransaction(database, async (tx) => {
    const invSnap = await tx.get(invRef);
    const curSnap = await tx.get(curRef);
    const base =
      invSnap.exists() && invSnap.data()?.totalEggs != null
        ? Number(invSnap.data().totalEggs)
        : Number(curSnap.data()?.todayEggCount || 0);
    const nextTotal = base + qty;

    tx.set(invRef, { totalEggs: nextTotal, updatedAt: serverTimestamp() }, { merge: true });
    tx.set(curRef, { todayEggCount: nextTotal, updatedAt: serverTimestamp() }, { merge: true });
    tx.set(logRef, {
      type: 'production',
      count: qty,
      producedCount: qty,
      soldCount: 0,
      revenue: 0,
      loggedBy: loggedBy || 'Admin Web',
      timestamp: serverTimestamp(),
    });
  });

  await logActivity({
    action: 'egg_yield_logged',
    category: 'Flock',
    title: 'Daily Egg Yield Recorded',
    description: `Added +${qty.toLocaleString()} eggs to live stock`,
    targetId: logRef.id,
  });
}

export async function recordEggReduction({ type, count, notes, loggedBy }) {
  const database = requireDb();
  const qty = Math.floor(Number(count));
  if (qty <= 0) throw new Error('Reduction count must be greater than zero.');
  const invRef = doc(database, 'farm_metrics', 'inventory');
  const curRef = doc(database, 'farm_metrics', 'current');
  const logRef = doc(collection(database, 'egg_logs'));

  await runTransaction(database, async (tx) => {
    const invSnap = await tx.get(invRef);
    const curSnap = await tx.get(curRef);
    const base =
      invSnap.exists() && invSnap.data()?.totalEggs != null
        ? Number(invSnap.data().totalEggs)
        : Number(curSnap.data()?.todayEggCount || 0);
    if (qty > base) {
      throw new Error(`Insufficient egg stock (${base.toLocaleString()} available).`);
    }
    const nextTotal = base - qty;

    tx.set(invRef, { totalEggs: nextTotal, updatedAt: serverTimestamp() }, { merge: true });
    tx.set(curRef, { todayEggCount: nextTotal, updatedAt: serverTimestamp() }, { merge: true });
    tx.set(logRef, {
      type, // 'home_usage' | 'breakage'
      count: qty,
      producedCount: 0,
      soldCount: 0,
      brokenCount: type === 'breakage' ? qty : 0,
      spoiledCount: 0,
      homeUsageCount: type === 'home_usage' ? qty : 0,
      notes: (notes || '').trim(),
      revenue: 0,
      loggedBy: loggedBy || 'Admin Web',
      timestamp: serverTimestamp(),
    });
  });

  await logActivity({
    action: 'egg_reduction_logged',
    category: 'Flock',
    title: type === 'home_usage' ? 'Home Usage Logged' : 'Egg Breakage Logged',
    description: `Deducted ${qty.toLocaleString()} eggs (${type})`,
    targetId: logRef.id,
  });
}

// ==================== FINANCE & LEDGER ====================
export async function recordEggSale({ eggQuantity, unitPrice, saleDescription, loggedBy }) {
  const database = requireDb();
  const qty = Math.floor(Number(eggQuantity));
  const price = Number(unitPrice);
  if (qty <= 0 || price <= 0) throw new Error('Quantity and unit price must be positive.');
  const amount = qty * price;

  const invRef = doc(database, 'farm_metrics', 'inventory');
  const curRef = doc(database, 'farm_metrics', 'current');
  const txRef = doc(collection(database, 'financial_ledger'));
  const eggRef = doc(collection(database, 'egg_logs'));

  await runTransaction(database, async (tx) => {
    const invSnap = await tx.get(invRef);
    const curSnap = await tx.get(curRef);
    const base =
      invSnap.exists() && invSnap.data()?.totalEggs != null
        ? Number(invSnap.data().totalEggs)
        : Number(curSnap.data()?.todayEggCount || 0);
    if (qty > base) {
      throw new Error(`Cannot sell ${qty} eggs. Available stock: ${base}.`);
    }
    const nextTotal = base - qty;

    tx.set(invRef, { totalEggs: nextTotal, updatedAt: serverTimestamp() }, { merge: true });
    tx.set(curRef, { todayEggCount: nextTotal, updatedAt: serverTimestamp() }, { merge: true });
    tx.set(eggRef, {
      type: 'sale',
      count: qty,
      producedCount: 0,
      soldCount: qty,
      revenue: amount,
      description: (saleDescription || '').trim(),
      loggedBy: loggedBy || 'Admin Web',
      timestamp: serverTimestamp(),
    });
    tx.set(txRef, {
      type: 'income',
      category: 'Eggs',
      amount,
      description: `Sold ${qty.toLocaleString()} eggs @ LKR ${price.toFixed(2)}`,
      eggQuantity: qty,
      ...(saleDescription?.trim() ? { saleDescription: saleDescription.trim() } : {}),
      timestamp: serverTimestamp(),
    });
  });

  await logActivity({
    action: 'egg_sale_recorded',
    category: 'Finance',
    title: 'Egg Sale Recorded',
    description: `Sold ${qty.toLocaleString()} eggs for LKR ${amount.toLocaleString()}`,
    targetId: txRef.id,
  });
}

export async function recordExpenseTransaction({
  category,
  amount,
  description,
  vehicleId = null,
  regNumber = null,
  driverId = null,
  driverName = null,
  odometer = null,
  maintenanceType = 'General Service',
  feedType = null,
  packetCount = 0,
}) {
  const database = requireDb();
  const amt = Number(amount);
  if (amt <= 0) throw new Error('Expense amount must be greater than zero.');

  const ledgerRef = await addDoc(collection(database, 'financial_ledger'), {
    type: 'expense',
    category,
    amount: amt,
    description: description.trim(),
    ...(vehicleId ? { vehicleId, regNumber, driverId, driverName, odometer } : {}),
    timestamp: serverTimestamp(),
  });

  if (category === 'Maintenance' && vehicleId) {
    await addDoc(collection(database, 'vehicles', vehicleId, 'maintenance_history'), {
      vehicleId,
      regNumber: regNumber || '',
      driverId: driverId || '',
      driverName: driverName || '',
      maintenanceType: maintenanceType || 'General Service',
      description: description.trim(),
      cost: amt,
      odometer: odometer ? Number(odometer) : null,
      timestamp: serverTimestamp(),
    });
  }

  if (category === 'Food & Meds' && feedType) {
    const pkts = Math.max(0, Math.floor(Number(packetCount || 0)));
    await addDoc(collection(database, 'feed_medicine_logs'), {
      type: feedType,
      packetCount: pkts,
      totalCost: amt,
      description: description.trim(),
      timestamp: serverTimestamp(),
    });
    if (feedType === 'feed' && pkts > 0) {
      await setDoc(
        doc(database, 'farm_metrics', 'current'),
        { feedPacketStock: increment(pkts), updatedAt: serverTimestamp() },
        { merge: true }
      );
    }
  }

  await logActivity({
    action: 'expense_recorded',
    category: 'Finance',
    title: `${category} Expense Logged`,
    description: `${description.trim()} — LKR ${amt.toLocaleString()}`,
    targetId: ledgerRef.id,
  });
}

// ==================== ORDERS & EGG BAG CLAIMS ====================
export async function placeCustomerOrder({
  customer,
  quantity,
  unitPrice,
}) {
  const database = requireDb();
  const qty = Math.floor(Number(quantity));
  if (qty < 50) throw new Error('Minimum wholesale order is 50 eggs.');
  const price = Number(unitPrice || 40);
  const totalPrice = qty * price;
  const orderRef = doc(collection(database, 'orders'));

  await setDoc(orderRef, {
    orderId: orderRef.id,
    customerId: customer.uid,
    customerName: customer.name || customer.shopName || 'Customer',
    customerPhone: customer.phone || '',
    shopName: customer.shopName || customer.name || 'Shop',
    shopAddress: customer.shopAddress || '',
    latitude: customer.latitude ?? null,
    longitude: customer.longitude ?? null,
    quantity: qty,
    unitPrice: price,
    totalPrice,
    status: 'Pending',
    loyaltyCredited: false,
    earnedBagEggs: 0,
    timestamp: serverTimestamp(),
  });

  await addDoc(collection(database, 'notifications'), {
    recipientId: 'admin',
    title: 'New Wholesale Order Placed',
    message: `${customer.shopName || customer.name} ordered ${qty.toLocaleString()} eggs.`,
    orderId: orderRef.id,
    type: 'order_placed',
    isRead: false,
    timestamp: serverTimestamp(),
  });

  return orderRef.id;
}

export async function updateOrderWorkflow(order, nextStatus, rejectionReason = '') {
  const database = requireDb();
  const orderRef = doc(database, 'orders', order.id || order.orderId);

  if (nextStatus === 'Delivered') {
    await runTransaction(database, async (tx) => {
      const oSnap = await tx.get(orderRef);
      const oData = oSnap.data() || order;
      const customerRef = oData.customerId ? doc(database, 'users', oData.customerId) : null;
      const cSnap = customerRef ? await tx.get(customerRef) : null;
      const invRef = doc(database, 'farm_metrics', 'inventory');
      const curRef = doc(database, 'farm_metrics', 'current');
      const invSnap = await tx.get(invRef);
      const curSnap = await tx.get(curRef);

      const qty = Number(oData.quantity || 0);
      const alreadyCredited = Boolean(oData.loyaltyCredited);
      let earnedBagEggs = 0;

      if (!alreadyCredited && cSnap?.exists() && qty > 0) {
        const cData = cSnap.data();
        const nextLifetime = Number(cData.lifetimeEggsPurchased || 0) + qty;
        const nextPoints = Number(cData.loyaltyPoints || 0) + qty;
        const delta = computeEggBagDelta(Number(cData.eggBagCarryOver || 0), qty);
        earnedBagEggs = delta.earnedBagEggs;

        tx.update(customerRef, {
          loyaltyPoints: nextPoints,
          lifetimeEggsPurchased: nextLifetime,
          loyaltyTier: calculateLoyaltyTier(nextLifetime),
          eggBagBalance: Number(cData.eggBagBalance || 0) + earnedBagEggs,
          eggBagCarryOver: delta.newCarryOver,
          updatedAt: serverTimestamp(),
        });
      }

      const baseStock =
        invSnap.exists() && invSnap.data()?.totalEggs != null
          ? Number(invSnap.data().totalEggs)
          : Number(curSnap.data()?.todayEggCount || 0);
      const nextStock = Math.max(0, baseStock - qty);
      tx.set(invRef, { totalEggs: nextStock, updatedAt: serverTimestamp() }, { merge: true });
      tx.set(curRef, { todayEggCount: nextStock, updatedAt: serverTimestamp() }, { merge: true });

      tx.update(orderRef, {
        status: 'Delivered',
        deliveredAt: serverTimestamp(),
        ...(alreadyCredited ? {} : { loyaltyCredited: true, earnedBagEggs }),
      });
    });
  } else {
    const patch = { status: nextStatus };
    if (nextStatus === 'Accepted') patch.acceptedAt = serverTimestamp();
    if (nextStatus === 'Dispatched') patch.dispatchedAt = serverTimestamp();
    if (nextStatus === 'Rejected') {
      patch.rejectedAt = serverTimestamp();
      if (rejectionReason) patch.rejectionReason = rejectionReason.trim();
    }
    await updateDoc(orderRef, patch);
  }

  if (order.customerId) {
    await addDoc(collection(database, 'notifications'), {
      recipientId: order.customerId,
      title: `Order ${nextStatus}`,
      message: `Your order for ${Number(order.quantity || 0).toLocaleString()} eggs is now ${nextStatus}.`,
      orderId: order.id || order.orderId,
      type: `order_${nextStatus.toLowerCase()}`,
      isRead: false,
      timestamp: serverTimestamp(),
    });
  }

  await logActivity({
    action: `order_${nextStatus.toLowerCase()}`,
    category: 'Orders',
    title: `Order ${nextStatus}`,
    description: `${order.shopName || order.customerName} (${Number(order.quantity || 0)} eggs)`,
    targetId: order.id || order.orderId,
  });
}

export async function submitCustomerEggBagClaim({ customer, claimedCount }) {
  const database = requireDb();
  const qty = Math.floor(Number(claimedCount));
  if (qty <= 0) throw new Error('Claim count must be at least 1 egg.');

  const userRef = doc(database, 'users', customer.uid);
  const claimRef = doc(collection(database, 'egg_bag_claims'));

  await runTransaction(database, async (tx) => {
    const uSnap = await tx.get(userRef);
    const uData = uSnap.data() || {};
    const curBal = Number(uData.eggBagBalance || 0);
    const curClaimed = Number(uData.totalEggBagClaimed || 0);
    if (qty > curBal) {
      throw new Error(`Only ${curBal} free eggs available in your Egg Bag.`);
    }
    tx.update(userRef, {
      eggBagBalance: curBal - qty,
      totalEggBagClaimed: curClaimed + qty,
      updatedAt: serverTimestamp(),
    });
    tx.set(claimRef, {
      claimId: claimRef.id,
      customerId: customer.uid,
      customerName: customer.shopName || customer.name || 'Customer',
      claimedCount: qty,
      status: 'pending',
      deductedFromInventory: false,
      totalClaimedRecorded: true,
      createdAt: serverTimestamp(),
    });
  });
}

export async function fulfillEggBagClaim(claim, deductInventory = true) {
  const database = requireDb();
  const claimRef = doc(database, 'egg_bag_claims', claim.id || claim.claimId);
  const invRef = doc(database, 'farm_metrics', 'inventory');
  const curRef = doc(database, 'farm_metrics', 'current');

  await runTransaction(database, async (tx) => {
    const cSnap = await tx.get(claimRef);
    if (!cSnap.exists()) throw new Error('Claim record not found.');
    const cData = cSnap.data();
    if (String(cData.status || 'pending').toLowerCase() !== 'pending') {
      throw new Error('This Egg Bag claim is already fulfilled.');
    }

    const qty = Number(cData.claimedCount || 0);
    const custRef = cData.customerId ? doc(database, 'users', cData.customerId) : null;
    const custSnap = custRef ? await tx.get(custRef) : null;
    const invSnap = deductInventory ? await tx.get(invRef) : null;
    const curSnap = deductInventory ? await tx.get(curRef) : null;

    if (deductInventory && qty > 0) {
      const base =
        invSnap?.exists() && invSnap.data()?.totalEggs != null
          ? Number(invSnap.data().totalEggs)
          : Number(curSnap?.data()?.todayEggCount || 0);
      const nextStock = Math.max(0, base - qty);
      tx.set(invRef, { totalEggs: nextStock, updatedAt: serverTimestamp() }, { merge: true });
      tx.set(curRef, { todayEggCount: nextStock, updatedAt: serverTimestamp() }, { merge: true });
    }

    if (!cData.totalClaimedRecorded && custSnap?.exists()) {
      tx.update(custRef, {
        totalEggBagClaimed: Number(custSnap.data().totalEggBagClaimed || 0) + qty,
        updatedAt: serverTimestamp(),
      });
    }

    tx.update(claimRef, {
      status: 'fulfilled',
      fulfilledAt: serverTimestamp(),
      deductedFromInventory: deductInventory,
      totalClaimedRecorded: true,
    });
  });

  await logActivity({
    action: 'egg_bag_fulfilled',
    category: 'Loyalty',
    title: 'Egg Bag Claim Fulfilled',
    description: `Fulfilled ${claim.claimedCount} free eggs for ${claim.customerName}`,
    targetId: claim.id || claim.claimId,
  });
}

// ==================== FLEET & TEAM ====================
export async function saveVehicle(vehicle, existingId = null) {
  const database = requireDb();
  const ref = existingId
    ? doc(database, 'vehicles', existingId)
    : doc(collection(database, 'vehicles'));
  await setDoc(
    ref,
    {
      vehicleId: ref.id,
      regNumber: vehicle.regNumber.trim().toUpperCase(),
      vehicleType: vehicle.vehicleType || 'Lorry',
      type: vehicle.vehicleType || 'Lorry',
      makeModel: (vehicle.makeModel || '').trim(),
      fuelType: vehicle.fuelType || 'Diesel',
      status: vehicle.status || 'Active',
      assignedDriverNames: vehicle.driverName ? [vehicle.driverName.trim()] : [],
      driverName: (vehicle.driverName || '').trim(),
      createdAt: existingId ? vehicle.createdAt || serverTimestamp() : serverTimestamp(),
    },
    { merge: true }
  );
  await logActivity({
    action: existingId ? 'vehicle_updated' : 'vehicle_added',
    category: 'Settings',
    title: existingId ? 'Vehicle Updated' : 'Vehicle Registered',
    description: `${vehicle.regNumber} (${vehicle.vehicleType})`,
    targetId: ref.id,
  });
}

export async function toggleVehicleStatus(vehicle) {
  const database = requireDb();
  const nextStatus =
    vehicle.status === 'Under Maintenance' ? 'Active' : 'Under Maintenance';
  await updateDoc(doc(database, 'vehicles', vehicle.id || vehicle.vehicleId), {
    status: nextStatus,
    manualStatusOverride: true,
  });
}

export async function saveWorker(worker, existingCount = 0) {
  const database = requireDb();
  const workerId =
    worker.workerId || `WF-EMP-${String(existingCount + 1).padStart(3, '0')}`;
  const qrPayload = JSON.stringify({
    empId: workerId,
    name: worker.name.trim(),
    nic: (worker.nic || '').trim(),
    role: worker.role || 'Collector',
    group: worker.groupName || 'Unassigned',
    phone: (worker.phone || '').trim(),
  });
  await setDoc(
    doc(database, 'workers', workerId),
    {
      workerId,
      name: worker.name.trim(),
      age: Number(worker.age || 30),
      nic: (worker.nic || '').trim(),
      phone: (worker.phone || '').trim(),
      role: worker.role || 'Collector',
      monthlySalary: Number(worker.monthlySalary || 0),
      qrPayload,
      isActive: true,
      joinedDate: serverTimestamp(),
      createdAt: serverTimestamp(),
    },
    { merge: true }
  );
  await logActivity({
    action: 'worker_added',
    category: 'Settings',
    title: 'Worker Registered',
    description: `${worker.name.trim()} (${workerId})`,
    targetId: workerId,
  });
}

export async function payWorkerSalary(worker, monthYear) {
  const database = requireDb();
  const amount = Number(worker.monthlySalary || 0);
  await addDoc(collection(database, 'salary_payments'), {
    workerId: worker.workerId || worker.id,
    workerName: worker.name,
    amount,
    monthYear,
    note: 'Monthly Payroll via Web Command Center',
    timestamp: serverTimestamp(),
  });
  await addDoc(collection(database, 'financial_ledger'), {
    type: 'expense',
    category: 'Salary Payments',
    amount,
    description: `Salary: ${worker.name} (${monthYear})`,
    timestamp: serverTimestamp(),
  });
  await updateDoc(doc(database, 'workers', worker.workerId || worker.id), {
    lastPaidMonth: monthYear,
  });
  await logActivity({
    action: 'salary_paid',
    category: 'Finance',
    title: 'Worker Salary Paid',
    description: `${worker.name} — LKR ${amount.toLocaleString()} (${monthYear})`,
    targetId: worker.workerId || worker.id,
  });
}

// ==================== SHAREHOLDERS & EQUITY ====================
export async function approvePendingShareholder({ applicant, initialShares = 0 }) {
  const database = requireDb();
  const uid = applicant.uid || applicant.id;
  const shares = Math.max(0, Math.floor(Number(initialShares || 0)));
  const equityRef = doc(database, 'farm_settings', 'equity');
  const holderRef = doc(database, 'shareholders', uid);
  const userRef = doc(database, 'users', uid);

  await runTransaction(database, async (tx) => {
    const eqSnap = await tx.get(equityRef);
    const hSnap = await tx.get(holderRef);
    const uSnap = await tx.get(userRef);

    if (hSnap.exists() && String(hSnap.data()?.status || 'active') === 'active') {
      throw new Error(`${applicant.name} is already an active shareholder.`);
    }

    const eq = eqSnap.data() || {};
    const sharePrice = Number(eq.sharePriceLkr || 100);
    const poolLimit = Number(eq.investorPoolLimit || 10000);
    const allocated = Number(eq.allocatedInvestorShares || 0);
    const activeCount = Number(eq.activeShareholderCount || 0);
    const maxHolders = Number(eq.maxShareholders || 49);

    if (activeCount + 1 > maxHolders) {
      throw new Error(`Maximum ${maxHolders} shareholders limit reached.`);
    }
    if (shares > 0 && allocated + shares > poolLimit) {
      throw new Error(`Only ${poolLimit - allocated} shares remaining in investor pool.`);
    }

    const uData = uSnap.data() || {};
    const cleanName = String(uData.name || applicant.name || '').trim();
    const cleanEmail = String(uData.email || applicant.email || '').trim();
    const cleanPhone = String(uData.phone || applicant.phone || '').trim();
    const cleanNic = String(uData.nic || applicant.nic || '').trim();
    const totalValue = shares * sharePrice;
    const cert =
      shares > 0
        ? `CERT-${new Date().getFullYear()}-${uid.slice(0, 6).toUpperCase()}`
        : '';

    tx.set(
      equityRef,
      {
        companyValuationLkr: Number(eq.companyValuationLkr || 5000000),
        investorPoolPercent: Number(eq.investorPoolPercent || 20),
        sharePriceLkr: sharePrice,
        totalShares: Number(eq.totalShares || 50000),
        founderShares: Number(eq.founderShares || 40000),
        investorPoolLimit: poolLimit,
        allocatedInvestorShares: allocated + shares,
        maxShareholders: maxHolders,
        activeShareholderCount: activeCount + 1,
        minDividendPayoutLkr: Number(eq.minDividendPayoutLkr || 5000),
        updatedAt: serverTimestamp(),
      },
      { merge: true }
    );

    tx.set(
      holderRef,
      {
        uid,
        name: cleanName,
        email: cleanEmail,
        phone: cleanPhone,
        nic: cleanNic,
        bankName: String(uData.bankName || ''),
        bankBranch: String(uData.bankBranch || ''),
        accountNumber: String(uData.accountNumber || ''),
        accountHolderName: String(uData.accountHolderName || cleanName),
        sharesOwned: shares,
        totalInvestedLkr: totalValue,
        certificateNo: cert,
        status: 'active',
        unpaidDividendBalanceLkr: 0,
        totalDividendsEarnedLkr: 0,
        totalDividendsPaidLkr: 0,
        joinedAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      },
      { merge: true }
    );

    tx.set(
      userRef,
      { status: 'active', approvedAt: serverTimestamp() },
      { merge: true }
    );

    if (shares > 0) {
      const stRef = doc(collection(database, 'share_transactions'));
      tx.set(stRef, {
        type: 'issue',
        shareholderUid: uid,
        shareholderName: cleanName,
        shares,
        pricePerShare: sharePrice,
        totalValueLkr: totalValue,
        certificateRef: cert,
        notes: 'Initial share allocation on web approval',
        performedBy: auth?.currentUser?.uid || 'admin',
        timestamp: serverTimestamp(),
      });
    }
  });

  await logActivity({
    action: 'shareholder_approved',
    category: 'Equity',
    title: 'Shareholder Sign-Up Approved',
    description: `Approved ${applicant.name} with ${shares} initial shares`,
    targetId: uid,
  });
}

export async function rejectPendingShareholder(applicant) {
  const database = requireDb();
  const uid = applicant.uid || applicant.id;
  await setDoc(
    doc(database, 'users', uid),
    { status: 'rejected', rejectedAt: serverTimestamp() },
    { merge: true }
  );
  await logActivity({
    action: 'shareholder_rejected',
    category: 'Equity',
    title: 'Shareholder Sign-Up Rejected',
    description: `Rejected ${applicant.name} (${applicant.email})`,
    targetId: uid,
  });
}

export async function resolveShareRequest(req, approve, adminNote = '') {
  const database = requireDb();
  const reqRef = doc(database, 'share_requests', req.id);
  const eqRef = doc(database, 'farm_settings', 'equity');
  const holderRef = doc(database, 'shareholders', req.shareholderUid);

  await runTransaction(database, async (tx) => {
    const rSnap = await tx.get(reqRef);
    if (!rSnap.exists() || rSnap.data()?.status !== 'pending') {
      throw new Error('Request is already resolved.');
    }
    if (!approve) {
      tx.update(reqRef, {
        status: 'rejected',
        adminResponseNote: adminNote.trim(),
        resolvedAt: serverTimestamp(),
      });
      return;
    }

    const eqSnap = await tx.get(eqRef);
    const hSnap = await tx.get(holderRef);
    if (!hSnap.exists()) throw new Error('Shareholder profile not found.');

    const eq = eqSnap.data() || {};
    const h = hSnap.data();
    const reqShares = Number(req.requestedShares || 0);
    const sharePrice = Number(eq.sharePriceLkr || 100);
    const allocated = Number(eq.allocatedInvestorShares || 0);
    const poolLimit = Number(eq.investorPoolLimit || 10000);
    const isBuyMore = req.requestType === 'buy_more';

    if (isBuyMore) {
      if (allocated + reqShares > poolLimit) {
        throw new Error(`Only ${poolLimit - allocated} shares available in pool.`);
      }
      const val = reqShares * sharePrice;
      tx.update(eqRef, {
        allocatedInvestorShares: allocated + reqShares,
        updatedAt: serverTimestamp(),
      });
      tx.update(holderRef, {
        sharesOwned: Number(h.sharesOwned || 0) + reqShares,
        totalInvestedLkr: Number(h.totalInvestedLkr || 0) + val,
        updatedAt: serverTimestamp(),
      });
      tx.set(doc(collection(database, 'share_transactions')), {
        type: 'issue',
        shareholderUid: req.shareholderUid,
        shareholderName: h.name || req.shareholderName,
        shares: reqShares,
        pricePerShare: sharePrice,
        totalValueLkr: val,
        certificateRef: h.certificateNo || '',
        notes: adminNote.trim() || 'Approved buy-more request',
        performedBy: auth?.currentUser?.uid || 'admin',
        timestamp: serverTimestamp(),
      });
    } else {
      const currentOwned = Number(h.sharesOwned || 0);
      if (reqShares > currentOwned) {
        throw new Error(`Requested buyback exceeds owned shares (${currentOwned}).`);
      }
      const remaining = currentOwned - reqShares;
      const val = reqShares * sharePrice;
      tx.update(eqRef, {
        allocatedInvestorShares: Math.max(0, allocated - reqShares),
        ...(remaining === 0
          ? { activeShareholderCount: Math.max(0, Number(eq.activeShareholderCount || 1) - 1) }
          : {}),
        updatedAt: serverTimestamp(),
      });
      tx.update(holderRef, {
        sharesOwned: remaining,
        totalInvestedLkr: Math.max(0, Number(h.totalInvestedLkr || 0) - val),
        ...(remaining === 0 ? { status: 'exited' } : {}),
        updatedAt: serverTimestamp(),
      });
      tx.set(doc(collection(database, 'share_transactions')), {
        type: 'buyback',
        shareholderUid: req.shareholderUid,
        shareholderName: h.name || req.shareholderName,
        shares: reqShares,
        pricePerShare: sharePrice,
        totalValueLkr: val,
        certificateRef: h.certificateNo || '',
        notes: adminNote.trim() || 'Approved buyback/exit request',
        performedBy: auth?.currentUser?.uid || 'admin',
        timestamp: serverTimestamp(),
      });
    }

    tx.update(reqRef, {
      status: 'approved',
      adminResponseNote: adminNote.trim(),
      resolvedAt: serverTimestamp(),
    });
  });

  await logActivity({
    action: approve ? 'share_request_approved' : 'share_request_rejected',
    category: 'Equity',
    title: `Share Request ${approve ? 'Approved' : 'Rejected'}`,
    description: `${req.shareholderName} — ${req.requestedShares} shares (${req.requestType})`,
    targetId: req.id,
  });
}

// ==================== SUPPORT CHAT ====================
export async function ensureParticipantChat({ uid, name, category }) {
  const database = requireDb();
  const chatId = `${category}_${uid}`;
  const chatRef = doc(database, 'support_chats', chatId);
  await setDoc(
    chatRef,
    {
      title: name || (category === 'shareholder' ? 'Investor Support' : 'Shop Support'),
      category,
      participantIds: arrayUnion(uid),
      participantNames: { [uid]: name || 'User' },
      status: 'open',
      createdAt: serverTimestamp(),
    },
    { merge: true }
  );
  return chatId;
}

export async function sendSupportMessage({
  chatId,
  senderId,
  senderName,
  senderRole,
  text,
  incrementAdminUnread = false,
}) {
  const database = requireDb();
  const clean = text.trim();
  if (!clean) return;
  const chatRef = doc(database, 'support_chats', chatId);
  await addDoc(collection(chatRef, 'messages'), {
    senderId,
    senderName,
    senderRole,
    text: clean,
    createdAt: serverTimestamp(),
    isRead: false,
  });
  await setDoc(
    chatRef,
    {
      lastMessage: clean,
      lastMessageSenderName: senderName,
      lastMessageAt: serverTimestamp(),
      ...(incrementAdminUnread ? { unreadByAdmin: increment(1) } : { unreadByAdmin: 0 }),
    },
    { merge: true }
  );
}

export async function markSupportChatReadByAdmin(chatId) {
  const database = requireDb();
  await updateDoc(doc(database, 'support_chats', chatId), {
    unreadByAdmin: 0,
  });
}

export async function toggleSupportChatStatus(chatId, currentStatus) {
  const database = requireDb();
  const next = String(currentStatus || 'open').toLowerCase() === 'resolved' ? 'open' : 'resolved';
  await updateDoc(doc(database, 'support_chats', chatId), {
    status: next,
    updatedAt: serverTimestamp(),
  });
}

// ==================== SETTINGS & RELEASES ====================
export async function saveMainFarmSettings(payload) {
  const database = requireDb();
  const cleanPayload = {
    companyName: payload.companyName.trim(),
    address: payload.address.trim(),
    contactNumber: payload.contactNumber.trim(),
    unitEggPrice: Number(payload.unitEggPrice || 40),
    maxHenCapacity: Math.floor(Number(payload.maxHenCapacity || 10000)),
    latestAdminVersion: (payload.latestAdminVersion || '').trim(),
    adminUpdateUrl: (payload.adminUpdateUrl || '').trim(),
    latestCustomerVersion: (payload.latestCustomerVersion || '').trim(),
    customerUpdateUrl: (payload.customerUpdateUrl || '').trim(),
    latestShareholderVersion: (payload.latestShareholderVersion || '').trim(),
    shareholderUpdateUrl: (payload.shareholderUpdateUrl || '').trim(),
    releaseNotes: (payload.releaseNotes || '').trim(),
    forceAdminUpdate: Boolean(payload.forceAdminUpdate),
    updatedAt: serverTimestamp(),
  };

  await setDoc(doc(database, 'farm_settings', 'main_settings'), cleanPayload, {
    merge: true,
  });
  await setDoc(
    doc(database, 'farm_metrics', 'current'),
    {
      unitEggPrice: cleanPayload.unitEggPrice,
      updatedAt: serverTimestamp(),
    },
    { merge: true }
  );
  await logActivity({
    action: 'farm_settings_saved',
    category: 'Settings',
    title: 'Farm Settings & Release Config Updated',
    description: `Unit price LKR ${cleanPayload.unitEggPrice.toFixed(2)} | Max capacity ${cleanPayload.maxHenCapacity}`,
    targetId: 'main_settings',
  });
}

export { where, orderBy, deleteDoc, doc, collection, setDoc, updateDoc, addDoc, serverTimestamp };
