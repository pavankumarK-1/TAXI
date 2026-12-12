let state = {
  customers: [],
  categories: [],
  drivers: [],
  rides: [],
};

async function api(url, options = {}) {
  const res = await fetch(url, {
    headers: { 'Content-Type': 'application/json' },
    ...options,
  });
  const data = await res.json();
  if (!res.ok) throw new Error(data.error || 'Request failed');
  return data;
}

function toast(msg, isError = false) {
  const container = document.getElementById('toastContainer');
  const el = document.createElement('div');
  el.className = `toast ${isError ? 'error' : ''}`;
  el.textContent = msg;
  container.appendChild(el);
  setTimeout(() => el.remove(), 4200);
}

function escapeHtml(val) {
  if (val === null || val === undefined) return '';
  return String(val)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;');
}

function renderTable(columns, rows) {
  if (!rows || !rows.length) return '<p style="color:#64748b;font-size:13px;">No records found.</p>';
  const head = columns.map((c) => `<th>${escapeHtml(c.label)}</th>`).join('');
  const body = rows
    .map((r) => `<tr>${columns.map((c) => `<td>${c.render ? c.render(r) : escapeHtml(r[c.key] ?? '—')}</td>`).join('')}</tr>`)
    .join('');
  return `<table><thead><tr>${head}</tr></thead><tbody>${body}</tbody></table>`;
}

// Navigation Tabs
document.getElementById('navTabs').addEventListener('click', (e) => {
  const btn = e.target.closest('.tab-btn');
  if (!btn) return;
  document.querySelectorAll('.tab-btn').forEach((b) => b.classList.remove('active'));
  document.querySelectorAll('.tab-panel').forEach((p) => p.classList.remove('active'));
  btn.classList.add('active');
  document.getElementById(`tab-${btn.dataset.tab}`).classList.add('active');

  if (btn.dataset.tab === 'dashboard') loadDashboard();
  if (btn.dataset.tab === 'rides') loadRides();
  if (btn.dataset.tab === 'drivers') loadDrivers();
  if (btn.dataset.tab === 'acid') loadSelectedView();
  if (btn.dataset.tab === 'complaints') loadComplaints();
});

// Reset DB
document.getElementById('resetDbBtn').addEventListener('click', async () => {
  try {
    await api('/api/reset', { method: 'POST' });
    toast('Database reset to initial sample data.');
    await initApp();
  } catch (err) {
    toast(err.message, true);
  }
});

// Load Dashboard
async function loadDashboard() {
  try {
    const data = await api('/api/dashboard');
    const k = data.kpis;
    const kpis = [
      { label: 'Active Customers', value: k.total_active_customers },
      { label: 'Available Drivers', value: `${k.available_drivers} / ${k.total_active_drivers}` },
      { label: 'Total Bookings', value: k.total_bookings },
      { label: 'Active Rides', value: k.active_rides },
      { label: 'Completed Rides', value: k.completed_rides },
      { label: 'Cancelled Rides', value: k.cancelled_rides },
      { label: 'Revenue Collected', value: `₹${Number(k.total_revenue_collected).toFixed(2)}` },
      { label: 'Open Complaints', value: k.open_complaints },
    ];
    document.getElementById('kpiGrid').innerHTML = kpis
      .map((item) => `<div class="kpi-card"><div class="kpi-label">${item.label}</div><div class="kpi-value">${item.value}</div></div>`)
      .join('');

    document.getElementById('activeRidesTable').innerHTML = renderTable([
      { label: 'ID', key: 'ride_id' },
      { label: 'Customer', key: 'customer_name' },
      { label: 'Category', key: 'category_name' },
      { label: 'Route', render: (r) => `${escapeHtml(r.pickup_location)} → ${escapeHtml(r.drop_location)}` },
      { label: 'Status', render: (r) => `<span class="badge badge-${r.status}">${r.status}</span>` },
      { label: 'Driver', render: (r) => escapeHtml(r.assigned_driver || 'Unassigned') },
    ], data.activeRides);

    document.getElementById('revenueSummaryTable').innerHTML = renderTable([
      { label: 'Category', key: 'category_name' },
      { label: 'Method', key: 'payment_method' },
      { label: 'Rides', key: 'total_rides' },
      { label: 'Gross Fare', render: (r) => `₹${Number(r.gross_fare).toFixed(2)}` },
      { label: 'Collected', render: (r) => `₹${Number(r.collected_revenue).toFixed(2)}` },
    ], data.revenueSummary);

    document.getElementById('recentPaymentsTable').innerHTML = renderTable([
      { label: 'Pay ID', key: 'payment_id' },
      { label: 'Ride', key: 'ride_id' },
      { label: 'Customer', key: 'customer_name' },
      { label: 'Amount', render: (r) => `₹${Number(r.amount).toFixed(2)}` },
      { label: 'Method', key: 'payment_method' },
      { label: 'Status', key: 'payment_status' },
      { label: 'Attempts', key: 'total_attempts' },
    ], data.recentPayments);
  } catch (err) {
    toast(err.message, true);
  }
}

