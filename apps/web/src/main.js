import { formatMoney, parseAmount } from './money.js';

const list = document.querySelector('#accounts');
const status = document.querySelector('#status');

function render(accounts) {
  // textContent, never innerHTML: API data must not be able to inject markup (XSS).
  list.replaceChildren(...accounts.map((a) => {
    const row = document.createElement('li');
    const name = document.createElement('span');
    const balance = document.createElement('strong');
    name.textContent = a.name;
    balance.textContent = formatMoney(a.balance);
    row.append(name, balance);
    return row;
  }));
}

async function call(path, options) {
  const res = await fetch(path, options);
  if (!res.ok) throw new Error(`Request failed (${res.status})`);
  return res.json();
}

document.querySelector('#transfer').addEventListener('submit', async (event) => {
  event.preventDefault();
  const amount = parseAmount(new FormData(event.target).get('amount'));
  if (amount === null) { status.textContent = 'Enter a valid amount.'; return; }
  try {
    render(await call('/api/transfers', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ from: 'ACC-1', to: 'ACC-2', amount }),
    }));
    status.textContent = 'Transfer complete.';
  } catch (err) { status.textContent = err.message; }
});

call('/api/accounts').then(render).catch((err) => { status.textContent = err.message; });
