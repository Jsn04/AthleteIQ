"""
Shared LLM caller with timeout and rate-limit handling.

All AI endpoints import `call_llm` from here instead of duplicating
the provider switching logic. The Groq client is created once at
module level for connection pooling.
"""

import asyncio
import re
import time
from typing import Optional

from config import AI_PROVIDER, AI_MODEL, ASSISTANT_MODEL, GROQ_API_KEY, OPENAI_API_KEY, ANTHROPIC_API_KEY

_LLM_TIMEOUT = 15  # seconds — fail fast on Render free tier

# Module-level clients for connection reuse
_groq_client = None
_openai_client = None
_anthropic_client = None


def _get_groq():
    global _groq_client
    if _groq_client is None:
        from groq import Groq
        _groq_client = Groq(api_key=GROQ_API_KEY, timeout=_LLM_TIMEOUT)
    return _groq_client


def _get_openai():
    global _openai_client
    if _openai_client is None:
        from openai import OpenAI
        _openai_client = OpenAI(api_key=OPENAI_API_KEY, timeout=_LLM_TIMEOUT)
    return _openai_client


def _get_anthropic():
    global _anthropic_client
    if _anthropic_client is None:
        import anthropic
        _anthropic_client = anthropic.Anthropic(api_key=ANTHROPIC_API_KEY)
    return _anthropic_client


# Public: callers need to recognise this to report it as a wait rather than
# as a failure, or to stop trying to parse it as JSON.
RATE_LIMIT_MSG = "AI coach is resting — refresh in a moment."
_RATE_LIMIT_MSG = RATE_LIMIT_MSG

# Each model has a daily allowance of its own. One that is used up is left
# alone until the provider said to come back, and the other answers meanwhile.
_resting: dict = {}


def _rest(model: str, err: str):
    wait = re.search(r"try again in (?:(\d+)h)?(?:(\d+)m(?!s))?(?:([\d.]+)(m?)s)?", err)
    h, m, sec, milli = wait.groups() if wait else (None, None, None, None)
    seconds = int(h or 0) * 3600 + int(m or 0) * 60 + float(sec or 0) / (1000 if milli else 1)
    _resting[model] = time.monotonic() + min(max(seconds, 1), 900)


_JSON = {"response_format": {"type": "json_object"}}


def _call_llm_sync(prompt: str, max_tokens: int = 250,
                   temperature: float = 0.7, timeout: Optional[int] = None,
                   json_mode: bool = False,
                   messages: Optional[list] = None,
                   model: Optional[str] = None) -> str:
    """One call to the configured model.

    Pass `messages` (system / user / assistant turns) for a conversation;
    `prompt` is then ignored. `model` replaces the default for this call.

    `timeout` overrides the pooled client's own deadline per request. The
    default suits a short insight; anything that has to come back as a long
    block of JSON needs considerably longer, a lower temperature, and
    `json_mode`, which makes the provider guarantee the shape instead of us
    hoping the model remembered to.
    """
    turns = messages or [{"role": "user", "content": prompt}]

    if AI_PROVIDER == "groq":
        client = _get_groq()
        first = model or AI_MODEL
        for name in dict.fromkeys((first, AI_MODEL, ASSISTANT_MODEL)):
            if _resting.get(name, 0) > time.monotonic():
                continue
            try:
                response = client.chat.completions.create(
                    model=name,
                    max_tokens=max_tokens,
                    temperature=temperature,
                    timeout=timeout or _LLM_TIMEOUT,
                    # gpt-oss are reasoning models: without a reasoning budget cap
                    # the thinking consumes max_tokens and content comes back empty.
                    reasoning_effort="low",
                    messages=turns,
                    **_JSON if json_mode else {},
                )
                return (response.choices[0].message.content or "").strip()
            except Exception as e:
                err = str(e)
                if "rate_limit_exceeded" in err or "429" in err:
                    _rest(name, err)
                    continue
                if "timeout" in err.lower() or "timed out" in err.lower():
                    return _RATE_LIMIT_MSG
                raise
        return _RATE_LIMIT_MSG

    elif AI_PROVIDER == "openai":
        client = _get_openai()
        response = client.chat.completions.create(
            model=model or AI_MODEL,
            max_tokens=max_tokens,
            temperature=temperature,
            timeout=timeout or _LLM_TIMEOUT,
            messages=turns,
            **_JSON if json_mode else {},
        )
        return response.choices[0].message.content.strip()

    elif AI_PROVIDER == "anthropic":
        client = _get_anthropic()
        system = "\n\n".join(t["content"] for t in turns if t["role"] == "system")
        response = client.messages.create(
            model=model or AI_MODEL,
            max_tokens=max_tokens,
            **{"system": system} if system else {},
            messages=[t for t in turns if t["role"] != "system"],
        )
        return response.content[0].text.strip()

    else:
        raise ValueError(f"Unknown AI_PROVIDER: '{AI_PROVIDER}'.")


async def call_llm(prompt: str, max_tokens: int = 250,
                   temperature: float = 0.7, timeout: Optional[int] = None,
                   json_mode: bool = False,
                   messages: Optional[list] = None,
                   model: Optional[str] = None) -> str:
    return await asyncio.to_thread(
        _call_llm_sync, prompt, max_tokens, temperature, timeout, json_mode, messages, model
    )