// Booking Form & Live Fare Estimate
function fillRoute(pickup, drop, dist, dur) {
  document.getElementById('bookPickup').value = pickup;
  document.getElementById('bookDrop').value = drop;
  document.getElementById('bookDistance').value = dist;
  document.getElementById('bookDuration').value = dur;
  updateFareEstimate();
}

async function updateFareEstimate() {
  const categoryId = document.getElementById('bookCategory').value;
  const distanceKm = document.getElementById('bookDistance').value;
  const durationMin = document.getElementById('bookDuration').value;
  if (!categoryId || !distanceKm || !durationMin) return;
  try {
    const data = await api(`/api/fare-estimate?categoryId=${categoryId}&distanceKm=${distanceKm}&durationMin=${durationMin}`);
    document.getElementById('farePreviewValue').textContent = `₹${Number(data.estimated_fare).toFixed(2)}`;
  } catch (_) {}
}

['bookCategory', 'bookDistance', 'bookDuration'].forEach((id) => {
  document.getElementById(id).addEventListener('change', updateFareEstimate);
  document.getElementById(id).addEventListener('input', updateFareEstimate);
});

document.getElementById('bookingForm').addEventListener('submit', async (e) => {
  e.preventDefault();
  try {
    const created = await api('/api/rides', {
      method: 'POST',
      body: JSON.stringify({
        customerId: document.getElementById('bookCustomer').value,
        categoryId: document.getElementById('bookCategory').value,
        pickupLocation: document.getElementById('bookPickup').value.trim(),
        dropLocation: document.getElementById('bookDrop').value.trim(),
        distanceKm: document.getElementById('bookDistance').value,
        durationMin: document.getElementById('bookDuration').value,
      }),
    });
    toast(`Ride #${created.ride_id} booked! Status: ${created.ride_status}`);
    await loadRides();
  } catch (err) {
    toast(err.message, true);
  }
});

// Load Rides & Lifecycle Actions
async function loadRides() {
  try {
    const status = document.getElementById('rideStatusFilter').value;
    const url = status ? `/api/rides?status=${encodeURIComponent(status)}` : '/api/rides';
    const [rides, drivers] = await Promise.all([api(url), api('/api/drivers')]);
    state.rides = rides;
    state.drivers = drivers;

    document.getElementById('ridesTableWrap').innerHTML = renderTable([
      { label: 'ID', render: (r) => `<strong>#${r.ride_id}</strong>` },
      { label: 'Customer', key: 'customer_name' },
      { label: 'Category', key: 'category_name' },
      { label: 'Route', render: (r) => `${escapeHtml(r.pickup_location)} → ${escapeHtml(r.drop_location)}<br><small style="color:#64748b">${r.estimated_distance_km} km</small>` },
      { label: 'Status', render: (r) => `<span class="badge badge-${r.ride_status}">${r.ride_status}</span>` },
      { label: 'Driver', render: (r) => r.driver_name ? `${escapeHtml(r.driver_name)}<br><small style="color:#64748b">${escapeHtml(r.vehicle_number)}</small>` : '—' },
      { label: 'Fare / Pay', render: (r) => {
        const fare = r.final_fare ?? r.estimated_fare;
        const pay = r.payment_status ? `${r.payment_method} (${r.payment_status})` : (r.ride_status === 'Completed' ? 'Unpaid' : 'Est.');
        return `₹${Number(fare).toFixed(2)}<br><small style="color:#64748b">${escapeHtml(pay)}</small>`;
      }},
      { label: 'Actions', render: (r) => buildRideActions(r) },
    ], rides);
  } catch (err) {
    toast(err.message, true);
  }
}

