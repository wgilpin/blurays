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
      li.addEventListener("click", () => {
        // Clear options from other items
        for (const child of resultsEl.children) {
          const opt = child.querySelector(".search-hit-options");
          if (opt) opt.remove();
        }

        const optsDiv = document.createElement("div");
        optsDiv.className = "search-hit-options";
        optsDiv.style.marginTop = "8px";
        optsDiv.style.display = "flex";
        optsDiv.style.gap = "8px";

        const btnAny = document.createElement("button");
        btnAny.textContent = "Any Format";
        btnAny.className = "btn-secondary";
        btnAny.style.padding = "4px 8px";
        btnAny.style.fontSize = "12px";
        btnAny.addEventListener("click", (evt) => {
          evt.stopPropagation();
          addWanted(hit.tmdb_id, null);
        });

        const btnBluray = document.createElement("button");
        btnBluray.textContent = "Blu-ray";
        btnBluray.className = "btn-secondary";
        btnBluray.style.padding = "4px 8px";
        btnBluray.style.fontSize = "12px";
        btnBluray.addEventListener("click", (evt) => {
          evt.stopPropagation();
          addWanted(hit.tmdb_id, "bluray");
        });

        const btnDvd = document.createElement("button");
        btnDvd.textContent = "DVD";
        btnDvd.className = "btn-secondary";
        btnDvd.style.padding = "4px 8px";
        btnDvd.style.fontSize = "12px";
        btnDvd.addEventListener("click", (evt) => {
          evt.stopPropagation();
          addWanted(hit.tmdb_id, "dvd");
        });

        optsDiv.appendChild(btnAny);
        optsDiv.appendChild(btnBluray);
        optsDiv.appendChild(btnDvd);
        li.appendChild(optsDiv);
      });
      resultsEl.appendChild(li);
    }
  } catch (err) {
    console.error("wanted: search failed", err);
  }
}

async function addWanted(tmdbId, format) {
  const r = await fetch("/api/wanted", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ tmdb_id: tmdbId, format: format }),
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
