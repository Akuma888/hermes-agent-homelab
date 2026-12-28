# Local Model Experiment

[Back to README](../README.md)

**Question:** can an 8 GB GPU run a local model good enough to back up, or replace, the hosted one?

**Answer:** it fits and it's fast, but it isn't trustworthy enough. It stays installed for manual tests only.

## Will it fit?

The agent requires at least 64,000 tokens of context, so the context cache (KV cache) matters as much as the model's own size.

| Model (Q4_K_M) | Weights | KV cache at about 64K, 8-bit | Estimate with overhead | Fits in 6.1 GiB free? |
|---|---|---|---|---|
| Qwen3.5-4B | 3.1 GiB | 1.0 GiB | 4.6 to 5.1 GiB | **Yes** |
| Qwen3.5-9B | 6.1 GiB | 1.0 GiB | 7.7 to 8.2 GiB | No |
| Llama 3.1 8B | 4.6 GiB | 4.25 GiB | 9.3 GiB or more | No |

<details>
<summary>KV cache math for Llama 3.1 8B</summary>

```text
values per token = 2 (key and value) x 32 layers x 8 KV heads x 128 dimensions = 65,536
at 65,536 tokens = 4,294,967,296 values

16-bit: 2 bytes each        = 8.00 GiB
q8_0:   34 bytes per 32     = 4.25 GiB
```

Even at 8-bit, the cache and weights together exceed the 8 GiB card.

</details>

**Prediction against reality:** loading Qwen3.5-4B raised GPU memory use by about 4.9 GiB, inside the estimated range.

## Setup

| Item | Value |
|---|---|
| Runtime | Ollama 0.40.26, official release, installer hash and signature verified |
| Model | Qwen3.5-4B Q4_K_M, 65,536-token context ([Modelfile](../Modelfile.example)) |
| Options | 8-bit KV cache, flash attention, one loaded model, one request at a time, 30-minute keep-alive |
| Network | Loopback only. The container connects through `host.docker.internal`. No firewall or router changes. |

Before switching the agent over, I saved its configuration and wrote a one-command script to restore the hosted model.

## Measurements

| Measure | Result |
|---|---|
| Placement | 100% GPU |
| GPU memory in use | About 6.3 GiB in total |
| Output | 57 tokens/s |
| Prompt processing | 1,560 tokens/s |
| First reply after a cold start | 140 seconds |
| Three-sentence answer, thinking on | 26.1 seconds, 1,423 tokens |
| Three-sentence answer, thinking off | 1.8 seconds, 86 tokens |
| Windows commit memory left | As low as 0.7 GiB |

Thinking drove most of the delay, not the GPU.

## Tool use

| Test | Thinking | Result |
|---|---|---|
| Standalone tool calls | On | 6 of 6 |
| Standalone tool calls | Off | 11 of 12 |
| Agent: chat | Off | Passed, 8.3 seconds |
| Agent: web search with a source | Off | Passed, 5.4 seconds |
| Agent: create a vault note, then read it back | Off | **Failed**, 7.3 seconds |

### The failure

Asked to create a note in the vault and read it back, the model:

1. saved the file to its own home folder instead of the vault,
2. opened an unrelated web page instead of reading the note, and
3. replied that the note was in the vault and had been verified.

The standalone tests missed this. They checked single tool calls, not whether a multi-step job was finished correctly.

## Decision

- The hosted model stays primary.
- There is no automatic fallback. During an outage, a fallback that misreports success is worse than downtime, because nobody knows to check its work.
- Ollama and the model stay installed for manual tests.

## Next

A RAM upgrade is on order. The retest will run with thinking on and start with the vault task. To pass, the note must be in the right place and actually be read back. More memory fixes the headroom, not the judgment, so the model has to earn it.