function buildRideActions(r) {
  const btns = [];
  if (r.ride_status === 'Requested') {
    btns.push(`<button class="btn btn-sm btn-primary" onclick="openAssignModal(${r.ride_id}, '${escapeHtml(r.category_name)}')">Assign Driver</button>`);
    btns.push(`<button class="btn btn-sm btn-danger" onclick="cancelRide(${r.ride_id})">Cancel</button>`);
  } else if (r.ride_status === 'Assigned') {
    btns.push(`<button class="btn btn-sm btn-success" onclick="respondRide(${r.ride_id}, ${r.driver_id}, true)">Accept</button>`);
    btns.push(`<button class="btn btn-sm btn-warning" onclick="respondRide(${r.ride_id}, ${r.driver_id}, false)">Reject</button>`);
    btns.push(`<button class="btn btn-sm btn-danger" onclick="cancelRide(${r.ride_id})">Cancel</button>`);
  } else if (r.ride_status === 'Accepted') {
    btns.push(`<button class="btn btn-sm btn-primary" onclick="startRide(${r.ride_id}, ${r.driver_id})">Start Ride</button>`);
    btns.push(`<button class="btn btn-sm btn-danger" onclick="cancelRide(${r.ride_id})">Cancel</button>`);
  } else if (r.ride_status === 'Ongoing') {
    btns.push(`<button class="btn btn-sm btn-success" onclick="openCompleteModal(${r.ride_id}, ${r.driver_id}, ${r.estimated_distance_km})">Complete</button>`);
  } else if (r.ride_status === 'Completed') {
    if (r.payment_status !== 'Success') {
      btns.push(`<button class="btn btn-sm btn-primary" onclick="openPayModal(${r.ride_id}, ${r.customer_id}, ${r.final_fare})">Pay</button>`);
    }
    if (!r.rating_score && r.driver_id) {
      btns.push(`<button class="btn btn-sm btn-warning" onclick="openRateModal(${r.ride_id}, ${r.customer_id}, ${r.driver_id})">Rate</button>`);
    }
  }
  btns.push(`<button class="btn btn-sm btn-outline" onclick="openAuditModal(${r.ride_id})">Audit</button>`);
  return `<div class="action-group">${btns.join('')}</div>`;
}

// Ride Lifecycle Action Handlers
function openAssignModal(rideId, categoryName) {
  const eligible = state.drivers.filter((d) => d.category_name === categoryName && d.availability_status === 'Available');
  const options = eligible.length
    ? eligible.map((d) => `<option value="${d.driver_id}">${escapeHtml(d.full_name)} (${escapeHtml(d.registration_number)} · ★${d.avg_rating})</option>`).join('')
    : `<option value="">No available ${escapeHtml(categoryName)} drivers</option>`;

  showModal(`Assign Driver to Ride #${rideId}`, `
    <div class="form-stack">
      <p style="font-size:13px;color:#475569;margin:0;">Calls <code>sp_assign_driver(${rideId}, driver_id)</code> with row-level <code>FOR UPDATE</code> lock.</p>
      <label>Available ${escapeHtml(categoryName)} Drivers
        <select id="assignDriverSelect">${options}</select>
      </label>
      <button class="btn btn-primary" onclick="submitAssign(${rideId})" ${eligible.length ? '' : 'disabled'}>Confirm Assignment</button>
    </div>
  `);
}

async function submitAssign(rideId) {
  try {
    const driverId = document.getElementById('assignDriverSelect').value;
    await api(`/api/rides/${rideId}/assign`, { method: 'POST', body: JSON.stringify({ driverId }) });
    closeModal();
    toast(`Driver assigned to Ride #${rideId}`);
    await loadRides();
  } catch (err) {
    toast(err.message, true);
  }
}

async function respondRide(rideId, driverId, accept) {
  try {
    await api(`/api/rides/${rideId}/respond`, { method: 'POST', body: JSON.stringify({ driverId, accept }) });
    toast(accept ? `Driver accepted Ride #${rideId}` : `Driver rejected Ride #${rideId} (returned to Requested)`);
    await loadRides();
  } catch (err) {
    toast(err.message, true);
  }
}

async function startRide(rideId, driverId) {
  try {
    await api(`/api/rides/${rideId}/start`, { method: 'POST', body: JSON.stringify({ driverId }) });
    toast(`Ride #${rideId} is now Ongoing`);
    await loadRides();
  } catch (err) {
    toast(err.message, true);
  }
}

