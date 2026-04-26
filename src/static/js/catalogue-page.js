// Catalogue page: per-field auto-save with debounce + visible save-state indicator.
// Why debounce on `input` (not just `change`): iOS Safari doesn't always fire
// blur when the user taps outside an input, so `change` is unreliable on mobile.
import { syncSnapshot } from "/static/js/catalogue-cache.js";

const DEBOUNCE_MS = 800;

document.addEventListener("DOMContentLoaded", () => {
  const status = document.getElementById("sync-status");
  const btn = document.getElementById("btn-sync");

  function reportSync(r) {
    status.textContent =
      r.status === "updated"
        ? `synced (${r.version})`
        : r.status === "unchanged"
          ? "snapshot up to date"
          : `sync ${r.status}`;
  }

  if (btn) {
    btn.addEventListener("click", async () => {
      status.textContent = "syncing…";
      reportSync(await syncSnapshot());
    });
  }
  syncSnapshot().then(reportSync, () => {
    status.textContent = "sync failed";
  });

  function showState(li, text, className) {
    const el = li.querySelector(".save-state");
    if (!el) return;
    el.textContent = text;
    el.className = `save-state ${className || ""}`;
  }

  async function patch(li, body) {
    const id = li.dataset.id;
    showState(li, "saving…", "saving");
    try {
      const r = await fetch(`/api/catalogue/entry/${id}`, {
        method: "PATCH",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(body),
      });
      if (r.ok) {
        showState(li, "saved ✓", "saved");
        setTimeout(() => showState(li, "", ""), 1500);
      } else {
        const text = await r.text().catch(() => "");
        console.error("catalogue: save failed", r.status, text);
        showState(li, `save failed (${r.status})`, "error");
      }
    } catch (err) {
      console.error("catalogue: save error", err);
      showState(li, "save failed (network)", "error");
    }
  }

  document.querySelectorAll("#catalogue-list .entry").forEach((li) => {
    const titleInput = li.querySelector('input[data-field="canonical_title"]');
    const yearInput = li.querySelector('input[data-field="release_year"]');
    const formatBtn = li.querySelector(".format-pill");
    const deleteBtn = li.querySelector(".btn-delete");

    const initial = {
      canonical_title: titleInput.value,
      release_year: yearInput.value,
      format: formatBtn.dataset.format,
    };

    let titleTimer = null;
    let yearTimer = null;

    function trySaveTitle() {
      const v = titleInput.value.trim();
      if (!v) return; // never PATCH an empty title
      if (v === initial.canonical_title) return;
      initial.canonical_title = v;
      patch(li, { canonical_title: v });
    }
    function trySaveYear() {
      const raw = yearInput.value.trim();
      if (raw === initial.release_year) return;
      initial.release_year = raw;
      const year = raw === "" ? null : parseInt(raw, 10);
      if (raw !== "" && !Number.isFinite(year)) return;
      patch(li, { release_year: year });
    }

    titleInput.addEventListener("input", () => {
      if (titleTimer) clearTimeout(titleTimer);
      titleTimer = setTimeout(trySaveTitle, DEBOUNCE_MS);
    });
    titleInput.addEventListener("change", () => {
      if (titleTimer) clearTimeout(titleTimer);
      trySaveTitle();
    });
    titleInput.addEventListener("blur", () => {
      if (titleTimer) clearTimeout(titleTimer);
      trySaveTitle();
    });

    yearInput.addEventListener("input", () => {
      if (yearTimer) clearTimeout(yearTimer);
      yearTimer = setTimeout(trySaveYear, DEBOUNCE_MS);
    });
    yearInput.addEventListener("change", () => {
      if (yearTimer) clearTimeout(yearTimer);
      trySaveYear();
    });
    yearInput.addEventListener("blur", () => {
      if (yearTimer) clearTimeout(yearTimer);
      trySaveYear();
    });

    formatBtn.addEventListener("click", () => {
      const next = formatBtn.dataset.format === "bluray" ? "dvd" : "bluray";
      formatBtn.dataset.format = next;
      formatBtn.classList.remove("format-bluray", "format-dvd");
      formatBtn.classList.add(`format-${next}`);
      formatBtn.textContent = next === "bluray" ? "BD" : "DVD";
      initial.format = next;
      patch(li, { format: next });
    });

    deleteBtn.addEventListener("click", async () => {
      if (!confirm(`Remove "${titleInput.value}"?`)) return;
      const id = li.dataset.id;
      const r = await fetch(`/api/catalogue/entry/${id}`, { method: "DELETE" });
      if (r.ok) li.remove();
      else console.error("catalogue: delete failed", r.status);
    });
  });
});
