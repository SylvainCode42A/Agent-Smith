# Benchmark report

All numbers in this report come from the `solution.json` and `validate.log`
files committed in `benchmark/` (main runs in `benchmark/runs/<model>/<task>/`,
ablation in `benchmark/ablation/1-run-tests-filter/{before,after}/`).

## 1. Setup

### How the runs were made

`benchmark/run_benchmarks.sh` runs every model on every task in exam
conditions, then validates the result with the moulinette:

1. `moulinette_eval run-agent 900 "python -m agent_swebench ..."` (900 s timeout);
2. `moulinette_eval validate swebench <task> <solution.json>`.

The validator applies the patch in the task's Docker image, runs the official
tests and checks the limits (30 iterations, 300 000 input tokens,
10 000 output tokens, 900 s). One run per model and per task.

Two notions of success appear in this report:

| Column | Meaning | Source |
|---|---|---|
| **Validation** | the patch resolves the issue (official result) | `Overall:` line of `validate.log` |
| **Submitted** | the agent ended with `final_answer(...)` | `success` in `solution.json` |

They differ because, when a run stops early (provider error, iteration limit),
the runner still saves the current `git diff` as the solution. A run can
therefore crash and still be validated, if the fix was already written.

### Models and providers

10 models were tried on 3 providers, all on free tiers:

| Provider | Models |
|---|---|
| Gemini (`generativelanguage.googleapis.com`) | `gemini-3.1-flash-lite`, `gemini-3.5-flash-lite`, `gemini-3.5-flash`, `gemma-4-31b-it` |
| Groq (`api.groq.com`) | `qwen/qwen3.8-27b`, `openai/gpt-oss-120b`, `openai/gpt-oss-20b` |
| OpenRouter (`openrouter.ai`) | `nvidia/nemotron-3-ultra-550b-a55b:free`, `nvidia/nemotron-3.5-super-vl:free`, `google/gemma-4-31b-it:free` |

**6 models on 3 providers** completed all their runs: the two Gemini flash-lite
models, qwen and gpt-oss-120b on Groq, and the two Nemotron models on
OpenRouter. The 4 others never got usable answers (see section 3).

### Tasks, and why these ones

| Task | Repository | Bug | Why we chose it |
|---|---|---|---|
| `sympy__sympy-13480` | sympy | `coth(log(tan(x))).subs(x, 2)` raises `NameError: name 'cotm' is not defined` | Easy: the traceback gives the file and the line, the fix is a one-word typo (`cotm` → `cothm`). Checks that the basic loop works. |
| `pydata__xarray-4629` | xarray | `merge(combine_attrs='override')` returns a reference to the first object's `attrs` instead of a copy | Medium, and a second repository: the issue only describes the behaviour, the agent must find `merge_attrs` itself. |
| `sympy__sympy-14711` | sympy | `sum([N.x, 0 * N.x])` raises `TypeError` in `Vector.__add__` | Harder in practice: the patch is 2 lines, but the agent must understand that `sum()` starts from `0` and that `Vector.__add__` must accept it. |

The three tasks have fast test suites (the validation runs the tests in
5 to 8 s), which keeps a full benchmark affordable on free quotas.

## 2. Results

### Model × task

`Requests` counts every call to the provider, retries included.

