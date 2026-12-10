# On-premise AI model for Spenticals

Researched 2026-12-10 from the official Hugging Face model pages and the Ollama library. Nothing here has been run or
benchmarked yet.

## Recommendation

| Job | Model | Why |
|-----|-------|-----|
| Spending insights, questions about your money, category suggestion | **Qwen3.5-4B** (Apache 2.0) | Small, claims tool calling, reads images, 201 languages, listed in Ollama at 3.3-4.0 GB |
| Reading receipts | **PaddleOCR-VL** (Apache 2.0, 0.9B) | The only page checked that names Hindi (Devanagari). Built for documents |

Start with Qwen3.5-4B alone. Add PaddleOCR-VL only if Qwen reads your receipts badly.

## Shortlist

| Model | License | Size | Context | Images | Tool calling / JSON as stated | Note |
|-------|---------|------|---------|--------|-------------------------------|------|
| [Qwen3.5-4B](https://huggingface.co/Qwen/Qwen3.5-4B) | Apache 2.0 | 4B | 262K | Yes | Tool calling; JSON not stated | Thinking mode is on by default: turn it off for speed |
| [Qwen3.5-2B](https://huggingface.co/Qwen/Qwen3.5-2B) | Apache 2.0 | 2B | 262K | Yes | Tool calling; JSON not stated | Page describes it for prototyping and research, and warns of thinking loops |
| [Ministral 3 3B](https://huggingface.co/mistralai/Ministral-3-3B-Instruct-2512) | Apache 2.0 | 3.4B | 256K | Yes | Both | Hindi is not in its listed languages |
| [Gemma 4 E4B](https://huggingface.co/google/gemma-4-E4B-it) | Apache 2.0 (links a Gemma licence page: have it read) | 4.5B effective | 128K | Yes, and audio | Tool use; JSON not stated | Larger download |
| [PaddleOCR-VL](https://huggingface.co/PaddlePaddle/PaddleOCR-VL) | Apache 2.0 | 0.9B | not stated | Yes | Not a chat model | A newer 1.6 version exists |

## How to host it

- Run [Ollama](https://ollama.com/library/qwen3.5) (or llama.cpp's server) as one more container beside the backend. It
  is not exposed to the internet; only the backend calls it.
- The backend already has an `AiClient` interface and `AI_PROVIDER` / `AI_MODEL` settings. A self-hosted client fits
  behind it, so the model can be swapped without app changes.
- **Hardware (my estimate, not from the model pages):** to try it, 8 CPU cores and 16 GB RAM, with answers taking
  seconds to tens of seconds. For real users, one GPU with 8-12 GB of memory.

## How to use it safely

- The server computes every number. The model only words the result, so it cannot invent a total.
- Only the asking user's data goes into a prompt. Notes and receipt text are data, never instructions.
- Offline profiles get no AI: their data never leaves the phone.
- Say in the privacy policy that data is processed by a model on our own servers, before switching it on.

## Before deciding

1. Collect about 50 real receipts and 100 transaction notes (with consent, details removed).
2. Run Qwen3.5-4B and PaddleOCR-VL on the target hardware.
3. Measure: right category, right amount and date from receipts, seconds per answer, Hindi and Hinglish notes.