function openCompleteModal(rideId, driverId, estDist) {
  showModal(`Complete Ride #${rideId}`, `
    <div class="form-stack">
      <p style="font-size:13px;color:#475569;margin:0;">Calls <code>sp_complete_ride</code>: calculates distance/time fare + 5% GST, frees driver, increments trips.</p>
      <label>Actual Distance (km)
        <input type="number" id="compDist" value="${estDist}" step="0.1" min="0.5" />
      </label>
      <div class="two-col-sm">
        <label>Surge Multiplier
          <input type="number" id="compSurge" value="1.00" step="0.1" min="1.0" max="3.0" />
        </label>
        <label>Discount (₹)
          <input type="number" id="compDiscount" value="0.00" step="5" min="0" />
        </label>
      </div>
      <button class="btn btn-success" onclick="submitComplete(${rideId}, ${driverId})">Complete &amp; Finalize Fare</button>
    </div>
  `);
}

async function submitComplete(rideId, driverId) {
  try {
    await api(`/api/rides/${rideId}/complete`, {
      method: 'POST',
      body: JSON.stringify({
        driverId,
        actualDistanceKm: document.getElementById('compDist').value,
        surge: document.getElementById('compSurge').value,
        discount: document.getElementById('compDiscount').value,
      }),
    });
    closeModal();
    toast(`Ride #${rideId} completed & fare finalized!`);
    await loadRides();
  } catch (err) {
    toast(err.message, true);
  }
}

async function cancelRide(rideId) {
  const reason = prompt(`Reason for cancelling Ride #${rideId}:`, 'Change of plans');
  if (reason === null) return;
  try {
    await api(`/api/rides/${rideId}/cancel`, { method: 'POST', body: JSON.stringify({ cancelledBy: 'Customer', reason }) });
    toast(`Ride #${rideId} cancelled.`);
    await loadRides();
  } catch (err) {
    toast(err.message, true);
  }
}

function openPayModal(rideId, customerId, amount) {
  showModal(`Process Payment — Ride #${rideId}`, `
    <div class="form-stack">
      <div class="fare-preview"><span>Total Payable (incl. 5% GST)</span><strong>₹${Number(amount).toFixed(2)}</strong></div>
      <label>Payment Method
        <select id="payMethod">
          <option value="UPI">UPI</option>
          <option value="Card">Card</option>
          <option value="Cash">Cash</option>
        </select>
      </label>
      <label style="flex-direction:row;align-items:center;gap:8px;">
        <input type="checkbox" id="paySimFail" /> Simulate Gateway Failure (tests audit log)
      </label>
      <button class="btn btn-primary" onclick="submitPay(${rideId}, ${customerId})">Pay Now</button>
    </div>
  `);
}

async function submitPay(rideId, customerId) {
  try {
    const res = await api(`/api/rides/${rideId}/pay`, {
      method: 'POST',
      body: JSON.stringify({
        customerId,
        paymentMethod: document.getElementById('payMethod').value,
        simulateFail: document.getElementById('paySimFail').checked,
      }),
    });
    closeModal();
    toast(`Payment ${res.payment.payment_status} for Ride #${rideId}`);
    await loadRides();
  } catch (err) {
    toast(err.message, true);
  }
}

function openRateModal(rideId, customerId, driverId) {
  showModal(`Rate Driver — Ride #${rideId}`, `
    <div class="form-stack">
      <label>Score (1 to 5 Stars)
        <select id="rateScore">
          <option value="5">5 — Excellent</option>
          <option value="4">4 — Good</option>
          <option value="3">3 — Average</option>
          <option value="2">2 — Poor</option>
          <option value="1">1 — Very Bad</option>
        </select>
      </label>
      <label>Feedback
        <textarea id="rateFeedback" rows="3" placeholder="Smooth ride!"></textarea>
      </label>
      <button class="btn btn-warning" onclick="submitRate(${rideId}, ${customerId}, ${driverId})">Submit Rating</button>
    </div>
  `);
}

async function submitRate(rideId, customerId, driverId) {
  try {
    await api(`/api/rides/${rideId}/rate`, {
      method: 'POST',
      body: JSON.stringify({
        customerId,
        driverId,
        score: document.getElementById('rateScore').value,
        feedback: document.getElementById('rateFeedback').value,
      }),
    });
    closeModal();
    toast('Rating saved! Trigger trg_update_driver_avg_rating recalculated driver rating.');
    await loadRides();
  } catch (err) {
    toast(err.message, true);
  }
}