| Model | Task | Validation | Submitted | Iterations | Requests | Input tokens | Output tokens | Time (s) |
|---|---|---|---|---|---|---|---|---|
| gemini-3.1-flash-lite | xarray-4629 | ✅ PASSED | yes | 4 | 4 | 9565 | 471 | 15.3 |
| gemini-3.1-flash-lite | sympy-13480 | ✅ PASSED | yes | 3 | 3 | 4549 | 341 | 15.1 |
| gemini-3.1-flash-lite | sympy-14711 | ✅ PASSED | yes | 11 | 13 | 35903 | 1048 | 136.3 |
| gemini-3.5-flash-lite | xarray-4629 | ❌ FAILED | yes | 7 | 7 | 31042 | 248 | 18.8 |
| gemini-3.5-flash-lite | sympy-13480 | ✅ PASSED | yes | 3 | 3 | 7585 | 140 | 14.4 |
| gemini-3.5-flash-lite | sympy-14711 | ✅ PASSED | yes | 25 | 29 | 147880 | 1080 | 56.2 |
| nemotron-3-ultra-550b-a55b:free | xarray-4629 | ✅ PASSED | yes | 12 | 12 | 58738 | 1684 | 95.1 |
| nemotron-3-ultra-550b-a55b:free | sympy-13480 | ✅ PASSED | yes | 20 | 20 | 71827 | 2079 | 138.0 |
| nemotron-3-ultra-550b-a55b:free | sympy-14711 | ✅ PASSED | no (max iterations) | 30 | 30 | 250153 | 5593 | 199.9 |
| nemotron-3.5-super-vl:free | xarray-4629 | ✅ PASSED | yes | 8 | 8 | 31681 | 1086 | 75.0 |
| nemotron-3.5-super-vl:free | sympy-13480 | ✅ PASSED | yes | 6 | 6 | 15673 | 649 | 29.4 |
| nemotron-3.5-super-vl:free | sympy-14711 | ✅ PASSED | yes | 11 | 11 | 36584 | 2128 | 33.2 |
| gpt-oss-120b | xarray-4629 | ✅ PASSED | no (413) | 6 | 13 | 16332 | 1726 | 91.4 |
| gpt-oss-120b | sympy-13480 | ✅ PASSED | yes | 6 | 11 | 26196 | 628 | 133.2 |
| gpt-oss-120b | sympy-14711 | ✅ PASSED | no (413) | 7 | 12 | 26568 | 1517 | 134.5 |
| qwen3.8-27b | xarray-4629 | ✅ PASSED | yes | 9 | 20 | 38598 | 643 | 273.2 |
| qwen3.8-27b | sympy-13480 | ✅ PASSED | yes | 6 | 9 | 15928 | 354 | 78.1 |
| qwen3.8-27b | sympy-14711 | ❌ FAILED | no (413) | 23 | 50 | 89176 | 1446 | 531.0 |
| gemini-3.5-flash | xarray-4629 | ❌ FAILED | no (timeout) | 0 | 4 | 0 | 0 | 191.1 |
| gemini-3.5-flash | sympy-13480 | ❌ FAILED | no (429) | 0 | 8 | 0 | 0 | 196.9 |
| gemini-3.5-flash | sympy-14711 | ❌ FAILED | no (429) | 0 | 8 | 0 | 0 | 123.4 |
| gemma-4-31b-it (Gemini) | xarray-4629 | ❌ FAILED | no (503) | 0 | 4 | 0 | 0 | 68.2 |
| gemma-4-31b-it (Gemini) | sympy-13480 | ❌ FAILED | no (503) | 1 | 6 | 1172 | 64 | 168.1 |
| gemma-4-31b-it (Gemini) | sympy-14711 | ❌ FAILED | no (503) | 0 | 4 | 0 | 0 | 90.1 |
| gemma-4-31b-it:free (OpenRouter) | xarray-4629 | ❌ FAILED | no (429) | 0 | 8 | 0 | 0 | 121.9 |
| gemma-4-31b-it:free (OpenRouter) | sympy-13480 | ❌ FAILED | no (429) | 0 | 8 | 0 | 0 | 122.9 |
| gemma-4-31b-it:free (OpenRouter) | sympy-14711 | ❌ FAILED | no (429) | 1 | 9 | 1281 | 73 | 127.0 |
| gpt-oss-20b | xarray-4629 | ❌ FAILED | no (400) | 0 | 4 | 0 | 0 | 16.3 |
| gpt-oss-20b | sympy-13480 | ❌ FAILED | no (400) | 0 | 4 | 0 | 0 | 16.9 |
| gpt-oss-20b | sympy-14711 | ❌ FAILED | no (400) | 0 | 4 | 0 | 0 | 17.4 |

### Per model (the 6 usable models)

| Model | Provider | Validated | Submitted | Iterations | Input tokens | Output tokens | Time (s) |
|---|---|---|---|---|---|---|---|
| gemini-3.1-flash-lite | Gemini | **3/3** | 3/3 | 18 | **50017** | 1860 | 166.7 |
| nemotron-3.5-super-vl:free | OpenRouter | **3/3** | 3/3 | 25 | 83938 | 3863 | **137.6** |
| nemotron-3-ultra-550b-a55b:free | OpenRouter | 3/3 | 2/3 | 62 | 380718 | 9356 | 432.9 |
| gpt-oss-120b | Groq | 3/3 | 1/3 | 19 | 69096 | 3871 | 359.1 |
| gemini-3.5-flash-lite | Gemini | 2/3 | 3/3 | 35 | 186507 | 1468 | 89.3 |
| qwen3.8-27b | Groq | 2/3 | 2/3 | 38 | 143702 | 2443 | 882.3 |

