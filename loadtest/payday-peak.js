// Payday peak load test: run with `k6 run loadtest/payday-peak.js`
// Models the transfer spike on the last working day of the month.
import http from "k6/http";
import { check, sleep } from "k6";

export const options = {
  stages: [
    { duration: "1m", target: 20 },
    { duration: "3m", target: 150 },
    { duration: "1m", target: 0 },
  ],
  thresholds: {
    http_req_failed: ["rate<0.001"],
    http_req_duration: ["p(95)<800"],
  },
};

const BASE = __ENV.BASE_URL || "http://localhost:8000";
const accounts = ["ACC001", "ACC002", "ACC003", "ACC004"];

export default function () {
  const from = accounts[Math.floor(Math.random() * accounts.length)];
  let to = accounts[Math.floor(Math.random() * accounts.length)];
  if (to === from) to = accounts[(accounts.indexOf(from) + 1) % accounts.length];
  const res = http.post(
    `${BASE}/api/v1/transfers`,
    JSON.stringify({ from_account: from, to_account: to, amount_pence: 1000 + Math.floor(Math.random() * 500000) }),
    { headers: { "Content-Type": "application/json" } },
  );
  check(res, { accepted: (r) => r.status === 202 });
  sleep(1);
}
