// Catalogue seed: camera/library upload, aggregate ALL recognised spines (resolved + unresolved).
import { bindCameraButtons, uploadPhoto } from "/static/js/camera.js";

const els = {
  progress: document.getElementById("progress"),
  error: document.getElementById("error"),
  form: document.getElementById("seed-form"),
  tbody: document.querySelector("#seed-table tbody"),
};

// Key: tmdb_id when present, otherwise normalised title.
const collected = new Map();

function normaliseKey(s) {
  return s.toLowerCase().replace(/[^\w\s]+/g, " ").replace(/\s+/g, " ").trim();
}

function render() {
  els.tbody.innerHTML = "";
  if (!collected.size) {
    els.form.hidden = true;
    return;
  }
  els.form.hidden = false;
  for (const e of collected.values()) {
    const tr = document.createElement("tr");
    if (e.tmdb_id == null) tr.classList.add("needs-review");
    const yearVal = e.release_year != null ? e.release_year : "";
    tr.innerHTML = `
      <td><input type="checkbox" data-key="${e._key}" checked></td>
      <td>
        <input type="text" data-key="${e._key}" data-field="title"
               value="${escapeAttr(e.canonical_title)}" />
      </td>
      <td>
        <input type="number" data-key="${e._key}" data-field="year"
               value="${yearVal}" placeholder="—" min="1900" max="2099"
               style="width: 6em;" />
      </td>
      <td>
        <select data-key="${e._key}" data-field="format">
          <option value="bluray" ${e.format === "bluray" ? "selected" : ""}>Blu-ray</option>
          <option value="dvd" ${e.format === "dvd" ? "selected" : ""}>DVD</option>
        </select>
      </td>
      <td>${e.confidence}${e.tmdb_id == null ? " <em>(needs review)</em>" : ""}</td>`;
    els.tbody.appendChild(tr);
  }
}

function escapeAttr(s) {
  return String(s).replace(/&/g, "&amp;").replace(/"/g, "&quot;").replace(/</g, "&lt;");
}

async function handleFile(file) {
  els.error.hidden = true;
  els.progress.hidden = false;
  try {
    const recognised = await uploadPhoto({ file, purpose: "seed" });
    for (const s of recognised.spines || []) {
      const key = s.tmdb_id != null
        ? `tmdb:${s.tmdb_id}`
        : `title:${normaliseKey(s.raw_title)}`;
      if (collected.has(key)) continue;
      collected.set(key, {
        _key: key,
        tmdb_id: s.tmdb_id,
        canonical_title: s.canonical_title || s.raw_title,
        release_year: s.release_year,
        format: s.format_guess || "bluray",
        confidence: s.confidence,
      });
    }
    render();
  } catch (err) {
    console.error("seed: failed", err);
    els.error.hidden = false;
    els.error.textContent = "Recognition failed. Try again.";
  } finally {
    els.progress.hidden = true;
  }
}

document.addEventListener("DOMContentLoaded", () => {
  bindCameraButtons({
    buttonId: "btn-camera",
    fileInputId: "file-camera",
    onPicked: handleFile,
  });
  bindCameraButtons({
    buttonId: "btn-library",
    fileInputId: "file-library",
    onPicked: handleFile,
  });

  els.form.addEventListener("submit", async (event) => {
    event.preventDefault();
    const checks = els.tbody.querySelectorAll('input[type="checkbox"]');
    const entries = [];
    for (const c of checks) {
      if (!c.checked) continue;
      const key = c.dataset.key;
      const e = collected.get(key);
      const titleInput = els.tbody.querySelector(
        `input[data-key="${key}"][data-field="title"]`
      );
      const yearInput = els.tbody.querySelector(
        `input[data-key="${key}"][data-field="year"]`
      );
      const fmtSelect = els.tbody.querySelector(
        `select[data-key="${key}"][data-field="format"]`
      );
      const title = titleInput.value.trim();
      if (!title) continue;
      const yearRaw = yearInput.value.trim();
      const year = yearRaw === "" ? null : parseInt(yearRaw, 10);
      entries.push({
        tmdb_id: e.tmdb_id,
        canonical_title: title,
        release_year: Number.isFinite(year) ? year : null,
        format: fmtSelect.value,
        source_confidence: e.confidence,
      });
    }
    const r = await fetch("/api/catalogue/replace", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ entries }),
    });
    if (!r.ok) {
      els.error.hidden = false;
      els.error.textContent = `Replace failed (${r.status})`;
      return;
    }
    window.location.href = "/catalogue";
  });
});