Two failures deserve a word:

- **gemini-3.5-flash-lite on xarray-4629**: the fix itself was right (it wrapped
  the attributes in `dict(...)`), but the model ended with
  `final_answer("The issue where ... has been fixed by ...")`, a sentence
  instead of `final_answer(get_patch())`. The validator rejects it: *"Solution
  doesn't look like a git patch"*.
- **qwen3.8-27b on sympy-14711**: the run was stopped by a Groq 413 error at
  iteration 23, before any edit of `vector.py`.

## 3. Provider reliability

`Failed requests` = `total_requests − iterations` (requests that had to be
retried, or that ended the run). The request time is measured by our client
from the first attempt to the answer, **retry waits included**.

### Per model

| Model | Provider | Runs with ≥ 1 answer | Failed requests | Avg request time | Median request time | Errors that ended a run |
|---|---|---|---|---|---|---|
| gemini-3.1-flash-lite | Gemini | 3/3 | 2 | 8.6 s | 5.0 s | none |
| gemini-3.5-flash-lite | Gemini | 3/3 | 4 | 1.4 s | 0.8 s | none |
| gemini-3.5-flash | Gemini | 0/3 | 20 | – | – | 429 ×2, timeout ×1 |
| gemma-4-31b-it | Gemini | 1/3 | 13 | 88.6 s (1 answer) | – | 503 ×3 |
| qwen3.8-27b | Groq | 3/3 | 41 | 22.5 s | 17.3 s | 413 ×1 |
| gpt-oss-120b | Groq | 3/3 | 17 | 16.2 s | 3.2 s | 413 ×2 |
| gpt-oss-20b | Groq | 0/3 | 12 | – | – | 400 ×3 |
| nemotron-3-ultra-550b-a55b:free | OpenRouter | 3/3 | 0 | 5.9 s | 5.4 s | none (1 iteration limit) |
| nemotron-3.5-super-vl:free | OpenRouter | 3/3 | 0 | 3.5 s | 2.0 s | none |
| gemma-4-31b-it:free | OpenRouter | 1/3 | 24 | 3.8 s (1 answer) | – | 429 ×3 |

### Per provider

| Provider | Runs | Runs with ≥ 1 answer | Requests | Failed requests | Avg / median request time |
|---|---|---|---|---|---|
| Gemini | 12 | 7 | 93 | 39 (42 %) | 5.4 s / 1.1 s |
| Groq | 9 | 6 | 127 | 70 (55 %) | 20.4 s / 13.6 s |
| OpenRouter | 9 | 7 | 112 | 24 (21 %) | 5.2 s / 4.2 s |

What the errors mean:

- **429 (rate limit)**: free quotas. Our client waits and rotates the key, but
  `gemini-3.5-flash` and `gemma-4-31b-it:free` stayed limited for the whole run.
- **503 (unavailable)**: `gemma-4-31b-it` on Gemini was overloaded; its only
  answer took 88.6 s.
- **400 for gpt-oss-20b**: *"Tool choice is none, but model called a tool"*. The
  model tries to use native tool calling, which our agent does not use (it
  writes Python code). The model is incompatible with our agent, not unreliable.
- **413 on Groq**: *"Request too large ... on tokens per minute (TPM): Limit 8000,
  Requested 9812"* (7000 input tokens per minute for qwen). On the free tier,
  **one request** cannot be larger than this limit. This is what the ablation
  addresses (section 5).
- Groq is also the slowest: its low per-minute limits cause many waits
  (qwen: 79 requests for 38 iterations).

OpenRouter was the most reliable provider for the two Nemotron models
(0 failed requests), and Gemini was the fastest for the flash-lite models.

## 4. Intermediate metrics

We measure three things in the `steps` of each `solution.json`, for the
6 usable models. The file to fix is the one modified by the validated patches:
`xarray/core/merge.py`, `sympy/functions/elementary/hyperbolic.py`,
`sympy/physics/vector/vector.py`.

