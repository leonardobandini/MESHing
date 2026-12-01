"""Update the bilingual offline guide for the local 3.0.17 candidate."""
from pathlib import Path

root = Path(__file__).resolve().parent.parent / "docs" / "help-gmsh-v2"
for language in ("it", "en"):
    page = root / f"index-{language}.html"
    text = page.read_text(encoding="utf-8")
    if text.count("3.0.16") < 4 or "3.0.17" in text:
        raise ValueError(f"Unexpected help version: {page}")
    page.write_text(text.replace("3.0.16", "3.0.17"), encoding="utf-8")
