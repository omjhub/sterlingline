// Test cases for sterlingline-innerhtml-from-data (SR-02, F02).
function render(list, transfers) {
  for (const t of transfers) {
    const row = document.createElement("li");
    // ruleid: sterlingline-innerhtml-from-data
    row.innerHTML = t.from_account + " to " + t.to_account;
    list.appendChild(row);
  }
}

function renderSafely(list, transfers) {
  for (const t of transfers) {
    const row = document.createElement("li");
    // ok: sterlingline-innerhtml-from-data
    row.textContent = `${t.from_account} to ${t.to_account}`;
    list.appendChild(row);
  }
}

function clear(list) {
  // ok: sterlingline-innerhtml-from-data
  list.innerHTML = "";
}
