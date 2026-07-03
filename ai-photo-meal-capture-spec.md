# Spec: AI Photo Meal Capture (Path 1 — Cloud Vision via Claude)

**Target repo:** `simonoppowa/OpenNutriTracker` (Flutter, iOS/Android)
**Feature owner / reviewer:** _you_
**Status:** Draft for implementation
**License note:** OpenNutriTracker is GPL‑3.0. All new code must be GPL‑3.0 compatible. Do not vendor proprietary SDKs.

---

## 1. Summary

Add an **optional, opt‑in** "Snap a meal" flow. The user takes (or picks) a photo of a plate of food; the app sends it to the **Anthropic Messages API** (Claude vision) and gets back a structured estimate of the foods, portions, and macros; the user reviews/edits the result on a confirmation screen and saves it as a normal intake entry for a chosen meal (Breakfast / Lunch / Dinner / Snack) and date.

This is the **cloud** path. The image leaves the device and is sent to a third‑party API **only when the user explicitly triggers it**, using **the user's own API key**. This must not change the app's default local‑first, no‑account, no‑telemetry behaviour for users who don't enable it.

---

## 2. Read this before writing any code

Do not start coding from this spec alone. First ground yourself in the actual codebase:

1. Read `CLAUDE.md` at the repo root in full — it defines build commands (`justfile`), the `envied` secret system, the Hive code‑gen rules, the **manually‑maintained** localization in `lib/generated/`, the 120‑char line width, and the `Semantics(identifier:)` requirement for interactive widgets. **Follow all of it.**
2. Explore an existing feature end‑to‑end to learn the project's conventions. The most relevant is **`lib/features/add_meal/`** (it owns food entry, DTOs for OFF/FDC/Supabase, and search). Identify:
   - the **state management** in use (inspect the `presentation/` layer — confirm whether it's BLoC, Cubit, or Provider, and copy that exact pattern; do not introduce a new one);
   - the **layer split** (`data/` ↔ `domain/` ↔ `presentation/`) and how dependencies are wired (look for a DI/service‑locator setup such as `get_it`/`locator`);
   - how an **intake entry is constructed and persisted** when a user adds a *custom / manual* meal (this is the save path you will reuse — see §7);
   - the **HTTP client** already used to call OFF/FDC (e.g. `http` or `dio`) — reuse it, don't add a competing one.
3. Confirm what's already in `pubspec.yaml` (camera, image picking, image resizing, secure storage). Prefer existing dependencies over new ones.

Treat the patterns you find in the repo as authoritative whenever they conflict with the illustrative snippets below.

---

## 3. Non‑negotiable constraints

- **Opt‑in only.** No network call ever happens unless the user has (a) entered an API key and (b) tapped the capture action. Default builds behave exactly as today.
- **Bring‑your‑own‑key.** The app ships no key and pays for no inference. The user pastes their own Anthropic API key.
- **Explicit privacy disclosure.** Before the first use, show a one‑time dialog explaining that the selected photo will be sent to Anthropic's API for analysis, with a link to the relevant privacy terms, and an explicit "I understand" confirm. Persist that consent.
- **Human‑in‑the‑loop.** Never auto‑save. The user must see and be able to edit every value on a review screen before it is written to the diary.
- **No new telemetry.** Do not log images, API responses, or the key to Sentry or anywhere else. Scrub the key from any error reporting.
- **Internal energy unit stays kcal.** The app already supports a global kcal/kJ switch; store kcal and let the existing conversion handle display.
- **Localized + accessible.** Every user‑facing string goes through l10n; every interactive widget gets a `Semantics(identifier:)`.

---

## 4. High‑level architecture

```
[Camera/Gallery] → [Resize+JPEG encode] → [base64]
        → [ClaudeVisionDataSource → POST /v1/messages]
        → [parse JSON → MealEstimate domain entity]
        → [Review/Edit screen]
        → [reuse existing "add custom meal" intake save path]
        → [encrypted Hive diary]  ✅ existing flow from here on
```

Add a **new feature module** rather than overloading `add_meal`:

```
lib/features/ai_meal_capture/
├── data/
│   ├── data_source/
│   │   └── claude_vision_data_source.dart      # HTTP call to Messages API
│   ├── dto/
│   │   ├── claude_food_item_dto.dart           # @JsonSerializable
│   │   └── claude_meal_estimate_dto.dart       # @JsonSerializable
│   └── repository/
│       └── ai_meal_capture_repository.dart
├── domain/
│   ├── entity/
│   │   ├── ai_food_item_entity.dart
│   │   └── ai_meal_estimate_entity.dart
│   └── usecase/
│       └── estimate_meal_from_photo_usecase.dart
└── presentation/
    ├── bloc/                                    # or cubit/ — match the project
    │   └── ai_meal_capture_bloc.dart
    └── screens/
        ├── ai_capture_screen.dart              # capture/preview + loading state
        └── ai_review_screen.dart               # editable result, meal-type + date, Save
```

Settings/config (API key, model, consent) lives with the app's existing settings feature — find where preferences are stored and extend it; don't create a parallel settings store.

---

## 5. Implementation phases

Work phase by phase. After **each** phase run `just ci` (install → format check → intl check → build → analyze → test) and fix everything before moving on. Regenerate code with `just build` whenever you add a `@JsonSerializable` DTO or a `@HiveType` field (see `CLAUDE.md`).

### Phase 0 — Dependencies & config
- Add only what's missing. Likely candidates (verify against `pubspec.yaml` first):
  - `image_picker` — capture from camera **and** pick from gallery (gallery matters: restaurant meals get logged later from a saved photo).
  - An image‑resize lib — prefer one already present; otherwise `flutter_image_compress` or the `image` package.
  - `flutter_secure_storage` — for the API key (see Phase 1). If the project already centralizes secrets in the AES‑encrypted Hive box, storing the key there is acceptable instead; pick one and be consistent.
- Add Android `CAMERA` permission + iOS `NSCameraUsageDescription` / `NSPhotoLibraryUsageDescription` strings if not already present from barcode scanning.

### Phase 1 — Settings: API key, model, consent
- In Settings, add an **"AI meal capture (beta)"** section:
  - text field to enter/paste the Anthropic API key (obscured, with show/hide);
  - a model selector defaulting to **`claude-sonnet-4-6`** (see §6 for options);
  - a clear "your key is stored only on this device" note;
  - the one‑time privacy‑consent dialog state.
- Store the key via `flutter_secure_storage` (Keychain/Keystore). **Never** put the key in `.env`/`envied` (that's for the developer's build‑time Supabase/Sentry secrets, not a user secret).
- The capture entry point (Phase 4) is hidden/disabled until a key is present and consent is given.

### Phase 2 — Data layer: Claude vision client + DTOs
- Implement `ClaudeVisionDataSource.estimateMeal({required Uint8List jpegBytes})`:
  - resize so the **long edge ≤ 1568 px** and JPEG quality ≈ 80 before encoding (keeps tokens/latency/cost down; larger images are auto‑downscaled anyway);
  - base64‑encode and POST to the Messages API exactly as in §6;
  - map errors to typed failures: missing/invalid key (401), rate limit (429), network/timeout, malformed response. These drive user‑friendly messages, not crashes.
- DTOs are `@JsonSerializable`; run `just build` to generate the `.g.dart` files. Map DTO → domain entity in the repository.

### Phase 3 — Domain layer
- `AiFoodItemEntity { name, quantity, unit, kcal, proteinG, carbsG, fatG, confidence }`
- `AiMealEstimateEntity { List<AiFoodItemEntity> items, totals, notes }`
- `EstimateMealFromPhotoUsecase` calls the repository and returns the entity (or a typed failure).

### Phase 4 — Presentation: capture + review
- **Capture screen:** buttons for "Take photo" and "Choose from library"; show the chosen image; "Analyze" triggers the usecase; show a loading state and a cancellable request.
- **Review screen (mandatory):** render each detected item in an **editable** list (name, quantity, unit, kcal, P/C/F), show the running meal total, let the user delete/add items, choose **meal type** (Breakfast/Lunch/Dinner/Snack) and **date** (default: today / current selection), and surface the model's `notes` and low‑confidence items visibly. A prominent **"Estimates are approximate — review before saving"** banner is required.
- Wire a BLoC/Cubit mirroring the project's pattern: states like `Idle → Analyzing → Review(estimate) → Saving → Saved` plus `Error(type)`.

### Phase 5 — Save integration (reuse, don't reinvent)
- On Save, convert each reviewed item into the app's existing **custom/manual meal → intake** representation and persist it through the **same code path** the manual "add custom meal" flow uses (identified in §2). Feed it the reviewed name/amount/kcal/macros, the chosen meal type, and date.
- MVP keeps each item as a manual entry with the AI's macros (matches the app's existing "add as a number" capability). See §7 for the optional DB‑matching upgrade.
- After save, pop back to the diary and confirm the entries appear under the right meal/date.

