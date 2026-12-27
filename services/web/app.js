// SterlingLine merchant dashboard.
// F01: every API call carries a Keycloak access token from the authorization code
// flow with PKCE. The adapter is served from this site, not a CDN (the CSP in
// Step 3 will allow scripts from 'self' only).
// F02 is NOT fixed here on purpose: the innerHTML rendering stays until Step 3,
// so each finding has its own branch, PR and before-and-after evidence.
import Keycloak from "./vendor/keycloak-js/keycloak.js";

const API = "/api/v1";
const HOME = window.location.origin + "/";

const keycloak = new Keycloak({
  url: "http://localhost:8081",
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

async function load() {
  const a = await (await api("/accounts")).json();
  document.getElementById("acc").innerHTML = "<tr><th>ID</th><th>Owner</th><th>Balance</th></tr>" +
    a.map((x) => `<tr><td>${x.id}</td><td>${x.owner}</td><td>${gbp(x.balance_pence)}</td></tr>`).join("");
  const t = await (await api("/transfers")).json();
  document.getElementById("tx").innerHTML = "<tr><th>From</th><th>To</th><th>Amount</th><th>Status</th><th>Reason</th></tr>" +
    t.map((x) => `<tr><td>${x.from_account}</td><td>${x.to_account}</td><td>${gbp(x.amount_pence)}</td><td>${x.status}</td><td>${x.reason || ""}</td></tr>`).join("");
}

document.getElementById("f").onsubmit = async (e) => {
  e.preventDefault();
  const d = Object.fromEntries(new FormData(e.target));
  const res = await api("/transfers", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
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
