const assert = require('assert');
const { spawn } = require('child_process');

const BASE_URL = 'http://127.0.0.1:3000';

async function req(path, options = {}) {
  const res = await fetch(`${BASE_URL}${path}`, {
    headers: { 'Content-Type': 'application/json' },
    ...options,
  });
  const data = await res.json();
  if (!res.ok) throw new Error(`${res.status} ${path}: ${data.error}`);
  return data;
}

async function waitForServer(retries = 25) {
  for (let i = 0; i < retries; i++) {
    try {
      await fetch(`${BASE_URL}/api/categories`);
      return;
    } catch {
      await new Promise((r) => setTimeout(r, 300));
    }
  }
  throw new Error('Server did not start in time');
}

async function runTests() {
  const server = spawn('node', ['server.js'], { stdio: 'inherit' });
  try {
    await waitForServer();

    // Reset to clean state
    await req('/api/reset', { method: 'POST' });

    const dash = await req('/api/dashboard');
    assert.strictEqual(dash.kpis.total_bookings, 22, 'Expected 22 sample bookings');

    const est = await req('/api/fare-estimate?categoryId=1&distanceKm=6&durationMin=18');
    assert.strictEqual(est.estimated_fare, 139, 'Expected Mini 6km 18min fare = 139');

    // Full lifecycle: Book -> Assign -> Accept -> Start -> Complete -> Pay -> Rate
    const booked = await req('/api/rides', {
      method: 'POST',
      body: JSON.stringify({
        customerId: 2,
        categoryId: 1,
        pickupLocation: 'SS Puram, Tumakuru',
        dropLocation: 'Tumakuru Railway Station',
        distanceKm: 6.0,
        durationMin: 18,
      }),
    });
    assert.strictEqual(booked.ride_status, 'Requested');

    const assigned = await req(`/api/rides/${booked.ride_id}/assign`, {
      method: 'POST',
      body: JSON.stringify({ driverId: 1 }),
    });
    assert.strictEqual(assigned.ride_status, 'Assigned');

    const accepted = await req(`/api/rides/${booked.ride_id}/respond`, {
      method: 'POST',
      body: JSON.stringify({ driverId: 1, accept: true }),
    });
    assert.strictEqual(accepted.ride_status, 'Accepted');

    const ongoing = await req(`/api/rides/${booked.ride_id}/start`, {
      method: 'POST',
      body: JSON.stringify({ driverId: 1 }),
    });
    assert.strictEqual(ongoing.ride_status, 'Ongoing');

    const completed = await req(`/api/rides/${booked.ride_id}/complete`, {
      method: 'POST',
      body: JSON.stringify({ driverId: 1, actualDistanceKm: 6.4, surge: 1.0, discount: 10.0 }),
    });
    assert.strictEqual(completed.ride_status, 'Completed');
    assert.ok(Number(completed.final_fare) > 0, 'Expected finalized fare > 0');

    const paid = await req(`/api/rides/${booked.ride_id}/pay`, {
      method: 'POST',
      body: JSON.stringify({ customerId: 2, paymentMethod: 'UPI', simulateFail: false }),
    });
    assert.strictEqual(paid.payment.payment_status, 'Success');

    const rated = await req(`/api/rides/${booked.ride_id}/rate`, {
      method: 'POST',
      body: JSON.stringify({ customerId: 2, driverId: 1, score: 5, feedback: 'Great ride!' }),
    });
    assert.strictEqual(rated.score, 5);

    // ACID demos
    const atom = await req('/api/acid-demo', { method: 'POST', body: JSON.stringify({ demo: 'atomicity-rollback' }) });
    assert.strictEqual(atom.rolledBack, true);

    const guard = await req('/api/acid-demo', { method: 'POST', body: JSON.stringify({ demo: 'invalid-transition' }) });
    assert.ok(guard.errorCaught.includes('Invalid transition'));

    const dupPay = await req('/api/acid-demo', { method: 'POST', body: JSON.stringify({ demo: 'duplicate-payment' }) });
    assert.ok(dupPay.errorCaught.includes('already paid'));

    // Reset back to clean 22-ride sample dataset
    await req('/api/reset', { method: 'POST' });

    console.log('ALL END-TO-END TESTS PASSED!');
  } finally {
    server.kill();
  }
}

runTests().catch((err) => {
  console.error('TEST FAILED:', err);
  process.exit(1);
});
