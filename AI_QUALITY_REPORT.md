# AI Quality Report — Bac_pro

## Observed implementation

- Local LLM service supports model download, SHA-256 verification, load/switch, and streaming generation.
- A student-learning-memory helper persists a compact summary in SharedPreferences.
- Backend web retrieval uses trusted-domain filtering and HTML text extraction.
- AI engine search results show JSON parsing and validation paths exist; the older `ARCHITECTURE_AUDIT.md` claim that structured validation is absent is stale or overbroad and must not be repeated as current fact without full tracing.

## Findings and risks

1. **Model lifecycle reliability remains unverified.** Test interrupted downloads, incorrect/missing Content-Range, disk exhaustion, cancellation, concurrent generation, and controller recovery after load failure.
2. **Memory is a small aggregate snapshot, not a durable conversation memory.** `StudentLearningMemory` stores lesson/mistake/exam aggregates in SharedPreferences. Its freshness, invalidation, privacy behavior, and tenant/profile isolation require review.
3. **Retrieval trust is not the same as factual correctness.** Trusted domains and source ranking do not guarantee curriculum alignment or correctness. Answers need source attribution and evaluation against official Syrian curriculum material.
4. **Prompt-injection resilience is unverified.** Retrieved web/PDF content must be treated as untrusted data and prevented from overriding system instructions.
5. **Educational answer accuracy is unmeasured.** No repeatable Arabic evaluation set or grading rubric was found in the inspected excerpts.

## Required evaluation set

Build a versioned Arabic/Syrian-baccalaureate dataset covering:
- Official curriculum factual questions with source/page references.
- Multi-step mathematics and physics problems with independently verified solutions.
- Ambiguous questions and missing-source cases.
- Prompt-injection strings embedded in PDFs and retrieved pages.
- Hint-only requests versus full-solution requests.
- Misconceptions and common student errors.

Score correctness, curriculum fidelity, citation validity, calibration, refusal/uncertainty quality, and latency. Do not claim AI quality based on a handful of conversations.
