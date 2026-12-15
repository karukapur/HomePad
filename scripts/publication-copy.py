"""Create a new local main-only copy from the original private HomePad checkout."""
import os
from pathlib import Path
import subprocess
import sys


def git(*args, cwd=None):
    return subprocess.check_output(["git", *args], cwd=cwd)


def require(condition, message):
    if not condition:
        sys.exit(message)


if len(sys.argv) != 2:
    sys.exit("Usage: python3 scripts/publication-copy.py NEW_DIRECTORY")
dest = Path(sys.argv[1]).resolve()
require(not dest.exists(), "Destination must not exist")
os.umask(0o077)
approved = b"88827502+karukapur@users.noreply.github.com"
original = git("log", "-1", "--format=%ae", "f654b7d40f2e4fbf770e960577fb3adc096be618").strip()
require(original != approved and original in git("log", "main", "--format=%ae").splitlines(),
        "Expected private baseline missing")
require(not git("tag"), "Review tags and signatures separately before rewriting")
require(git("branch", "--format=%(refname:short)").splitlines() == [b"main"],
        "Review branch scope before rewriting")
git("clone", "--no-local", "--single-branch", "--branch", "main", "--no-tags", ".", str(dest))


def copy_git(*args):
    return git(*args, cwd=dest)


copy_git("filter-repo", "--preserve-commit-hashes", "--preserve-commit-encoding",
         "--prune-empty", "never", "--prune-degenerate", "never", "--email-callback",
         f"return {approved!r} if email == {original!r} else email")
copy_git("config", "user.email", approved.decode())
require(not copy_git("remote"), "Unexpected remote")
rows = (dest / ".git/filter-repo/commit-map").read_bytes().splitlines()[1:]
mapping = dict(row.split() for row in rows)
require(len(mapping) == int(git("rev-list", "--count", "main")) == int(copy_git("rev-list", "--count", "HEAD")),
        "History length mismatch")
for before, after in mapping.items():
    headers, message = git("cat-file", "commit", before).split(b"\n\n", 1)
    expected = []
    for line in headers.splitlines():
        if line.startswith(b"parent "):
            line = b"parent " + mapping[line.split()[1]]
        if line.startswith((b"author ", b"committer ")):
            line = line.replace(b"<" + original + b">", b"<" + approved + b">")
        expected.append(line)
    require(copy_git("cat-file", "commit", after) == b"\n".join(expected) + b"\n\n" + message,
            "Unexpected metadata, signature, tree or message change")
require(original not in copy_git("log", "--all", "--format=%ae%n%ce%n%B"), "Personal address remains")
require(copy_git("rev-parse", "HEAD^{tree}") == git("rev-parse", "main^{tree}"), "Tree mismatch")
subprocess.run(["gitleaks", "git", "--redact", "--log-opts=--all --full-history"], cwd=dest, check=True)
print("Verified", len(mapping), "commits at", copy_git("rev-parse", "HEAD").decode().strip())