### Phase 6 — Localization, accessibility, tests, docs
- Add every new string to `lib/l10n/intl_en.arb`, then **manually** update `lib/generated/intl/` and `lib/generated/l10n.dart` (per `CLAUDE.md`, these are hand‑maintained — do **not** regenerate them). Run `just check_intl`.
- Wrap each interactive widget in `Semantics(identifier: 'ai-capture-...')`.
- Tests (see §9). Run the full `just ci`.
- Add a short section to the README / docs describing the optional feature, the BYO‑key requirement, and the privacy implication.

---

## 6. Claude API integration details

**Endpoint:** `POST https://api.anthropic.com/v1/messages`
**Required headers:** `x-api-key: <user key>`, `anthropic-version: 2023-06-01`, `content-type: application/json`
**Default model:** `claude-sonnet-4-6` (good vision/quality‑per‑cost balance). Offer `claude-haiku-4-5` as the cheaper option and an Opus model (`claude-opus-4-8`) as the higher‑accuracy option.
**Image rules:** send the image content block **before** the text block; supported media types are `image/jpeg`, `image/png`, `image/gif`, `image/webp`; keep the long edge ≤ 1568 px.

> ⚠️ Sampling‑parameter caveat: `temperature` is supported on Sonnet 4.6 and Haiku 4.5 (use a **low** value like `0` for stable structured output), but **Opus 4.7+ (incl. `claude-opus-4-8`) rejects `temperature`/`top_p`/`top_k` with a 400**. If you let users pick an Opus model, omit those fields for it.

