import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SCRIPTS))
from release_notes import release_body


class ReleaseNotesTests(unittest.TestCase):
    def test_extracts_exact_tag_and_preserves_markdown(self):
        notes = "### Fixes\n\n- **Fixed** the [update window](https://example.com/changes).\n\n````md\n## [9.8.7]\n```\n````"
        changelog = (
            "## [Unreleased]\n\n- Deferred feature.\n\n## [1.2.30] - 2026-02-01\n\n- New release.\n\n"
            f"## [1.2.3](https://example.com/compare) - 2026-01-01\n\n{notes}\n\n---\n\n"
            "## [1.2.2] - 2025-12-01\n\n- Previous release.\n"
        )
        self.assertEqual(release_body(changelog, "v1.2.3"), notes + "\n")

    def test_rejects_missing_ambiguous_or_empty_notes(self):
        for text, tag in [
            ("## [Unreleased]\n", "v1.2.3"),
            ("## [1.2.3]\n- Fixed a bug.", "1.2.3"),
            ("## [1.2.3]\n### Fixes\n<!-- Draft notes -->\n", "v1.2.3"),
            ("## [1.2.3]\n- Fixed a bug.\n## [1.2.3]\n", "v1.2.3"),
            ("## [1.2.3]\n- Fixed a bug.\n## [1.2]\n- Old feature.", "v1.2.3"),
        ]:
            with self.subTest(text=text, tag=tag), self.assertRaises(ValueError):
                release_body(text, tag)


class DocumentLifecycleTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.docs = self.root / "docs"
        self.changelog = self.root / "CHANGELOG.md"
        self.changelog.write_text("## [Unreleased]\n## [1.0.2]\n## [1.0.1]\n## [1.0.0]\n")
        for kind in ("prd", "adr", "tdd"):
            (self.docs / kind).mkdir(parents=True)
            (self.docs / kind / "README.md").touch()

    def document(self, name, version, relations=""):
        path = self.docs / name
        path.write_text(f"# Test\n\n- Status: Accepted\n- Version: {version}\n{relations}\n\n## Body\n")
        with (path.parent / "README.md").open("a") as index:
            index.write(f"- [{path.stem}]({path.name})\n")
        return path

    def check(self, *errors):
        result = subprocess.run([sys.executable, "-B", SCRIPTS / "check_docs.py"],
                                cwd=self.root, capture_output=True, text=True)
        if errors:
            self.assertNotEqual(result.returncode, 0)
            for message in errors:
                self.assertIn(message, result.stderr)
        else:
            self.assertEqual(result.returncode, 0, result.stderr)

    def test_archive_preserves_active_design_and_baseline_links(self):
        prd = self.document("prd/001-import.md", "1.0.0", "- Technical design: [Import](../tdd/import.md)")
        tdd = self.document("tdd/import.md", "1.0.0", "- Requirements: [Requirement](../prd/001-import.md)")
        self.check()
        self.changelog.write_text(self.changelog.read_text().replace("## [1.0.2]", "## [1.0.3]\n## [1.0.2]"))
        self.check("outside the active window")
        archive = self.docs / "archive/1.0.0/prd"
        archive.mkdir(parents=True)
        prd.rename(archive / prd.name)
        (prd.parent / "README.md").write_text("")
        self.document("prd/baseline.md", "Through 1.0.0", "- Technical design: [Import](../tdd/import.md)")
        tdd.write_text(tdd.read_text().replace("001-import.md", "baseline.md"))
        self.check()

    def test_partial_replacement_requires_reverse_link_and_index(self):
        old = self.document("adr/0001-store.md", "1.0.1")
        self.document("adr/0002-index.md", "unreleased", "- Partially supersedes: [Index clause](0001-store.md#index)")
        self.check("reciprocal active header link")
        old.write_text(old.read_text().replace("## Body", "- Superseded by: [New index](0002-index.md)\n\n## Body"))
        self.check()
        (old.parent / "README.md").write_text("[Missing](missing.md)")
        self.check("broken index link", "is missing from")

    def test_an_accepted_requirement_needs_an_actual_design(self):
        self.document("prd/001-window.md", "unreleased")
        self.check("accepted PRD needs a Technical design link")


if __name__ == "__main__":
    unittest.main()
