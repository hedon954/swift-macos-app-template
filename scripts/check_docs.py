"""Validate the active document indexes and reciprocal lifecycle links."""
import re
import sys
from pathlib import Path

from release_notes import sections

DOCS = Path("docs").resolve()
REVERSE = {
    "Revises": {"Revised by"}, "Revised by": {"Revises"},
    "Supersedes": {"Superseded by"}, "Partially supersedes": {"Superseded by"}, "Superseded by": {"Supersedes", "Partially supersedes"},
    "Technical design": {"Requirements"}, "Requirements": {"Technical design"},
    "Based on": {"Related decisions", "Implemented by"}, "Related decisions": {"Based on"}, "Implemented by": {"Based on"},
}


def links(document, text):
    for dest in re.findall(r"\[[^\]]*\]\(([^)]+)\)", text):
        path = dest.partition("#")[0]
        if path and not re.match(r"[a-zA-Z][\w+.-]*:", path):
            yield (document.parent / path).resolve()


def metadata(text):
    header = re.split(r"^##\s", text, maxsplit=1, flags=re.M)[0]
    fields = {}
    field = None
    for line in header.splitlines():
        match = re.match(r"^- ([^：:]+)[：:]\s*(.*)$", line)
        if match:
            field = match[1]
            fields[field] = fields.get(field, "") + " " + match[2]
        elif field and re.match(r"^\s+- ", line):
            fields[field] += " " + line
        else:
            field = None
    return {name: value.strip() for name, value in fields.items()}


def check():
    changelog = sections(Path("CHANGELOG.md").read_text(encoding="utf-8"))
    recent = [v for v in changelog if v != "Unreleased"][:3]
    if "Unreleased" not in changelog:
        yield "CHANGELOG.md needs ## [Unreleased]"
    edges = {}
    for kind in ("prd", "adr", "tdd"):
        directory = DOCS / kind
        index = directory / "README.md"
        indexed = set(links(index, index.read_text(encoding="utf-8")))
        for target in indexed:
            if not target.is_file():
                yield f"{index}: broken index link to {target}"
        for doc in sorted(directory.glob("*.md")):
            if doc == index:
                continue
            if doc not in indexed:
                yield f"{doc} is missing from {index}"
            fields = metadata(doc.read_text(encoding="utf-8"))
            if not fields.get("Status") or not fields.get("Version"):
                yield f"{doc}: add Status and Version to the header"
            if kind in ("prd", "adr") and doc.name != "baseline.md" and fields.get("Version") not in ["unreleased", *recent]:
                yield f"{doc}: version outside the active window (unreleased or {recent}); review baseline and archive"
            relations = {label: set(links(doc, fields.get(label, ""))) for label in REVERSE}
            edges[doc] = relations
            if kind == "prd" and doc.name != "baseline.md" and fields.get("Status") == "Accepted" and not relations["Technical design"]:
                yield f"{doc}: accepted PRD needs a Technical design link"
    for doc, relations in edges.items():
        for label, targets in relations.items():
            for target in targets:
                if not target.is_file():
                    yield f"{doc}: missing {label} target {target}"
                elif not any(doc in edges.get(target, {}).get(key, ()) for key in REVERSE[label]):
                    yield f"{doc}: {label} needs a reciprocal active header link in {target}"
                elif label in ("Technical design", "Requirements") and target.parent.name != {"Technical design": "tdd", "Requirements": "prd"}[label]:
                    yield f"{doc}: incorrect document type for {label}: {target}"


if __name__ == "__main__":
    try:
        errors = list(check())
    except (ValueError, OSError) as error:
        sys.exit(str(error))
    if errors:
        sys.exit("\n".join(errors))
    print("Active document indexes, release window and lifecycle links passed.")
