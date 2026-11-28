"""Minimal provider adapter for OpenAI-compatible chat endpoints."""

import base64
import json
import os
import re
import time
from urllib.error import HTTPError
from urllib.parse import urlsplit
from urllib.request import HTTPRedirectHandler, ProxyHandler, Request, build_opener


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


class ChatModel:
    def __init__(self, url, model, key_env, timeout, max_tokens, json_mode, thinking_off):
        parsed = urlsplit(url)
        local = parsed.hostname in {"localhost", "127.0.0.1", "::1"}
        if parsed.username or parsed.password or parsed.query or parsed.fragment or (
            parsed.scheme != "https" and not (local and parsed.scheme == "http")
        ):
            raise ValueError("Use an HTTPS API base or a local loopback HTTP base")
        self.url = url.rstrip("/")
        if not self.url.endswith("/chat/completions"):
            self.url += "/chat/completions"
        self.model = model
        self.token = os.getenv(key_env, "") if key_env else ""
        if key_env and not self.token:
            raise ValueError(f"Missing credential environment variable {key_env}")
        if not local and not self.token:
            raise ValueError("Remote providers require an explicit --api-key-env")
        self.opener = build_opener(NoRedirect(), ProxyHandler({})) if local else build_opener(NoRedirect())
        self.timeout = timeout
        self.max_tokens = max_tokens
        self.json_mode = json_mode
        self.thinking_off = thinking_off

    def decide(self, prompt, observation, frame):
        started = time.monotonic()
        user_input = json.dumps(observation, ensure_ascii=False, separators=(",", ":"))
        content = user_input
        if frame is not None:
            content = [
                {"type": "text", "text": user_input},
                {"type": "image_url", "image_url": {
                    "url": "data:image/jpeg;base64," + base64.b64encode(frame).decode("ascii")}},
            ]
        payload = {
            "model": self.model, "stream": False, "temperature": 0,
            "max_tokens": self.max_tokens,
            "messages": [{"role": "system", "content": prompt},
                         {"role": "user", "content": content}],
        }
        if self.json_mode:
            payload["response_format"] = {"type": "json_object"}
        if self.thinking_off:
            payload["enable_thinking"] = False
        headers = {"Content-Type": "application/json"}
        if self.token:
            headers["Authorization"] = "Bearer " + self.token
        request = Request(self.url, json.dumps(payload).encode(), headers, method="POST")
        try:
            with self.opener.open(request, timeout=self.timeout) as response:
                data = json.loads(response.read(2_000_000))
            message = data["choices"][0]["message"].get("content") or ""
            result = {
                "latency_ms": round((time.monotonic() - started) * 1000),
                "usage": {key: value for key, value in (data.get("usage") or {}).items()
                          if key in {"prompt_tokens", "completion_tokens", "total_tokens"}
                          and isinstance(value, int) and value >= 0},
                "model_reported": str(data.get("model", self.model))[:100],
                "response": message[:1200],
            }
            try:
                cleaned = re.sub(r"^\s*```(?:json)?\s*|\s*```\s*$", "", message, flags=re.I)
                result["decision"] = json.loads(cleaned)
            except (ValueError, TypeError):
                result["error"] = "invalid_json"
            return result
        except (OSError, ValueError, KeyError, IndexError, TypeError) as error:
            return {"latency_ms": round((time.monotonic() - started) * 1000),
                    "error": f"http_{error.code}" if isinstance(error, HTTPError) else type(error).__name__}
