// Wanted-list page: live TMDB picker + add via POST /api/wanted.
const input = document.getElementById("picker-input");
const resultsEl = document.getElementById("picker-results");

let debounceTimer = null;

function clearResults() {
  resultsEl.innerHTML = "";
}

async function search(query) {
  if (!query.trim()) {
    clearResults();
    return;
  }
  try {
    const r = await fetch(
      `/api/tmdb/search?q=${encodeURIComponent(query)}`
    );
    if (!r.ok) {
      clearResults();
      return;
    }
    const body = await r.json();
    resultsEl.innerHTML = "";
    for (const hit of body.results) {
      const li = document.createElement("li");
      li.textContent = `${hit.title}${hit.release_year ? ` (${hit.release_year})` : ""}`;
      li.style.cursor = "pointer";
      li.addEventListener("click", () => addWanted(hit.tmdb_id));
      resultsEl.appendChild(li);
    }
  } catch (err) {
    console.error("wanted: search failed", err);
  }
}

async function addWanted(tmdbId) {
  const r = await fetch("/api/wanted", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ tmdb_id: tmdbId }),
  });
  if (r.ok || r.status === 409) {
    window.location.reload();
  } else {
    console.error("wanted: add failed", r.status);
  }
}

input.addEventListener("input", (event) => {
  if (debounceTimer) clearTimeout(debounceTimer);
  debounceTimer = setTimeout(() => search(event.target.value), 250);
});