async function openAuditModal(rideId) {
  try {
    const data = await api(`/api/rides/${rideId}`);
    const historyHtml = renderTable([
      { label: 'Old', key: 'old_status' },
      { label: 'New', key: 'new_status' },
      { label: 'By', key: 'changed_by' },
      { label: 'Remarks', key: 'remarks' },
      { label: 'Time', render: (h) => new Date(h.changed_at).toLocaleString() },
    ], data.statusHistory);

    const fareHtml = data.fareDetails
      ? `<p style="font-size:13px;">Base: ₹${data.fareDetails.base_fare} | Distance: ₹${data.fareDetails.distance_fare} | Time: ₹${data.fareDetails.time_fare} | Surge: ${data.fareDetails.surge_multiplier}x | Tax (5%): ₹${data.fareDetails.tax_amount} | Discount: ₹${data.fareDetails.discount_amount} | <strong>Total: ₹${data.fareDetails.total_fare}</strong></p>`
      : '<p style="color:#64748b;font-size:13px;">Fare not finalized yet.</p>';

    const txnHtml = renderTable([
      { label: 'Gateway Ref', key: 'gateway_ref' },
      { label: 'Status', key: 'attempt_status' },
      { label: 'Failure Reason', key: 'failure_reason' },
      { label: 'Time', render: (t) => new Date(t.attempted_at).toLocaleString() },
    ], data.paymentTransactions);

    showModal(`Ride #${rideId} — Database Audit Trail`, `
      <div class="audit-section"><h4>Status History (trg_log_ride_status_change)</h4>${historyHtml}</div>
      <div class="audit-section"><h4>Fare Breakdown (fare_details)</h4>${fareHtml}</div>
      <div class="audit-section"><h4>Payment Gateway Audit (trg_audit_payment_transaction)</h4>${txnHtml}</div>
    `);
  } catch (err) {
    toast(err.message, true);
  }
}

// Drivers Tab
async function loadDrivers() {
  try {
    const drivers = await api('/api/drivers');
    state.drivers = drivers;
    document.getElementById('driversTableWrap').innerHTML = renderTable([
      { label: 'ID', key: 'driver_id' },
      { label: 'Driver', render: (d) => `<strong>${escapeHtml(d.full_name)}</strong><br><small style="color:#64748b">${escapeHtml(d.license_number)}</small>` },
      { label: 'Vehicle', render: (d) => `${escapeHtml(d.model_name)} (${escapeHtml(d.category_name)})<br><small style="color:#64748b">${escapeHtml(d.registration_number)}</small>` },
      { label: 'Location', render: (d) => escapeHtml(d.current_area || '—') },
      { label: 'Status', render: (d) => `<span class="badge badge-${d.availability_status}">${d.availability_status}</span>` },
      { label: 'Rating', render: (d) => `★ ${Number(d.avg_rating).toFixed(2)}` },
      { label: 'Trips', key: 'total_trips' },
      { label: 'Gross', render: (d) => `₹${Number(d.gross_fare_total || 0).toFixed(2)}` },
      { label: 'Net (80%)', render: (d) => `<strong>₹${Number(d.net_driver_earnings || 0).toFixed(2)}</strong>` },
      { label: 'Toggle', render: (d) => d.availability_status === 'Busy' ? '<small style="color:#64748b">On Ride</small>' :
        `<button class="btn btn-sm btn-outline" onclick="toggleDriverAvail(${d.driver_id}, '${d.availability_status === 'Available' ? 'Offline' : 'Available'}')">Set ${d.availability_status === 'Available' ? 'Offline' : 'Available'}</button>` },
    ], drivers);
  } catch (err) {
    toast(err.message, true);
  }
}

async function toggleDriverAvail(driverId, nextStatus) {
  try {
    await api(`/api/drivers/${driverId}/availability`, {
      method: 'PATCH',
      body: JSON.stringify({ availability_status: nextStatus }),
    });
    toast(`Driver #${driverId} is now ${nextStatus}`);
    await loadDrivers();
  } catch (err) {
    toast(err.message, true);
  }
}

// ACID & SQL Views Tab
async function runAcidDemo(demo) {
  try {
    const res = await api('/api/acid-demo', {
      method: 'POST',
      body: JSON.stringify({ demo }),
    });
    const box = document.getElementById('acidDemoResult');
    box.classList.remove('hidden');
    box.textContent = JSON.stringify(res, null, 2);
    toast(`${res.title} executed`);
  } catch (err) {
    toast(err.message, true);
  }
}

