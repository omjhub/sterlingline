// SterlingLine merchant dashboard.
// F01: every API call carries a Keycloak access token from the authorization code
// flow with PKCE. The adapter is served from this site, not a CDN (the CSP in
// Step 3 will allow scripts from 'self' only).
// F02: API data is only ever shown with textContent, never parsed as HTML.
import Keycloak from "./vendor/keycloak-js/keycloak.js";

const API = "/api/v1";
const HOME = window.location.origin + "/";

const keycloak = new Keycloak({
  url: window.location.origin, // Keycloak is behind the same HTTPS entry point (F07)
  realm: "sterlingline",
  clientId: "sterlingline-dashboard",
});

await keycloak.init({
  onLoad: "login-required", // no anonymous view: send the user to Keycloak first
  pkceMethod: "S256",
  checkLoginIframe: false, // relies on third-party cookies, which browsers now block
  redirectUri: HOME, // must match the client's exact redirect URI in the realm
});

const accounts = keycloak.tokenParsed.accounts || [];
document.getElementById("who").textContent =
  `${keycloak.tokenParsed.preferred_username} (${accounts.join(", ") || "no accounts"})`;
document.getElementById("logout").onclick = () => keycloak.logout({ redirectUri: HOME });
document.querySelector("input[name=from_account]").value = accounts[0] || "";

const msg = document.getElementById("msg");

async function api(path, options = {}) {
  try {
    await keycloak.updateToken(30); // refresh if it expires within 30 seconds
  } catch {
    return keycloak.login(); // refresh token expired too: sign in again
  }
  const res = await fetch(API + path, {
    ...options,
    headers: { ...(options.headers || {}), Authorization: `Bearer ${keycloak.token}` },
  });
  if (res.status === 401) keycloak.login();
  return res;
}

const gbp = (p) => (p / 100).toLocaleString("en-GB", { style: "currency", currency: "GBP" });

// Builds a table from plain values. textContent treats every value as text, so a
// stored "<img onerror=...>" is displayed, not run (F02, SR-02).
function render(tableId, headers, rows) {
  const table = document.getElementById(tableId);
  const head = document.createElement("tr");
  for (const h of headers) {
    const th = document.createElement("th");
    th.textContent = h;
    head.append(th);
  }
  const body = rows.map((cells) => {
    const tr = document.createElement("tr");
    for (const value of cells) {
      const td = document.createElement("td");
      td.textContent = value;
      tr.append(td);
    }
    return tr;
  });
  table.replaceChildren(head, ...body);
}

async function load() {
  const a = await (await api("/accounts")).json();
  render("acc", ["ID", "Owner", "Balance"], a.map((x) => [x.id, x.owner, gbp(x.balance_pence)]));
  const t = await (await api("/transfers")).json();
  render("tx", ["From", "To", "Amount", "Status", "Reason"],
    t.map((x) => [x.from_account, x.to_account, gbp(x.amount_pence), x.status, x.reason || ""]));
}

document.getElementById("f").onsubmit = async (e) => {
  e.preventDefault();
  const d = Object.fromEntries(new FormData(e.target));
  const res = await api("/transfers", {
    method: "POST",
    // One key per submitted payment; a network retry of this request reuses it (CR-09).
    headers: { "Content-Type": "application/json", "Idempotency-Key": crypto.randomUUID() },
    body: JSON.stringify({
      from_account: d.from_account,
      to_account: d.to_account,
      amount_pence: Math.round(d.amount_gbp * 100),
      reference: d.reference,
    }),
  });
  msg.textContent = res.status === 202 ? "Transfer accepted."
    : res.status === 403 ? "You can only send money from your own accounts."
    : `Transfer refused (${res.status}).`;
  if (res.status === 202) e.target.reset();
  document.querySelector("input[name=from_account]").value = accounts[0] || "";
  setTimeout(load, 800);
};

load();
setInterval(load, 3000);