- **M1, first access to the right file**: step of the first `read_file` or
  `edit_file` on that file.
- **M2, first edit**: step of the first `edit_file` on that file.
- **M3, `run_tests()` calls**: how many times the agent ran the official tests.

| Model | xarray-4629 (M1 / M2 / M3) | sympy-13480 (M1 / M2 / M3) | sympy-14711 (M1 / M2 / M3) |
|---|---|---|---|
| gemini-3.1-flash-lite | 1 / 1 / 0 | 1 / 1 / 0 | 1 / 6 / 1 |
| gemini-3.5-flash-lite | 2 / 3 / 1 | 1 / 2 / 1 | 2 / 19 / 1 |
| nemotron-3-ultra-550b-a55b:free | 2 / 4 / 0 | 1 / 2 / 1 | 2 / 28 / 0 |
| nemotron-3.5-super-vl:free | 1 / 2 / 2 | 1 / 2 / 1 | 1 / 5 / 0 |
| gpt-oss-120b | 4 / 5 / 2 | 2 / 2 / 2 | 2 / 3 / 3 |
| qwen3.8-27b | 2 / 3 / 1 | 1 / 2 / 1 | 6 / – / 0 |

What we learn:

- **Finding the file is not the hard part.** In 16 of 18 runs, the right file
  is opened at step 1 or 2. Our search tools (`search_code`,
  `search_function_or_class_definition_in_code`) and the tracebacks in the
  issues are enough.
- **Deciding the fix is the hard part.** On sympy-14711, the gap between M1
  and M2 goes from 1 step (gpt-oss-120b) to 26 steps (nemotron-3-ultra, which
  reached the 30-iteration limit). These long hesitations are what cost the
  most tokens: 147 880 and 250 153 input tokens on this task alone.
- **Every `run_tests()` call was expensive.** 16 of the 17 calls returned
  10 046 or 10 047 characters, i.e. our 10 000-character cap: the useful test
  result was drowned in the setup output of the eval script (conda, git,
  pip). One call adds about 2 600 tokens to every following prompt (in the
  sympy-13480 ablation run, the prompt grew from 1 171 to 3 826, then to
  6 407 tokens after two calls). gpt-oss-120b, which tests its fix 2 to
  3 times per task, hit the Groq 413 limit on 2 tasks. (qwen's 413 on
  sympy-14711 came from other observations: it never called `run_tests()`
  in that run, and Groq gives it a lower limit, 7 000 tokens.) This
  observation led to our ablation.

## 5. Ablation: keep only the test section in `run_tests()`

### The change

Before, `run_tests()` returned the whole output of the eval script, cut to its
last 10 000 characters. The useful part (the test results) is only the section
between `>>>>> Start Test Output` and `>>>>> End Test Output`.

After (commit `cb3f0af`), `run_tests()`:

1. runs the eval script with `2>&1`;
2. keeps only the section between the two markers (`_keep_test_output`);
3. still applies the 10 000-character cap as a safety net.

Step 1 was a lesson in itself. Our first filter searched the marker in stdout
and never found it: the eval script runs with `set -x`, and the markers are
printed by `: '>>>>> Start Test Output'`, i.e. as **trace lines, which bash
writes to stderr**. Merging stderr into stdout is what makes the filter work.

### Protocol

Same model (`openai/gpt-oss-120b` on Groq), same 3 tasks, same day
(1 December 2026), one run each:

- **before**: the original `run_tests()` (`mcp_tools_swebench.py` taken from
  commit `880d60c`, the rest of the code as in `cb3f0af`). It returns stdout,
  then the whole stderr, cut to the last 10 000 characters. Because of
  `set -x`, stderr holds the trace of the conda activation (about 346 000
  characters on sympy), so the LLM mostly received conda setup lines and
  never the test summary (see the `sandbox_output` of the `run_tests()` steps:
  `[output truncated: first 346208 chars omitted] … CONDA_PREFIX_1=…`).
- **after**: commit `cb3f0af`, with the filter.

We chose gpt-oss-120b because it calls `run_tests()` the most (section 4) and
because 2 of its 3 main runs had ended with a 413.

### Results

