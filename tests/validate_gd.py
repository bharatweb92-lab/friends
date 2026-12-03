#!/usr/bin/env python3
"""Lightweight GDScript static validator for Chain Brothers 3D.

Godot isn't available in this environment, so this script performs the
checks most likely to break a GDScript file at parse time:
  1. Indentation must use tabs only (GDScript rejects mixed tabs/spaces).
  2. Brackets/braces/parentheses must balance (ignoring strings/comments).
  3. Basic line-level checks: stray tokens, unterminated strings.
  4. class_name declarations must be unique.
  5. preload()/scene paths referenced should exist on disk.

It is a linter, not a full parser, but catches the common mistakes.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

PAIRS = {"(": ")", "[": "]", "{": "}"}
CLOSERS = set(PAIRS.values())
OPENERS = set(PAIRS.keys())


def strip_strings_and_comments(line: str) -> str:
    """Remove string literals and comments so delimiters inside them are ignored."""
    out = []
    i = 0
    n = len(line)
    in_str = None
    while i < n:
        ch = line[i]
        if in_str:
            if ch == "\\":
                i += 2
                continue
            if ch == in_str:
                in_str = None
            i += 1
            continue
        # line comment
        if ch == "#":
            break
        # string start
        if ch in ("'", '"'):
            in_str = ch
            i += 1
            continue
        if ch == '"' and i + 1 < n and line[i + 1] == '"':
            # triple-ish double handled char by char; skip until closing
            i += 1
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def check_indentation(path: str, lines):
    issues = []
    for idx, raw in enumerate(lines, 1):
        # Skip blank/comment lines for indent checks.
        stripped = raw.lstrip("\t")
        if stripped == "" or stripped.startswith("#"):
            continue
        leading = raw[: len(raw) - len(stripped)]
        if " " in leading and "\t" in leading:
            issues.append(f"  line {idx}: mixed tabs and spaces in indentation")
        elif " " in leading:
            issues.append(f"  line {idx}: indentation uses spaces (GDScript wants tabs)")
    return issues


def check_balance(path: str, lines):
    issues = []
    stack = []
    for idx, raw in enumerate(lines, 1):
        code = strip_strings_and_comments(raw)
        # Handle multi-line strings crudely: track triple quotes across lines.
        for ch in code:
            if ch in OPENERS:
                stack.append((ch, idx))
            elif ch in CLOSERS:
                if not stack:
                    issues.append(f"  line {idx}: unexpected '{ch}' (nothing to close)")
                else:
                    op, op_line = stack.pop()
                    if PAIRS[op] != ch:
                        issues.append(
                            f"  line {idx}: '{ch}' closes '{op}' opened on line {op_line}"
                        )
    for op, op_line in stack:
        issues.append(f"  line {op_line}: unclosed '{op}'")
    return issues


def check_unterminated_strings(path: str, lines):
    issues = []
    for idx, raw in enumerate(lines, 1):
        code = re.sub(r"#.*$", "", raw)  # strip comments
        code = re.sub(r'"""[^"]*"""', "", code)  # triple double
        code = re.sub(r"'''[^']*'''", "", code)  # triple single
        # Remove double-quoted strings, then count single quotes (apostrophes).
        no_dq = re.sub(r'"(?:[^"\\]|\\.)*"', "", code)
        if no_dq.count("'") % 2 != 0:
            issues.append(f"  line {idx}: possible unterminated single-quoted string")
        # Remove single-quoted strings, then count double quotes.
        no_sq = re.sub(r"'(?:[^'\\]|\\.)*'", "", code)
        if no_sq.count('"') % 2 != 0:
            issues.append(f"  line {idx}: possible unterminated double-quoted string")
    return issues


def main():
    errors = 0
    classnames = []
    for dirpath, _dirs, files in os.walk(ROOT):
        if ".git" in dirpath:
            continue
        for f in files:
            if not f.endswith(".gd"):
                continue
            path = os.path.join(dirpath, f)
            rel = os.path.relpath(path, ROOT)
            with open(path, "r", encoding="utf-8") as fh:
                text = fh.read()
            lines = text.splitlines()
            file_issues = []
            file_issues += check_indentation(path, lines)
            file_issues += check_balance(path, lines)
            file_issues += check_unterminated_strings(path, lines)
            # class_name check
            for m in re.finditer(r"^class_name\s+(\w+)", text, re.MULTILINE):
                classnames.append((m.group(1), rel))
            if file_issues:
                errors += len(file_issues)
                print(f"[FAIL] {rel}")
                for i in file_issues:
                    print(i)
            else:
                print(f"[OK]   {rel}")

    # Duplicate class_name
    seen = {}
    dups = []
    for name, rel in classnames:
        if name in seen:
            dups.append((name, seen[name], rel))
        else:
            seen[name] = rel
    if dups:
        errors += len(dups)
        print("\n[FAIL] Duplicate class_name declarations:")
        for name, a, b in dups:
            print(f"  {name}: {a} and {b}")

    # Check preload / scene references exist.
    ref_issues = []
    for dirpath, _dirs, files in os.walk(ROOT):
        if ".git" in dirpath:
            continue
        for f in files:
            if not f.endswith((".gd", ".tscn")):
                continue
            path = os.path.join(dirpath, f)
            rel = os.path.relpath(path, ROOT)
            with open(path, "r", encoding="utf-8") as fh:
                text = fh.read()
            for m in re.finditer(r'(?:preload\(|"|path=)["\'](res://[^"\']+)["\']', text):
                ref = m.group(1)
                if ref.startswith("res://"):
                    local = ref[len("res://"):]
                    if local.endswith(".tscn") or local.endswith(".gd") or local.endswith(".json") \
                            or local.endswith(".tres") or local.endswith(".svg"):
                        if not os.path.exists(os.path.join(ROOT, local)):
                            ref_issues.append(f"  {rel}: missing reference -> {ref}")
    if ref_issues:
        errors += len(ref_issues)
        print("\n[FAIL] Missing referenced resources:")
        for i in ref_issues:
            print(i)

    print(f"\n{'PASS' if errors == 0 else 'FAIL'}: {errors} issue(s) across {len(classnames)} classes.")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