### Request shape (illustrative Dart — adapt to the project's HTTP client)

```dart
final body = {
  'model': model,                 // default 'claude-sonnet-4-6'
  'max_tokens': 1024,
  if (!model.startsWith('claude-opus')) 'temperature': 0,
  'system': _systemPrompt,        // see below
  'messages': [
    {
      'role': 'user',
      'content': [
        {
          'type': 'image',
          'source': {
            'type': 'base64',
            'media_type': 'image/jpeg',
            'data': base64Jpeg,
          },
        },
        {'type': 'text', 'text': _userPrompt},
      ],
    },
  ],
};

final res = await httpClient.post(
  Uri.parse('https://api.anthropic.com/v1/messages'),
  headers: {
    'content-type': 'application/json',
    'x-api-key': apiKey,
    'anthropic-version': '2023-06-01',
  },
  body: jsonEncode(body),
);
```

### Parsing the response
The response `content` is a **list of blocks**. Find the block with `type == 'text'` and read its `text`. Then extract the outermost JSON object defensively (locate the first `{` and last `}`) before `jsonDecode` — this survives any stray prose. Do **not** index `content[0]` blindly.

### System prompt (use verbatim as a starting point)

```
You are a nutrition-estimation assistant. You receive one photo of food and
return a structured estimate of what it contains.

Rules:
- Identify each visually distinct food/drink item.
- Estimate portion size from visual cues (plate/bowl size, utensils, hand, packaging).
- For each item give: name, quantity, unit, calories (kcal), protein (g), carbs (g), fat (g),
  and a confidence from 0 to 1.
- Provide a meal_total summing the items.
- Be honest about uncertainty: use lower confidence and explain assumptions in "notes".
- If the image contains no food, return an empty "items" array and explain in "notes".
- Output ONLY a single valid JSON object matching the schema. No markdown, no commentary,
  no code fences.
```

### User prompt
```
Analyze this meal photo and return the JSON estimate.
```