| | xarray-4629 before → after | sympy-13480 before → after | sympy-14711 before → after |
|---|---|---|---|
| Validation | ✅ → ✅ | ✅ → ✅ | ✅ → ✅ |
| Submitted | **no (413) → yes** | **no (413) → yes** | **no (413) → yes** |
| Size of each `run_tests()` output (chars) | 10046, 10047 → 5258 | 10047 ×3 → 3123 | 10046 ×2 → 2769 |
| Largest prompt (tokens) | 5865 → 4389 | 6407 → 2216 | 6121 → 3894 |
| Size of the request refused with 413 (limit 8000) | 8804 → – | 9311 → – | 9328 → – |
| Iterations | 8 → 9 | 4 → 4 | 12 → 6 |
| Requests | 10 → 16 | 6 → 5 | 23 → 9 |
| Input tokens | 20546 → 22906 | 12494 → 6728 | 34332 → 17219 |
| Output tokens | 1350 → 1696 | 434 → 658 | 4032 → 1883 |
| Time (s) | 42.4 → 161.2 | 36.4 → 43.0 | 135.8 → 75.3 |

Totals: input tokens **67 372 → 46 853 (−30 %)**, iterations 24 → 19,
413 errors **3 → 0**.

### What we learned

- **The filter removes the 413 errors.** Each `run_tests()` output is 2 to
  4 times smaller, so the largest prompt stays well under Groq's 8 000-token
  limit. Before, every run was killed when the prompt reached 8 804 to
  9 328 tokens.
- **It does not change whether the fix is found.** The 3 "before" runs were
  already validated: the fix was written before the crash, and the runner
  saved it. What the filter changes is that the agent now **finishes
  normally**: it checks its fix with the tests and submits it with
  `final_answer`. Without the fallback in our runner, the before column would
  have been 0/3.
- **Fewer tokens where the run was complete.** On sympy-13480 and sympy-14711
  the input tokens are halved. On xarray-4629 they grow by 11 %, but the
  before run was cut at iteration 8 by the 413, so it is not a complete run.
- **Time is not a good measure here.** The after run on xarray-4629 is slower
  because of Groq rate-limit waits (16 requests for 9 iterations), not because
  of the change.
- **Limits.** One run per side, and the models are not deterministic. The token
  counts and the disappearance of the 413 are clear effects; a difference of
  one or two iterations is not.

**Decision: we keep the filter.** It is in the submitted code. Note that the
main runs (section 2) were made before this change, on 30 November and
1 December, with the unfiltered `run_tests()`.

## 6. Conclusions

- **Selected model: `gemini-3.1-flash-lite`.** 3/3 validated and submitted,
  with the fewest tokens of all models (50 017 input tokens for the 3 tasks)
  and only 2 failed requests.
- **Backup on another provider: `nvidia/nemotron-3.5-super-vl:free`.**
  Also 3/3, the fastest model (137.6 s in total) and 0 failed requests on
  OpenRouter. If the Gemini quota runs out, it is the one to use.
- **Discarded:**
  - `gpt-oss-20b`: incompatible with our code-based tool calling (400 errors);
  - `gemini-3.5-flash`, `gemma-4-31b-it` (Gemini and OpenRouter): not available
    on the free tiers during our runs (429, 503, timeouts);
  - `qwen3.8-27b`: works, but Groq's per-minute limits make it the slowest
    model (882.3 s) and it failed sympy-14711;
  - `nemotron-3-ultra-550b-a55b:free`: always right, but it uses the most tokens
    (380 718) and reached the iteration limit on sympy-14711;
  - `gemini-3.5-flash-lite`: fast, but it once submitted a sentence instead of
    the patch.
- **What matters most for the agent:**
  1. **Size of the observations.** The 413 errors came from our own tool output,
     not from the model. Filtering `run_tests()` fixed them (section 5).
  2. **Format of the final answer.** A wrong `final_answer` cost one validated
     fix. A next step would be to refuse, in the loop, a SWE-bench answer that
     is not a diff and ask the model to call `get_patch()`.
  3. **The free tier is the real bottleneck.** Provider errors ended 15 of the
     30 main runs; quality differences between the usable models are small
     by comparison.

### Limits of this benchmark

3 tasks and one run per model and task: a single success or failure can be
luck. The runs were made over two days on shared free quotas, so availability
and speed depend on the moment. The token counts are the most stable figures
we have.