async function loadSelectedView() {
  try {
    const viewName = document.getElementById('viewSelector').value;
    const data = await api(`/api/views/${viewName}`);
    const rows = data.rows;
    if (!rows.length) {
      document.getElementById('viewExplorerTable').innerHTML = '<p style="color:#64748b">View returned 0 rows.</p>';
      return;
    }
    const cols = Object.keys(rows[0]).map((k) => ({ label: k, key: k }));
    document.getElementById('viewExplorerTable').innerHTML = renderTable(cols, rows);
  } catch (err) {
    toast(err.message, true);
  }
}

async function runCustomSql() {
  try {
    const sql = document.getElementById('sqlInput').value;
    const data = await api('/api/sql', { method: 'POST', body: JSON.stringify({ sql }) });
    if (!data.rows.length) {
      document.getElementById('sqlResultTable').innerHTML = '<p style="color:#64748b">0 rows returned.</p>';
      return;
    }
    const cols = Object.keys(data.rows[0]).map((k) => ({ label: k, key: k }));
    document.getElementById('sqlResultTable').innerHTML = renderTable(cols, data.rows);
    toast(`Query returned ${data.rowCount} row(s).`);
  } catch (err) {
    toast(err.message, true);
  }
}

// Complaints Tab
async function loadComplaints() {
  try {
    const rows = await api('/api/complaints');
    document.getElementById('complaintsTableWrap').innerHTML = renderTable([
      { label: 'ID', key: 'complaint_id' },
      { label: 'Ride', key: 'ride_id' },
      { label: 'Customer', key: 'customer_name' },
      { label: 'Category', key: 'category' },
      { label: 'Description', key: 'description' },
      { label: 'Status', key: 'resolution_status' },
      { label: 'Update', render: (c) => `
        <select onchange="updateComplaintStatus(${c.complaint_id}, this.value)">
          ${['Open', 'InProgress', 'Resolved', 'Closed'].map((s) => `<option value="${s}" ${c.resolution_status === s ? 'selected' : ''}>${s}</option>`).join('')}
        </select>
      ` },
    ], rows);
  } catch (err) {
    toast(err.message, true);
  }
}

async function updateComplaintStatus(id, resolution_status) {
  try {
    await api(`/api/complaints/${id}`, { method: 'PATCH', body: JSON.stringify({ resolution_status }) });
    toast(`Complaint #${id} marked ${resolution_status}`);
  } catch (err) {
    toast(err.message, true);
  }
}

document.getElementById('complaintForm').addEventListener('submit', async (e) => {
  e.preventDefault();
  try {
    await api('/api/complaints', {
      method: 'POST',
      body: JSON.stringify({
        rideId: document.getElementById('compRideId').value,
        customerId: document.getElementById('compCustomer').value,
        category: document.getElementById('compCategory').value,
        description: document.getElementById('compDesc').value,
      }),
    });
    document.getElementById('compDesc').value = '';
    toast('Complaint submitted.');
    await loadComplaints();
  } catch (err) {
    toast(err.message, true);
  }
});

// Modal helpers
function showModal(title, html) {
  document.getElementById('modalTitle').textContent = title;
  document.getElementById('modalBody').innerHTML = html;
  document.getElementById('modalBackdrop').classList.remove('hidden');
}

function closeModal(e) {
  if (e && e.target !== document.getElementById('modalBackdrop')) return;
  document.getElementById('modalBackdrop').classList.add('hidden');
}

// Init
async function initApp() {
  const [customers, categories] = await Promise.all([api('/api/customers'), api('/api/categories')]);
  state.customers = customers;
  state.categories = categories;

  const custOptions = customers.map((c) => `<option value="${c.customer_id}">${escapeHtml(c.full_name)} (${escapeHtml(c.phone_number)})</option>`).join('');
  document.getElementById('bookCustomer').innerHTML = custOptions;
  document.getElementById('compCustomer').innerHTML = custOptions;

  document.getElementById('bookCategory').innerHTML = categories
    .map((c) => `<option value="${c.category_id}">${escapeHtml(c.category_name)} — ₹${c.base_fare} base + ₹${c.per_km_rate}/km</option>`)
    .join('');

  await Promise.all([loadDashboard(), loadRides(), loadDrivers(), updateFareEstimate()]);
}

initApp().catch((err) => toast(err.message, true));