### Required output schema
```json
{
  "items": [
    {
      "name": "grilled chicken breast",
      "quantity": 150,
      "unit": "g",
      "calories_kcal": 248,
      "protein_g": 46.5,
      "carbs_g": 0,
      "fat_g": 5.4,
      "confidence": 0.6
    }
  ],
  "meal_total": {
    "calories_kcal": 248,
    "protein_g": 46.5,
    "carbs_g": 0,
    "fat_g": 5.4
  },
  "notes": "Portion estimated from plate size; sauce not clearly visible."
}
```

### Hardening option (recommended once the MVP works)
Replace the "JSON‑in‑prose" approach with **tool use**: define a single tool whose `input_schema` is the schema above and set `tool_choice` to force that tool. The model then returns a `tool_use` block whose `input` is guaranteed‑valid structured JSON, removing all string‑parsing fragility. Parse the `tool_use` block instead of a text block.

### Error handling → user messages
- 401 / missing key → "Add a valid Anthropic API key in Settings."
- 429 → "Rate limited by the API — try again shortly."
- timeout / offline → "Couldn't reach the AI service. Check your connection."
- empty `items` → "No food detected in this photo."
- malformed JSON after retry → generic "Couldn't read the estimate — try another photo."

---

## 7. Mapping AI output to the app's food model

Two strategies. **Ship A; B is a stretch goal.**

**A. Direct custom entry (MVP).** Treat each reviewed item as a manual/custom meal carrying the AI's macros, and save it through the existing custom‑meal intake path. Simplest, fully offline after the single API call, no DB coupling.

**B. Database reconciliation (future).** Use the AI only to identify item names + portions, then query the existing Open Food Facts / FDC search for a matching food and use *its* canonical nutrition, scaled to the estimated portion. More accurate and consistent with the rest of the app, but needs a matching/disambiguation UI. Leave hooks for it; don't block the MVP on it.

Keep energy in **kcal** internally regardless of the user's kcal/kJ display setting.

---

## 8. Privacy & safety requirements (must‑have)

- One‑time, explicit consent dialog before the first network call; persist it; provide a way to revoke (which also clears the stored key).
- The capture UI is invisible/disabled without key + consent.
- Never transmit anything except the single user‑initiated image + prompt. No background uploads, no batching of past photos.
- Exclude the API key and image bytes from Sentry breadcrumbs and any logs.
- The review screen must carry the "estimates are approximate" banner. This is a self‑tracking aid, not nutritional/medical advice — keep that wording in the disclosure.

---

## 9. Testing & acceptance

**Unit**
- DTO ⇄ entity mapping (incl. a valid sample payload and a malformed one).
- Defensive JSON extraction (prose around JSON, code fences, trailing text).
- Error mapping for 401 / 429 / timeout / empty‑items.
- Image resize keeps long edge ≤ 1568 px and outputs JPEG.

**Widget**
- Review screen renders items, recomputes totals on edit, blocks save with no items, and surfaces low‑confidence items.
- Capture entry point hidden without key/consent.

**Manual QA checklist**
- Real photo (single food), real photo (mixed plate), gallery photo, non‑food photo, no‑key state, airplane‑mode error, rate‑limit error.
- Saved entries appear under the correct meal type and date and survive an app restart (encrypted Hive).
- kJ display setting shows converted values correctly.

**Gate:** `just ci` passes (format, intl check, build, analyze, test). Respect the 120‑char width and don't touch `lib/generated/` with the formatter.

---

## 10. Out of scope (note as follow‑ups)

- On‑device / offline vision (Path 2 — Gemini Nano / ML Kit GenAI) — separate effort.
- Anthropic Files API to avoid re‑uploading bytes (only matters for multi‑turn; not needed here).
- Multi‑image per estimate (plate + menu).
- Voice/text natural‑language logging.

---

## 11. How to run this with Claude Code

1. Drop this file in the repo, e.g. `docs/specs/ai-photo-meal-capture-spec.md`, and commit it on a feature branch.
2. From the repo root, start Claude Code and prompt, roughly:
   > "Read `CLAUDE.md` and `docs/specs/ai-photo-meal-capture-spec.md`. Then explore `lib/features/add_meal/` to confirm the state‑management pattern, the custom‑meal save path, and the HTTP client. Implement the spec **phase by phase**, running `just ci` after each phase and pausing for my review between phases. Start with Phase 0."
3. Review each phase's diff before approving the next. Keep the API key out of every commit.
