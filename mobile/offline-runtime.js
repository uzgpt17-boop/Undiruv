/* UNDIRUV PRO — collector offline runtime */
(function () {
  'use strict';
  const DB_NAME = 'undiruv-collector-offline-v1';
  const DB_VERSION = 1;
  let localDb;
  let onlineMode = navigator.onLine;
  let originalEnter, originalLoadCustomers, originalOpenCustomer, originalOpenPaymentModal;

  function openLocalDb() {
    if (localDb) return localDb;
    localDb = new Promise((resolve, reject) => {
      const req = indexedDB.open(DB_NAME, DB_VERSION);
      req.onupgradeneeded = () => {
        const db = req.result;
        if (!db.objectStoreNames.contains('customers')) db.createObjectStore('customers', { keyPath: 'contract_id' });
        if (!db.objectStoreNames.contains('operations')) db.createObjectStore('operations', { keyPath: 'id' });
        if (!db.objectStoreNames.contains('meta')) db.createObjectStore('meta', { keyPath: 'key' });
      };
      req.onsuccess = () => resolve(req.result);
      req.onerror = () => reject(req.error);
    });
    return localDb;
  }
  async function store(name, mode, fn) {
    const db = await openLocalDb();
    return new Promise((resolve, reject) => {
      const tx = db.transaction(name, mode);
      const result = fn(tx.objectStore(name));
      tx.oncomplete = () => resolve(result && result.result !== undefined ? result.result : result);
      tx.onerror = () => reject(tx.error);
      tx.onabort = () => reject(tx.error || new Error('Local transaction bekor qilindi'));
    });
  }
  async function putMany(name, rows) {
    const db = await openLocalDb();
    return new Promise((resolve, reject) => {
      const tx = db.transaction(name, 'readwrite'), os = tx.objectStore(name);
      rows.forEach(row => os.put(row));
      tx.oncomplete = resolve; tx.onerror = () => reject(tx.error);
    });
  }
  async function all(name) {
    const db = await openLocalDb();
    return new Promise((resolve, reject) => {
      const req = db.transaction(name).objectStore(name).getAll();
      req.onsuccess = () => resolve(req.result || []);
      req.onerror = () => reject(req.error);
    });
  }
  async function get(name, key) {
    const db = await openLocalDb();
    return new Promise((resolve, reject) => {
      const req = db.transaction(name).objectStore(name).get(key);
      req.onsuccess = () => resolve(req.result || null);
      req.onerror = () => reject(req.error);
    });
  }
  async function del(name, key) { return store(name, 'readwrite', os => os.delete(key)); }
  async function clearAll() {
    const db = await openLocalDb();
    await new Promise((resolve, reject) => {
      const tx = db.transaction(['customers','operations','meta'], 'readwrite');
      tx.objectStore('customers').clear(); tx.objectStore('operations').clear(); tx.objectStore('meta').clear();
      tx.oncomplete = resolve; tx.onerror = () => reject(tx.error);
    });
  }
  function statusBanner() {
    let el = document.getElementById('offlineSyncBanner');
    if (!el) {
      el = document.createElement('div');
      el.id = 'offlineSyncBanner';
      el.style.cssText = 'position:sticky;top:0;z-index:25;margin:0 0 12px;padding:10px 14px;border:1px solid #d9dde2;border-radius:12px;background:#fff;color:#17191d;font:700 12px system-ui;display:flex;justify-content:space-between;gap:8px;box-shadow:0 5px 20px #0000000a';
      const app = document.getElementById('appPanel');
      if (app) app.prepend(el);
    }
    if (!el) return;
    el.innerHTML = onlineMode
      ? '<span>● ONLINE · Sinxronlash faol</span><span id="offlinePendingCount">Tekshirilmoqda…</span>'
      : '<span>● OFFLINE · Mahalliy portfel ishlayapti</span><span id="offlinePendingCount">Navbat tekshirilmoqda…</span>';
    updatePendingCount().catch(() => {});
  }
  async function updatePendingCount() {
    const rows = await all('operations');
    const pending = rows.filter(x => x.status !== 'synced').length;
    const node = document.getElementById('offlinePendingCount');
    if (node) node.textContent = pending ? pending + ' ta sinxronlash kutilmoqda' : 'Hammasi sinxron';
  }
  async function backendReachable() {
    if (!navigator.onLine) return false;
    try {
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 4500);
      const response = await fetch(SUPABASE_URL + '/auth/v1/health', {
        method: 'GET', headers: { apikey: SUPABASE_KEY }, cache: 'no-store', signal: controller.signal
      });
      clearTimeout(timer);
      return response.ok || response.status < 500;
    } catch (_) { return false; }
  }
  async function cacheAssignedCustomers() {
    if (!navigator.onLine || !profile || profile.role !== 'collector') return;
    const rows = [];
    let from = 0, pageSize = 1000;
    while (true) {
      const { data, error } = await db.from('customers').select('*')
        .eq('assigned_employee', profile.user_id).eq('is_active', true)
        .order('customer_name', { ascending: true }).range(from, from + pageSize - 1);
      if (error) throw error;
      rows.push(...(data || []));
      if (!data || data.length < pageSize) break;
      from += pageSize;
    }
    await putMany('customers', rows);
    await store('meta', 'readwrite', os => os.put({ key: 'lastCustomerSync', value: new Date().toISOString(), count: rows.length, user_id: profile.user_id }));
    statusBanner();
    return rows.length;
  }
  function customerHtml(x) {
    const phones = Array.isArray(x.phone_numbers) ? x.phone_numbers.filter(Boolean).slice(0,2).join(' · ') : '';
    return '<button type="button" class="customer-card" data-customer="' + esc(x.contract_id) + '"><div class="customer-card-top"><span class="customer-contract">' + esc(x.contract_id) + '</span><span class="customer-category-label">' + esc(x.category || 'Kategoriyasiz') + '</span></div><h3>' + esc(x.customer_name) + '</h3><div class="customer-card-info"><span><small>Telefon</small><strong>' + esc(phones || 'Kiritilmagan') + '</strong></span><span><small>Manzil</small><strong>' + esc(x.address || 'Kiritilmagan') + '</strong></span></div><div class="customer-card-bottom"><span><small>Mas’ul xodim</small><strong>' + esc(x.assigned_employee_name || 'Siz') + '</strong></span><span class="customer-debt"><small>Qoldiq qarz</small><strong>' + money(x.current_debt) + '</strong></span></div><span class="customer-card-open">Batafsil ko‘rish →</span></button>';
  }
  async function offlineLoadCustomers() {
    const rows = await all('customers');
    const term = (customerSearch || '').trim().toLocaleLowerCase();
    const filtered = rows.filter(x => {
      const text = [x.contract_id, x.customer_name, x.address, ...(x.phone_numbers || [])].join(' ').toLocaleLowerCase();
      const cat = customerCategoryFilter === null || (customerCategoryFilter === '__UNCATEGORIZED__' ? !x.category : x.category === customerCategoryFilter);
      return cat && (!term || text.includes(term));
    });
    const start = customersPage * PAGE_SIZE, page = filtered.slice(start, start + PAGE_SIZE);
    $('customerCount').textContent = plain(filtered.length) + ' ta (offline)';
    $('customerPage').textContent = (customersPage + 1) + '-sahifa';
    $('prevCustomers').disabled = customersPage === 0;
    $('nextCustomers').disabled = start + PAGE_SIZE >= filtered.length;
    $('customerResultHint').textContent = 'Telefonga yuklangan portfel · ' + plain(rows.length) + ' ta mijoz';
    $('customerTable').innerHTML = page.length ? page.map(customerHtml).join('') : '<div class="empty">Mahalliy portfelda mijoz topilmadi.</div>';
    document.querySelectorAll('[data-customer]').forEach(b => b.onclick = () => openCustomer(b.dataset.customer));
  }
  function offlineCustomerModal(c) {
    const fields = [
      ['Shartnoma kodi', c.contract_id], ['Mijoz', c.customer_name], ['Kategoriya', c.category],
      ['Shartnoma sanasi', c.contract_date], ['Mahsulotlar', c.products], ['Kechikkan oylar', c.overdue_months],
      ['Grafik qarzi', money(c.schedule_debt)], ['Qolgan qarz', money(c.current_debt)],
      ['Oylik to‘lov', money(c.monthly_payment)], ['Mas’ul xodim', c.assigned_employee_name],
      ['Telefon', Array.isArray(c.phone_numbers) ? c.phone_numbers.join(', ') : ''],
      ['Manzil', c.address], ['Izoh', c.source_last_note]
    ];
    showModal('Mijoz kartochkasi · OFFLINE',
      '<div class="details">' + fields.map(x => '<div class="detail"><small>' + esc(x[0]) + '</small><strong>' + esc(x[1] || '—') + '</strong></div>').join('') + '</div>' +
      '<p class="hint" style="margin:12px 0">Internet yo‘q. Kiritilgan to‘lov mahalliy navbatda saqlanadi va internet qaytganda yuboriladi.</p>' +
      '<button id="offlinePayButton" style="width:100%">To‘lov kiritish</button>');
    $('offlinePayButton').onclick = () => offlinePaymentModal(c);
  }
  function offlinePaymentModal(c) {
    showModal('Offline to‘lov', '<div class="detail"><small>' + esc(c.customer_name) + ' · ' + esc(c.contract_id) + '</small><strong>Qoldiq: ' + money(c.current_debt) + '</strong></div><div class="field"><label>To‘lov summasi</label><input id="offlineAmount" type="number" min="1" step="0.01" placeholder="0"></div><div class="field"><label>Izoh</label><textarea id="offlineNote" rows="2"></textarea></div><div class="row"><button class="btn2" id="offlineCancel">Bekor qilish</button><button id="offlineSave">Telefonga saqlash</button></div>');
    $('offlineCancel').onclick = () => offlineCustomerModal(c);
    $('offlineSave').onclick = async () => {
      const amount = Number($('offlineAmount').value), note = $('offlineNote').value.trim();
      if (!Number.isFinite(amount) || amount <= 0) return toast('To‘lov summasini to‘g‘ri kiriting', true);
      if (amount > Number(c.current_debt || 0)) return toast('To‘lov qoldiq qarzdan katta bo‘lishi mumkin emas', true);
      const op = { id: crypto.randomUUID(), type: 'payment', contract_id: c.contract_id, amount, note, created_at: new Date().toISOString(), status: 'pending', user_id: profile.user_id };
      await store('operations', 'readwrite', os => os.put(op));
      c.current_debt = Math.max(0, Number(c.current_debt || 0) - amount);
      await store('customers', 'readwrite', os => os.put(c));
      closeModal(); toast('To‘lov telefonga saqlandi · sinxronlash kutilmoqda');
      statusBanner(); if (typeof loadCustomers === 'function') loadCustomers();
    };
  }
  async function syncPendingOperations() {
    if (!navigator.onLine || !profile || profile.role !== 'collector') return;
    const rows = (await all('operations')).filter(x => x.status !== 'synced');
    for (const op of rows) {
      if (op.type !== 'payment') continue;
      try {
        const { data, error } = await db.rpc('record_customer_payment_offline', {
          p_contract_id: op.contract_id, p_amount: op.amount, p_note: op.note || null, p_operation_id: op.id
        });
        if (error) throw error;
        op.status = 'synced'; op.server_payment_id = data; op.synced_at = new Date().toISOString();
        await store('operations', 'readwrite', os => os.put(op));
      } catch (e) {
        op.last_error = String(e.message || e); op.attempts = (op.attempts || 0) + 1;
        await store('operations', 'readwrite', os => os.put(op));
        break;
      }
    }
    statusBanner(); await updatePendingCount();
    if (rows.length && rows.every(x => x.status === 'synced')) {
      try { await cacheAssignedCustomers(); } catch (_) {}
    }
  }

  async function bootOfflineLayer() {
    originalEnter = enter; originalLoadCustomers = loadCustomers;
    originalOpenCustomer = openCustomer; originalOpenPaymentModal = openPaymentModal;

    enter = async function (u) {
      const hasNetwork = await backendReachable();
      onlineMode = hasNetwork;
      if (hasNetwork) {
        await originalEnter(u);
        if (profile && profile.role === 'collector') {
          await store('meta', 'readwrite', os => os.put({ key: 'profile', value: profile, user_id: u.id, cached_at: new Date().toISOString() }));
          try {
            const n = await cacheAssignedCustomers();
            toast(n + ' ta mijoz offline ishlash uchun yuklandi');
          } catch (e) { toast('Portfelni telefonga yuklashda xatolik: ' + e.message, true); }
        }
      } else {
        const cached = await get('meta', 'profile');
        if (!cached || cached.user_id !== u.id || !cached.value || !cached.value.active || cached.value.role !== 'collector') {
          $('loginMsg').textContent = 'Offline kirish uchun avval internet borida tizimga kirib, portfelni yuklang.';
          return;
        }
        user = u; profile = cached.value;
        pruneRoleInterface();
        $('loginPanel').classList.add('hidden'); $('appPanel').classList.remove('hidden');
        $('userName').textContent = profile.full_name; $('userRole').textContent = roleName(profile.role);
        $('avatar').textContent = (profile.full_name || 'U').trim().slice(0,1).toUpperCase();
        $('sidebarUserName').textContent = profile.full_name; $('sidebarUserRole').textContent = roleName(profile.role);
        $('sidebarAvatar').textContent = (profile.full_name || 'U').trim().slice(0,1).toUpperCase();
        document.querySelectorAll('.view').forEach(el => el.classList.remove('active'));
        $('view-customers').classList.add('active'); $('sparkPageTitle').textContent = 'Mijozlar portfeli';
        statusBanner(); await offlineLoadCustomers();
      }
    };

    loadCustomers = async function () {
      if (!navigator.onLine) return offlineLoadCustomers();
      return originalLoadCustomers();
    };
    openCustomer = async function (contractId) {
      if (navigator.onLine) return originalOpenCustomer(contractId);
      const c = await get('customers', contractId);
      if (!c) return toast('Mijoz offline portfelda topilmadi', true);
      offlineCustomerModal(c);
    };
    openPaymentModal = function (c) {
      if (!navigator.onLine) return offlinePaymentModal(c);
      return originalOpenPaymentModal(c);
    };

    window.addEventListener('online', async () => {
      onlineMode = true; statusBanner();
      if (profile && profile.role === 'collector') {
        await syncPendingOperations();
        try { const n = await cacheAssignedCustomers(); toast('Internet qaytdi · ' + n + ' ta mijoz yangilandi'); }
        catch (e) { toast('Sinxronlashda xatolik: ' + e.message, true); }
        loadCustomers();
      }
    });
    window.addEventListener('offline', () => { onlineMode = false; statusBanner(); if (profile && profile.role === 'collector') loadCustomers(); });
    const logout = $('logoutBtn');
    if (logout) logout.addEventListener('click', () => clearAll().catch(() => {}), true);
    statusBanner();
    if (navigator.onLine && profile && profile.role === 'collector') syncPendingOperations().catch(() => {});
    setInterval(() => { if (navigator.onLine && profile && profile.role === 'collector') syncPendingOperations().catch(() => {}); }, 45000);
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', () => bootOfflineLayer().catch(e => console.error(e)));
  else bootOfflineLayer().catch(e => console.error(e));
})();