# Recognition spike

One-off feasibility test for the concept doc. Runs Gemini 3 Flash Preview
against shelf photos and prints structured title extraction so you can
manually count correct / missed / hallucinated titles per image.

## Setup

```sh
cd spike
uv sync                       # or: pip install google-genai
export GEMINI_API_KEY=...
```

## Run

```sh
uv run python test_recognition.py path/to/shelf1.jpg path/to/shelf2.jpg ...
```

Per image you get: latency, token usage, and the structured list. A
`<image>.result.json` file is written next to each input for later review.

## Pass criteria (from concept.md)

- ~80%+ correct titles on home shelves
- ~60%+ correct on charity-shop conditions
- Zero confident hallucinations of titles you do not own

## Suggested sample (5 photos)

1. Home shelf, well-lit, spines clean
2. Home shelf, denser / mixed Blu-ray + DVD
3. Charity-shop section (or mocked equivalent), reasonable angle
4. Charity-shop section (or mocked equivalent), tighter / messier
5. Deliberately awkward — poor lighting, stacked rather than spine-out
