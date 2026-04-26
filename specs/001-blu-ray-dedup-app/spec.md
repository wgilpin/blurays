# Feature Specification: Blu-ray / DVD Charity Shop Dedup App

**Feature Branch**: `001-blu-ray-dedup-app`
**Created**: 2026-04-26
**Status**: Draft
**Input**: User description: "app as per @docs/concept.md"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Check a charity shop shelf for duplicates (Priority: P1)

The user is standing in front of a Blu-ray/DVD section in a charity shop (typically 10–30 spines). They open the app on their phone, photograph the section, and within seconds see a plain three-bucket list: which films on that shelf they already own on Blu-ray, which they already own on DVD, and which they don't own at all. They use that list to decide what to buy without risking a duplicate purchase.

**Why this priority**: This is the entire reason the product exists. Every other feature is in service of this single moment. Without it, the app delivers no value. Duplicate purchases are the failure mode it is designed to prevent.

**Independent Test**: Pre-load a small test catalogue (manually or via the seed flow), photograph a representative shelf, and verify the result correctly partitions the visible films into the three buckets with appropriate confidence handling.

**Acceptance Scenarios**:

1. **Given** the user has a populated catalogue and is viewing a shelf containing a film they own on DVD, **When** they photograph the shelf, **Then** that film appears in the "owned on DVD" bucket (signalling that a Blu-ray copy on the shelf would be a worthwhile upgrade).
2. **Given** the user has a populated catalogue and is viewing a shelf containing a film they don't own, **When** they photograph the shelf, **Then** that film appears in the "not owned" bucket.
3. **Given** the user has a populated catalogue and is viewing a shelf containing a film they own on Blu-ray, **When** they photograph the shelf, **Then** that film appears in the "owned on Blu-ray" bucket.
4. **Given** the user is in a charity shop with poor mobile signal, **When** they photograph a shelf after recognition has completed, **Then** matching against their catalogue still works (the matching step does not require connectivity).
5. **Given** a spine on the shelf cannot be reliably recognised, **When** the result is returned, **Then** the unrecognised spine is shown explicitly as "unrecognised" rather than silently dropped or guessed into a bucket.
6. **Given** the recognition pipeline is uncertain about ownership, **When** the result is returned, **Then** the system errs toward "not owned" rather than confidently claiming ownership (so the user is never falsely reassured that a film is a duplicate when it isn't).

---

### User Story 2 - Seed and re-seed the personal catalogue from home shelf photos (Priority: P2)

The user photographs each of their home Blu-ray/DVD shelves to populate (or refresh) their personal catalogue. The app extracts titles and formats from the photos and presents the result for the user to verify and correct. The whole seeding pass is intended to take minutes, not hours, so that the user is willing to repeat it periodically rather than maintain incremental updates.

**Why this priority**: User Story 1 is useless without a catalogue. The app's entire premise rests on the seed step being cheap enough that the user will actually do it (the demonstrated absence of a typed list is evidence that any high-friction seeding mechanism would not be adopted). This story exists to make P1 viable in practice.

**Independent Test**: Photograph a representative set of home shelves (target collection size <100 titles), confirm the resulting catalogue is reviewable and correctable, and verify that the time-to-completion is within the acceptable budget.

**Acceptance Scenarios**:

1. **Given** the user has photographed all their home shelves, **When** seeding completes, **Then** the catalogue contains an entry per recognised film with format (DVD or Blu-ray) and a confidence indication.
2. **Given** the seeding result contains a low-confidence or wrong entry, **When** the user reviews the catalogue, **Then** they can correct, add, or remove entries before committing.
3. **Given** the user previously seeded the catalogue and their collection has changed, **When** they re-seed, **Then** the previous catalogue is replaced by the new one (no incremental-merge complexity).
4. **Given** a film exists in multiple editions (e.g. director's cut and theatrical), **When** the catalogue is built, **Then** the film is represented as a single title-level entry rather than separate edition entries.

---

### User Story 3 - Maintain a wanted list and have it surface in shop checks (Priority: P3)

The user manually maintains a small wanted list of priority films. When a wanted film appears on a shop shelf during a check, it is visually highlighted in the result so the user notices it even if they're scanning the bucket list quickly.

**Why this priority**: Adds value but is not essential to the core dedup function. The dedup check is the product; the wanted list is a useful flag layered on top of it.

**Independent Test**: Add a small set of priority films to the wanted list, run a shop check on a shelf containing one of those films, and verify it is highlighted in the result.

**Acceptance Scenarios**:

1. **Given** the user wants to add a film to their wanted list, **When** they enter a title, **Then** the app accepts the entry and stores it for future shop checks.
2. **Given** a wanted film appears on a photographed shop shelf, **When** the result is shown, **Then** that film is visually distinct from other "not owned" entries so it stands out.
3. **Given** a wanted film matches against the shelf, **When** matching, **Then** format is ignored (any copy of the wanted film is a hit, regardless of DVD vs Blu-ray).

---

### Edge Cases

- **Box sets in the user's catalogue**: A box set spine (e.g. "Bourne Trilogy") covers multiple constituent films. v1 treats the box set as a single catalogue entry under the set's title; constituent-film expansion is deferred. A user owning a DVD-only box set that contains a film does not have a separate ownership claim on that constituent film in v1.
- **Failed shelf recognition**: If a shelf photo cannot be recognised at all, the user is told and offered a manual retry. Recognition failures are surfaced, not silently swallowed.
- **Mixed shelves (films adjacent to CDs/games)**: Non-film items on the shelf should not produce false catalogue entries; they appear (if at all) as low-confidence "unrecognised" items the user can ignore.
- **Same title, different year**: Two films sharing a title (e.g. remakes) should be distinguished by year where the recognition step provides one; if the year is missing, the result lists candidates rather than guessing.
- **Wanted-list duplicate of an owned film**: If the user adds a film they already own to the wanted list, the shop check should reflect ownership (they already have it) and not also flag it as wanted — owned status takes precedence.
- **Re-seed mid-session**: A re-seed replaces the catalogue atomically; a shop check started before re-seed completion uses the previous catalogue snapshot.

## Requirements *(mandatory)*

### Functional Requirements

**Shop check (P1):**

- **FR-001**: The system MUST accept a photograph of a shop shelf as input, either captured live in the app or selected from the device's photo library.
- **FR-002**: The system MUST extract individual film titles (with year and format where detectable) from the shelf photograph.
- **FR-003**: The system MUST classify each recognised film into one of three buckets relative to the user's catalogue: "owned on Blu-ray", "owned on DVD", or "not owned".
- **FR-004**: The system MUST distinguish ownership format (DVD vs Blu-ray) so that a Blu-ray spine of a DVD-owned film is correctly surfaced as a worthwhile upgrade rather than a duplicate.
- **FR-005**: The system MUST treat edition variants (director's cut, theatrical, extended, etc.) as the same film for matching purposes.
- **FR-006**: The system MUST report low-confidence or unrecognised spines explicitly (as "unrecognised") rather than guessing them into a bucket or silently dropping them.
- **FR-007**: When matching is uncertain, the system MUST err toward classifying a film as "not owned" rather than confidently claiming ownership (conservative on ownership claims).
- **FR-008**: The matching step (catalogue lookup against recognised titles) MUST function without internet connectivity, so the app remains usable inside shops with poor signal once the catalogue has been synced to the device.
- **FR-009**: The shop check MUST complete end-to-end (photo capture to bucketed result) in a time consistent with use at the point of decision in a shop.

**Catalogue (P2):**

- **FR-010**: The user MUST be able to seed their personal catalogue by photographing their home shelves.
- **FR-011**: The system MUST produce a reviewable catalogue listing each recognised entry with its detected format and a confidence indication.
- **FR-012**: The user MUST be able to correct, add, or remove entries in the catalogue after recognition.
- **FR-013**: The system MUST support full re-seeding (replacing the catalogue) rather than requiring incremental updates.
- **FR-014**: The catalogue MUST persist on the user's device across sessions and survive normal app/browser usage.
- **FR-015**: The catalogue MUST be available for offline matching during a shop check.

**Wanted list (P3):**

- **FR-016**: The user MUST be able to add films to a wanted list manually.
- **FR-017**: The user MUST be able to view and remove entries from the wanted list.
- **FR-018**: When a wanted film is detected on a shop shelf, the result MUST visually highlight that film distinctly from other entries.
- **FR-019**: Wanted-list matches MUST be format-agnostic (any copy of the wanted film triggers the highlight, regardless of DVD vs Blu-ray).

**Title resolution:**

- **FR-020**: The system MUST resolve recognised text to canonical film titles (with year) using an authoritative film database, rather than relying on raw OCR strings.
- **FR-021**: Match confidence MUST be reported in three tiers: high (canonical title and year match), medium (fuzzy title match), low (partial recognition only).

**Installation and access:**

- **FR-022**: The app MUST be installable on the user's Android device as a progressive web app, requiring no app-store publishing.
- **FR-023**: The app MUST function as a single-user system; no multi-user accounts, sharing, or sign-in beyond what's required to reach the user's personal recognition backend.

### Key Entities

- **Catalogue Entry**: One film the user owns. Holds the canonical title, year, format (DVD or Blu-ray), and the confidence level recorded when it entered the catalogue. The same film owned on both formats is represented in a way that supports the three-bucket classification cleanly. Edition information is intentionally not tracked.
- **Wanted List Entry**: A film the user wants to acquire. Holds the canonical title and year. No format is tracked (the wanted list is format-agnostic).
- **Recognised Spine**: One film extracted from a shelf photograph. Holds the recognised title, optional year, optional format detected from the spine, and a confidence tier (high / medium / low). Recognised spines are transient — they exist only for the duration of a shop check or seed review and are not persisted as catalogue entries unless promoted by the catalogue review flow.
- **Shop Check Result**: The output of one shop-shelf photograph. Groups recognised spines into the three ownership buckets plus an "unrecognised" group, with wanted-list hits flagged.
- **Catalogue Snapshot**: The full set of catalogue entries available offline on the device. Replaced atomically on re-seed.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The user does not buy a duplicate of a film they already own during the first month of regular use following a successful seed (zero duplicate purchases attributable to false negatives in the catalogue).
- **SC-002**: A shop check from photo capture to bucketed on-screen result completes within 20 seconds in normal conditions, fast enough to use while standing in front of the shelf.
- **SC-003**: A full home-catalogue seed for a collection of fewer than 100 titles can be completed (photographing all shelves and reviewing/correcting the result) in under 15 minutes — cheap enough that the user is willing to repeat it.
- **SC-004**: The shop-check matching step works in a charity shop with no usable mobile signal, after the catalogue has previously been synced.
- **SC-005**: For shop-check results, the rate of false ownership claims (the failure mode that would cause a missed buy) is lower than the rate of false non-ownership claims (the conservative direction). Users can trust that "not owned" may include some false positives, but "owned" is reliable.
- **SC-006**: The user reports — qualitatively — that the seed step is light enough that they would re-seed when their collection drifts, rather than abandoning the app.

## Assumptions

- **Single user, single device**: The catalogue belongs to one person on one phone. The user's partner watches some films but does not need separate ownership tracking in v1.
- **Personal infrastructure available for recognition**: The user has personal server infrastructure suitable for hosting the recognition backend. Recognition runs there, not on a third-party paid API the user must subscribe to as a separate concern.
- **Android is the only target platform**: The user's phone is Android; iOS support is not required.
- **Collection size is small**: Target home collection is fewer than 100 titles. Catalogue size, storage, and review-flow costs are scoped to that.
- **Shop sections are small**: Charity shop film sections are typically 10–30 spines, photographable in a single frame. Multi-photo stitching for very large sections is not required for v1.
- **Spine-only recognition is the target case**: Front-cover photography or barcode scanning is not required for v1. Falling back to those modes is a v2 question if spine recognition proves inadequate.
- **Box sets are single entries in v1**: A box set is treated as one catalogue entry under the set's name. Expansion into constituent films is deferred. A user owning a DVD box set containing a film does not register a separate ownership claim on that constituent film.
- **Failed-recognition UX is one auto-retry then explicit user notice**: If recognition fails, the system retries once automatically, then surfaces the failure to the user with manual retry/skip options. Specific visual design is left to implementation.
- **Title authority is an external film database**: Title and year canonicalisation depends on access to an external film metadata source. The catalogue entries store the canonical title/year so that subsequent offline matching does not require a live database lookup.
- **Catalogue persistence is local to the device**: The personal catalogue is stored on-device for offline use. Backup/recovery beyond what the device platform provides is out of scope for v1.
- **Photo storage**: Captured photos may be retained briefly for debugging and re-recognition during pipeline iteration but are not part of the long-term data model.
- **Feasibility spike precedes full build**: A short upfront experiment validates that real shelf photos produce workable title extraction. If the spike fails, the recognition strategy pivots before this spec is implemented in full.

## Out of Scope (v1)

- Other media: CDs, vinyl, books.
- Watch status, ratings, notes, or any Letterboxd-style logging.
- Sharing, multi-user accounts, or partner-visible state.
- Price tracking.
- Notifications or automatic wanted-list discovery (no push, no scraping).
- Edition tracking (director's cut vs theatrical vs extended treated as one film).
- Incremental catalogue updates (full re-seed is the maintenance model).
- Box set expansion into constituent films.
- iOS support.
