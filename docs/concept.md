# Blu-ray / DVD Charity Shop Dedup App

## Problem

Will buys second-hand DVDs and Blu-rays from charity shops on a recurring basis, checking each charity shop he encounters. He currently relies on imperfect memory to avoid duplicate purchases and recently bought a film he already owned. The desired behaviour ("check what I own before buying") already exists; the current method (memory) is unreliable. Maintaining a typed list manually has been considered and rejected — the typing cost is precisely the reason no list exists today, so a list-based solution would not be adopted. The cost of inaction is occasional duplicate purchases (low monetary cost, mild irritation) plus the latent cost of missing wanted films when they appear on a shelf.

## Proposed change

A PWA installable on Android that lets the user (1) seed a personal catalogue by photographing their home Blu-ray/DVD shelves, (2) check unknown shop shelves by photographing them and receiving a plain three-bucket list — owned on Blu-ray, owned on DVD, not owned — with wanted-list hits highlighted, and (3) maintain a manually-curated wanted list of a small number of priority films. The app uses server-side multimodal recognition (the user has personal infrastructure available); the matching step works offline so it functions in shops with poor signal. There is no notification system; usage is entirely manually triggered at the moment of decision in the shop.

## Key decisions made during exploration

- **Three-state ownership, not binary**: each film is "not owned", "owned on DVD", or "owned on Blu-ray". A Blu-ray is worth buying even if the DVD is already owned (quality upgrade).
- **Wanted list any-format, dedup format-aware**: wanted-list matching ignores format (any copy is welcome); dedup distinguishes formats.
- **Match at title level, ignore edition variants**: director's cut vs theatrical vs extended are treated as the same film. Reduces false negatives in matching.
- **Spine-only recognition is the target case**: charity shop sections are typically small (~10–30 spines, often adjacent to CDs), so a single photo captures the whole section.
- **False negatives in recognition acceptable; false positives in ownership claims should be conservative**: the duplicate-purchase failure mode the app exists to prevent is specifically a false claim of non-ownership leading to repurchase, so when matching is uncertain, the app should err toward "we think you don't own this" rather than confidently claim ownership.
- **Catalogue maintenance is via periodic full re-photograph, not incremental updates**: simpler model, more robust to drift, matches actual user behaviour. Implies the seed/reseed flow must be cheap (target: a few minutes).
- **PWA + server, not local-only**: spine OCR is not viable on-device in 2026 at acceptable quality. Recognition runs server-side on the user's existing personal infrastructure (Coolify / Cloudflare tunnel). Matching runs offline (local catalogue cache).
- **Photo input supports both in-app camera and selection from Photos**: enables trust-building (re-test old photos as the pipeline improves), debugging (raw photo inspection), and use of the device's native camera when better.
- **Latency target: 10–20s per shop check**: opens up cheaper/slower vision models; no need to optimise for sub-5s.
- **TMDB as canonical title database**: standard, free for personal use, well-maintained.
- **Three-tier match confidence**: high (exact title + year), medium (fuzzy title), low (partial OCR). Low-confidence items shown as "unrecognised" in results, not silently dropped.
- **In scope for v1**: catalogue (seed via photos), shop check (three buckets + wanted highlight), wanted list (manual add).
- **Out of scope**: CDs / vinyl / books, watch status / ratings, sharing with other people, price tracking, notifications, automatic wanted-list import from elsewhere.

## Open questions

- **Box set handling**: treat as individual films if cheap to identify (TMDB knows boxset → constituent mapping; the recognition pipeline can flag a spine as "boxset"). Decide during implementation whether this is hard enough to defer to a v2 ("treat as one entry titled 'Bourne Trilogy'").
- **Seed step accuracy in practice**: target collection is <100 titles. Need to know real recognition accuracy on the actual home shelves before committing to the periodic-reseed maintenance model. If accuracy is poor, the manual correction step might be heavier than expected.
- **Failed-recognition retry UX**: rough plan is "retry once automatically, then tell user." Specific UX (what does "tell user" look like?) is a v1 design question.
- **What "owned on Blu-ray" means when the user owns a DVD-only boxset containing the film**: edge case in box set expansion. Probably resolves to "owned on DVD" but worth confirming during build.

## Red-team findings

The idea was probed against five objections. Three were withdrawn after pushback from the user, two survived only as minor sequencing notes:

- **The notes-app alternative (a typed text list)** was the strongest objection — cheap, zero build cost, solves ~80% of the problem. Killed by the user's observation that he would not maintain such a list (the demonstrated absence of one is evidence: if typing were viable, he'd already be doing it). The app's seed step ("photograph my shelves") has a fundamentally lower behaviour-change cost than the list's seed step ("type 100 titles"), making the app the lower-friction path despite being more complex to build.
- **Scope creep risk** survives only as a sequencing note: ship v1 (catalogue + shop check + wanted list) before adding anything else. The user's framing ("buying Blu-rays is fun, building apps is fun, win-win on creep") is honest and accepted.
- **Seed accuracy as the riskiest step** killed by collection size (<100 titles makes manual correction tractable) and explicit user commitment to a correction pass after initial seed.
- **Prior art (CLZ Movies, MyMovies)** does not cover the spine-photo-and-dedup flow; existing apps are barcode-centric. The user prefers the proposed approach. Worth a 5-minute final check before starting just to confirm no app has shipped this exact flow recently.
- **Wanted-list value reframe**: dedup is the product, wanted list is a useful flag on the result. The user accepted this framing and confirmed he'll seed the wanted list with a small number of priority films.

The idea survived. The strongest objection (the notes-app alternative) was specifically killed by user self-knowledge about behaviour, not hand-waved away — that's a strong signal.

## Feasibility flags

- **Spine OCR quality is the unknown**. Multimodal LLMs (Gemini Flash, Claude Haiku, GPT-4o) can OCR and parse spine text into structured titles, but accuracy on real charity shop shelf photos is empirical. Worth a quick spike before committing to the full build: take 5 photos of representative shelves, run them through a candidate model, see if title extraction is workable. If it isn't, the project pivots (front-cover photos? barcode mode?) before significant code is written.
- **Format detection from spines** is a secondary recognition challenge. Blu-ray cases have a blue stripe at the top, DVDs don't — visually distinct, but spine text often also includes "Blu-ray Disc" or similar. Should fall out of the same vision model call.
- **Offline matching** requires the catalogue to be cached locally on the device (IndexedDB in a PWA). Standard pattern, no concerns.

## Out of scope

- **Other media** (CDs, vinyl, books): same shape of problem but explicitly deferred. Avoids feature sprawl into a generic media collection app.
- **Watch status, ratings, notes**: would turn this into a Letterboxd clone. Not the problem being solved.
- **Sharing / multi-user**: collection is single-owner for v1, even though Will's partner watches some of the films. Defers a non-trivial design and auth question.
- **Price tracking**: nominal value, would clutter the data model.
- **Notifications / automatic wanted-list discovery**: usage is manually triggered. Rejecting notifications here keeps the app simple and respects "I check when I'm in a charity shop" as the entire interaction model.
- **Edition tracking** (director's cut vs theatrical etc.): explicitly accepted as same-film for matching.

## Ready for /specify?

**Yes, conditional on a feasibility spike.** Before writing a full spec, run a 30-minute experiment: photograph 5 representative shelves (a couple of home, a couple of charity shop if convenient, one mixed/awkward), pass them through the chosen vision model with a prompt asking for structured `[{title, year, format, confidence}]` output, and inspect the results. If the title extraction is workable at the user's accepted accuracy bar (some misses fine, no wild hallucinations), proceed to /specify. If not, pivot the recognition strategy before writing the spec.