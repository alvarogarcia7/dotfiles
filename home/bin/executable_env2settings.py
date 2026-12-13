#!/usr/bin/env python3
"""Convert a .env file into the "env" block of a Claude Code settings.local.json.

Usage:
  env2settings.py [ENV_FILE] [-o OUTPUT] [--dry-run]

  ENV_FILE  defaults to ./.env
  OUTPUT    defaults to ./.claude/settings.local.json

Existing keys in OUTPUT other than "env" are kept. Keys already present in the
"env" block are replaced by the values from ENV_FILE; other "env" keys are kept.
"""

import argparse
import json
import os
import re
import sys
import tempfile

LINE_RE = re.compile(r"^\s*(?:export\s+)?([A-Za-z_][A-Za-z0-9_.-]*)\s*=\s*(.*)$")


def parse_value(raw: str) -> str:
    raw = raw.strip()
    if raw[:1] in ("'", '"'):
        quote = raw[0]
        end = 1
        while end < len(raw):
            if quote == '"' and raw[end] == "\\":
                end += 2  # skip the escaped character
                continue
            if raw[end] == quote:
                break
            end += 1
        else:
            raise ValueError(f"unterminated {quote} quote in value: {raw}")
        value = raw[1:end]
        if quote == '"':
            value = re.sub(r"\\(.)", lambda m: {"n": "\n", "t": "\t"}.get(m.group(1), m.group(1)), value)
        return value
    # Unquoted: strip an inline comment that starts with " #".
    value = re.split(r"\s+#", raw, maxsplit=1)[0]
    return value.strip()


def parse_env_file(path: str) -> dict:
    env = {}
    with open(path, encoding="utf-8") as fh:
        for lineno, line in enumerate(fh, start=1):
            stripped = line.strip()
            if not stripped or stripped.startswith("#"):
                continue
            match = LINE_RE.match(line)
            if not match:
                raise ValueError(f"{path}:{lineno}: not a KEY=VALUE line: {line.rstrip()}")
            key, raw = match.groups()
            try:
                env[key] = parse_value(raw)
            except ValueError as exc:
                raise ValueError(f"{path}:{lineno}: {exc}") from exc
    return env


def load_settings(path: str) -> dict:
    if not os.path.exists(path):
        return {}
    with open(path, encoding="utf-8") as fh:
        text = fh.read()
    if not text.strip():
        return {}
    data = json.loads(text)
    if not isinstance(data, dict):
        raise ValueError(f"{path} does not contain a JSON object")
    return data


def write_atomic(path: str, data: dict) -> None:
    directory = os.path.dirname(os.path.abspath(path))
    os.makedirs(directory, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=directory, prefix=".settings-", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(data, fh, indent=2, ensure_ascii=False)
            fh.write("\n")
        os.chmod(tmp, 0o600)
        os.replace(tmp, path)
    except BaseException:
        if os.path.exists(tmp):
            os.unlink(tmp)
        raise


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("env_file", nargs="?", default=".env")
    parser.add_argument("-o", "--output", default=os.path.join(".claude", "settings.local.json"))
    parser.add_argument("--dry-run", action="store_true", help="print the result instead of writing")
    args = parser.parse_args()

    try:
        new_env = parse_env_file(args.env_file)
        settings = load_settings(args.output)
    except (OSError, ValueError, json.JSONDecodeError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1

    existing_env = settings.get("env", {})
    if not isinstance(existing_env, dict):
        print(f"error: 'env' in {args.output} is not an object", file=sys.stderr)
        return 1
    existing_env.update(new_env)
    settings["env"] = existing_env

    if args.dry_run:
        print(json.dumps(settings, indent=2, ensure_ascii=False))
        return 0

    try:
        write_atomic(args.output, settings)
    except OSError as exc:
        print(f"error: cannot write {args.output}: {exc}", file=sys.stderr)
        return 1
    print(f"wrote {len(new_env)} variable(s) from {args.env_file} to {args.output}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
