import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
import time
import urllib.request

import yaml


def collect(text):
    directory = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "voxtype"
    deadline = directory / "collect-until"
    try:
        now = int(time.time())
        if not deadline.exists() or now >= int(deadline.read_text()):
            return
        row = {"timestamp": now, "raw": text}
        audio = None
        try:
            if source := os.environ.get("VOXTYPE_SAMPLE_WAV"):
                audio_dir = directory / "audio"
                audio_dir.mkdir(mode=0o700, exist_ok=True)
                with open(source, "rb") as wav, tempfile.NamedTemporaryFile(
                    dir=audio_dir, suffix=".wav", delete=False
                ) as sample:
                    audio = Path(sample.name)
                    shutil.copyfileobj(wav, sample)
                row["audio"] = str(audio.relative_to(directory))
        except OSError:
            if audio is not None:
                audio.unlink(missing_ok=True)
                audio = None
            print("Could not save dictation audio; recording text only", file=sys.stderr)
        try:
            flags = os.O_WRONLY | os.O_APPEND | os.O_CREAT | os.O_NOFOLLOW
            with os.fdopen(os.open(directory / "raw.jsonl", flags, 0o600), "ab") as stream:
                stream.write((json.dumps(row, ensure_ascii=False) + "\n").encode())
        except OSError:
            if audio is not None:
                audio.unlink(missing_ok=True)
            raise
    except (OSError, ValueError):
        print("Could not record dictation sample", file=sys.stderr)


def messages(text, prompt_file):
    config = yaml.safe_load(Path(prompt_file).read_text(encoding="utf-8"))
    yield {"role": "system", "content": config["prompt"]}
    for example in config.get("examples", []):
        yield {"role": "user", "content": example["input"]}
        yield {"role": "assistant", "content": example["output"]}
    yield {"role": "user", "content": text}


def clean(text, model, port, prompt_file):
    payload = {
        "model": model,
        "messages": list(messages(text, prompt_file)),
        "temperature": 0,
        "chat_template_kwargs": {"enable_thinking": False},
    }
    request = urllib.request.Request(
        f"http://127.0.0.1:{port}/v1/chat/completions",
        data=json.dumps(payload).encode(),
        headers={"Content-Type": "application/json"},
    )
    with urllib.request.urlopen(request, timeout=14) as response:
        choice = json.load(response)["choices"][0]
    result = choice["message"]["content"].strip()
    if choice["finish_reason"] != "stop" or not result or "<think>" in result:
        return text
    return result


if __name__ == "__main__":
    text = sys.stdin.read()
    collect(text)
    try:
        result = clean(text, sys.argv[1], int(sys.argv[2]), sys.argv[3])
    except (OSError, ValueError, KeyError, TypeError, IndexError, AttributeError, yaml.YAMLError):
        result = text
    sys.stdout.write(result)
