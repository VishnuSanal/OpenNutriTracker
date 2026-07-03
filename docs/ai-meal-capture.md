# AI meal capture (beta)

AI meal capture is an **optional, opt‑in** feature that lets you photograph a
meal and get an estimated nutrition breakdown to review before saving it to your
diary. It is the only part of OpenNutriTracker that sends any data off the
device, and it does so **only** with your explicit action and your own API key.

If you never enable it, the app behaves exactly as before: local‑first, no
account, no telemetry.

## What it does

1. You take a photo (or pick one from your library) of a plate of food.
2. When you tap **Analyze**, the photo is resized (long edge ≤ 1568 px, JPEG)
   and sent to the [Google Gemini API](https://ai.google.dev/api/generate-content)
   (`generateContent`, vision) using **your** API key.
3. Gemini returns a structured estimate: a list of items with name, portion,
   calories (kcal), and macros (protein / carbs / fat), plus a confidence score
   and free‑text notes.
4. You land on a **review screen** where every value is editable. You can add or
   remove items, correct amounts, pick the meal (Breakfast / Lunch / Dinner /
   Snack) and the date, and only then **Save**. Nothing is ever auto‑saved.
5. Saved items are logged as normal custom‑meal intake entries in the
   AES‑encrypted local diary — identical to a manually added meal from there on.

Estimates are approximate. This is a self‑tracking aid, **not** nutritional or
medical advice.

## Bring your own key

The app ships no API key and pays for no inference. To use the feature you paste
your own Google Gemini API key in **Settings → AI meal capture (beta)**. The key
is stored only on this device in the platform secure keystore (Keychain /
Keystore) — never in the app's build‑time secrets, never in the diary export, and
never sent anywhere except to Google when you analyze a photo. The key travels in
the `x-goog-api-key` request header, never in the URL.

Get a free key from [Google AI Studio](https://aistudio.google.com/apikey). The
free tier is generous (subject to per‑minute / per‑day rate limits); heavier use
is billed to your own Google account.

## Model choice

The default model is `gemini-2.5-flash` (a good balance of vision quality, speed,
and free‑tier limits). You can switch to:

- `gemini-2.5-flash-lite` — fastest and cheapest.
- `gemini-2.5-pro` — most accurate.

All three are available on the free tier. Requests ask for a JSON response
(`responseMimeType: application/json`); the response is still parsed defensively
in case the model wraps it in prose.

## Privacy

- **Opt‑in only.** The capture entry point stays hidden until you have both
  stored a key and accepted the one‑time privacy disclosure.
- **Explicit action.** The photo is sent only when you tap Analyze — never in
  the background, never in batches, never any photo you did not choose.
- **Revocable.** Settings → AI meal capture → *Turn off and remove key* deletes
  the stored key and hides the feature again.
- **No new telemetry.** Images, API responses, and the key are never logged or
  sent to crash reporting.

## Turning it on

1. Settings → **AI meal capture (beta)**.
2. Toggle **Send photos to Google Gemini** and read/accept the disclosure.
3. Paste your Google Gemini API key and tap **Save key**.
4. The **Snap a meal (AI)** action now appears in the add‑item (＋) menu.

## License note

This feature is implemented with the app's existing dependencies and the plain
HTTP `generateContent` API — no proprietary SDKs are vendored, keeping everything
GPL‑3.0 compatible.
