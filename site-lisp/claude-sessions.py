"""List Claude Code sessions on this machine as JSON, newest first.

Run by `my/claude--sessions' in config.org: here for SPC j r, and on the
thinkpad for SPC j R as `ssh HOST python3 - LIMIT < claude-sessions.py'.
Takes cwd and the first real prompt from the file's head, the latest title
from its tail; skips headless `claude -p' runs and title-only stubs.
"""

import json
import os
import re
import sys

LIMIT = int(sys.argv[1]) if len(sys.argv) > 1 else 150
HEAD = 1 << 20  # big enough to get past a huge first prompt to cwd/entrypoint
TAIL = 65536
ROOT = os.path.expanduser("~/.claude/projects")
SESSION_DIR = re.compile(r"^[0-9a-f-]{36}$")

CWD = re.compile(r'"cwd":"([^"]+)"')
PROMPT = re.compile(
    r'"type":"user","message":\{"role":"user","content":'
    r'(?:"([^"]*)"|\[\{"type":"text","text":"([^"]*)")'
)
# The first record's entrypoint; sdk-cli = claude -p (gosplan workers, Bunter jobs...)
ENTRYPOINT = re.compile(r'"entrypoint":"([^"]+)"')
TITLE = re.compile(r'"(?:customTitle|aiTitle|summary)":"([^"]+)"')


def session_files():
    for dirpath, dirnames, filenames in os.walk(ROOT):
        # skip subagent transcripts (<session>/subagents/...)
        # and claude-mem's observer sessions (its own summariser, not yours)
        dirnames[:] = [d for d in dirnames if d != "subagents" and not SESSION_DIR.match(d)
                       and not d.endswith("-claude-mem-observer-sessions")]
        for name in filenames:
            if name.endswith(".jsonl"):
                path = os.path.join(dirpath, name)
                try:
                    yield os.stat(path), path
                except OSError:
                    pass


def info(st, path):
    with open(path, "rb") as f:
        head = f.read(HEAD).decode("utf-8", "replace")
        if st.st_size > HEAD:
            f.seek(max(HEAD, st.st_size - TAIL))
            tail = f.read().decode("utf-8", "replace")
        else:
            tail = head
    m = ENTRYPOINT.search(head)
    if m and m.group(1) == "sdk-cli":
        return None
    m = CWD.search(head)
    if not m:  # no messages, e.g. the title-only stub a hop leaves behind
        return None
    cwd = m.group(1)
    prompt = None
    for m in PROMPT.finditer(head):
        text = (m.group(1) or m.group(2) or "").replace("\\n", " ").strip()
        if text and not text.startswith(("<", "/", "Caveat:")):
            prompt = text
            break
    titles = TITLE.findall(tail)
    title = titles[-1] if titles else prompt
    if not title:
        return None
    if len(title) > 70:
        title = title[:69] + "…"
    return {"id": os.path.basename(path)[:-6], "cwd": cwd, "title": title, "time": st.st_mtime}


sessions = []
for st, path in sorted(session_files(), key=lambda x: x[0].st_mtime, reverse=True):
    s = info(st, path)
    if s:
        sessions.append(s)
        if len(sessions) == LIMIT:
            break
json.dump(sessions, sys.stdout)
