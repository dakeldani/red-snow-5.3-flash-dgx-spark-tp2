#!/usr/bin/env bash
# Smoke test against the head's API: /v1/models lists SERVED_NAME, and a greedy chat request returns a
# non-empty answer (not one repeated character).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/config.sh"

mkdir -p "$RUN_LOG_DIR"
key="$(cat "$API_KEY_FILE")"
url="http://127.0.0.1:$API_PORT"

curl -fsS -m 10 -H "Authorization: Bearer $key" "$url/v1/models" > "$RUN_LOG_DIR/models.json"
python3 - "$RUN_LOG_DIR/models.json" "$SERVED_NAME" <<'PY'
import json, sys
ids = [m.get("id") for m in json.load(open(sys.argv[1])).get("data", [])]
if sys.argv[2] not in ids:
    sys.exit(f"/v1/models does not list {sys.argv[2]}: {ids}")
print("models:", ", ".join(ids))
PY

smoke_json="$(python3 - "$SERVED_NAME" <<'PY'
import json, sys
print(json.dumps({"model": sys.argv[1],
                  "messages": [{"role": "user", "content": "Reply with exactly: ready"}],
                  "temperature": 0, "max_tokens": 32,
                  "chat_template_kwargs": {"enable_thinking": False}}))
PY
)"

curl -fsS -m "$SMOKE_TIMEOUT" -H "Authorization: Bearer $key" "$url/v1/chat/completions" \
  -H 'Content-Type: application/json' -d "$smoke_json" > "$RUN_LOG_DIR/smoke.json"

python3 - "$RUN_LOG_DIR/smoke.json" <<'PY'
import json, sys
reply = json.load(open(sys.argv[1], encoding="utf-8"))
if reply.get("error") is not None:
    sys.exit("an error reply")
message = reply["choices"][0]["message"]
content = message.get("content")
if message.get("role") != "assistant" or not isinstance(content, str) or not content.strip():
    sys.exit("no answer from the assistant")
text = content.strip()
if len(text) >= 8 and len(set(text)) <= 2:
    sys.exit("one character repeated")
print("smoke:", text[:120])
PY
