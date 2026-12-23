import ast
import json
import re
import stat
import struct
import unittest
from pathlib import Path


REPOSITORY = Path(__file__).resolve().parents[1]


class ReleaseContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.manifest = json.loads((REPOSITORY / "manifest.json").read_text(encoding="utf-8"))

    def test_marketplace_manifest_contract(self):
        manifest = self.manifest
        self.assertEqual(manifest["schemaVersion"], 1)
        self.assertEqual(manifest["id"], "io.github.camerontucker.omaquickcalc")
        self.assertRegex(manifest["version"], r"^\d+\.\d+\.\d+$")
        self.assertEqual(manifest["kinds"], ["overlay"])
        self.assertTrue(manifest["keepLoaded"], "launcher setup requires the enabled overlay to load")
        entry_point = manifest["entryPoints"]["overlay"]
        self.assertEqual(Path(entry_point).name, entry_point)
        self.assertTrue((REPOSITORY / entry_point).is_file())

    def test_release_version_is_synchronized(self):
        version = self.manifest["version"]
        changelog = (REPOSITORY / "CHANGELOG.md").read_text(encoding="utf-8")
        installer = (REPOSITORY / "install.sh").read_text(encoding="utf-8")
        self.assertRegex(changelog, rf"(?m)^## {re.escape(version)}\b")
        self.assertIn(f"--version {version}", installer)

    def test_required_release_files_and_modes(self):
        for relative_path in (
            "AGENTS.md",
            "CHANGELOG.md",
            "LICENSE",
            "README.md",
            "SECURITY.md",
            "data/tax_schemes.json",
            "manifest.json",
            "PlainText.qml",
            "GuardedInput.qml",
            "omaquickcalc_paste.py",
            "omaquickcalc_state.py",
            "omaquickcalc_tax.py",
            "preview.png",
        ):
            with self.subTest(path=relative_path):
                self.assertTrue((REPOSITORY / relative_path).is_file())

        for relative_path in (
            "install.sh", "uninstall.sh", "omaquickcalc_contrast.py", "omaquickcalc_setup.py",
            "omaquickcalc_transform.py", "tests/run-qml.sh",
        ):
            mode = (REPOSITORY / relative_path).stat().st_mode
            self.assertTrue(mode & stat.S_IXUSR, f"{relative_path} must be executable")

    def test_store_assets_are_valid_and_within_host_limits(self):
        preview = REPOSITORY / "preview.png"
        data = preview.read_bytes()
        self.assertEqual(data[:8], b"\x89PNG\r\n\x1a\n")
        self.assertEqual(data[12:16], b"IHDR")
        width, height = struct.unpack(">II", data[16:24])
        self.assertGreaterEqual(width, 1280)
        self.assertGreaterEqual(height, 720)
        self.assertLessEqual(width * height, 40_000_000)
        self.assertLess(preview.stat().st_size, 50 * 1024 * 1024)
        self.assertEqual(
            preview.read_bytes(),
            (REPOSITORY / "assets/readme-calculation-history.png").read_bytes(),
            "the marketplace preview must stay on the cropped everyday calculator story",
        )
        self.assertEqual(list(REPOSITORY.rglob("*.mp4")), [], "video assets were intentionally removed")

    def test_readme_local_links_resolve(self):
        readme = (REPOSITORY / "README.md").read_text(encoding="utf-8")
        targets = re.findall(r"!?\[[^]]*\]\(([^)]+)\)", readme)
        targets.extend(
            re.findall(
                r'<(?:a|img)\b[^>]*\b(?:href|src)="([^"]+)"',
                readme,
                re.IGNORECASE,
            )
        )
        local_targets = [
            target.split("#", 1)[0]
            for target in targets
            if target and not target.startswith(("#", "http://", "https://"))
        ]
        self.assertTrue(local_targets)
        for target in local_targets:
            with self.subTest(target=target):
                self.assertTrue((REPOSITORY / target).is_file())

    def test_python_runtime_has_no_third_party_imports(self):
        standard_library = {
            "argparse", "calendar", "colorsys", "dataclasses", "datetime", "decimal",
            "fractions", "json", "locale", "math", "os", "pathlib", "re", "resource",
            "secrets", "selectors", "shlex", "stat", "subprocess", "sys", "tempfile",
            "time", "typing", "unicodedata", "zoneinfo", "__future__",
            "urllib", "omaquickcalc_tax", "omaquickcalc_rates",
        }
        for relative_path in (
            "omaquickcalc_backend.py", "omaquickcalc_contrast.py", "omaquickcalc_setup.py",
            "omaquickcalc_state.py", "omaquickcalc_tax.py", "omaquickcalc_transform.py",
            "omaquickcalc_paste.py", "omaquickcalc_rates.py",
        ):
            tree = ast.parse((REPOSITORY / relative_path).read_text(encoding="utf-8"))
            imported = {
                node.names[0].name.split(".")[0]
                for node in ast.walk(tree)
                if isinstance(node, ast.Import)
            }
            imported.update(
                node.module.split(".")[0]
                for node in ast.walk(tree)
                if isinstance(node, ast.ImportFrom) and node.module
            )
            self.assertEqual(imported - standard_library, set())

    def test_marketplace_install_does_not_depend_on_install_hook(self):
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        self.assertIn("Component.onCompleted: initStorage.running = true", qml)
        self.assertIn("id: launcherFile", qml)
        self.assertIn("X-OmaQuickCalc-Managed=true", qml)
        self.assertNotIn("install.sh", qml)
        self.assertIn('launcherPresence.command = ["test", "-e", root.launcherPath]', qml)

        launcher_view = qml.split("id: launcherFile", 1)[1].split("\n  }", 1)[0]
        self.assertNotIn(
            "watchChanges:", launcher_view,
            "deleting the owned launcher during uninstall must not recreate it",
        )
        self.assertNotIn("onFileChanged:", launcher_view)

    def test_helper_paths_do_not_depend_on_private_manifest_metadata(self):
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        self.assertNotIn("manifest.__sourceDir", qml)
        self.assertIn('String(Qt.resolvedUrl("."))', qml)
        self.assertIn("decodeURIComponent(", qml)
        for helper in (
            "omaquickcalc_backend.py",
            "omaquickcalc_contrast.py",
            "omaquickcalc_setup.py",
            "omaquickcalc_state.py",
            "omaquickcalc_transform.py",
        ):
            with self.subTest(helper=helper):
                self.assertIn(f'pluginDir + "/{helper}"', qml)

    def test_missing_dependencies_use_a_dedicated_first_run_step(self):
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        self.assertIn('if (setupPage === "dependencies") return [', qml)
        self.assertIn('label: "Install calculator engine"', qml)
        self.assertIn('"Missing: " + (missingDependencyPackages', qml)
        self.assertIn('root.setupPage = "installing-dependencies"', qml)
        self.assertIn('root.continueAfterDependencies()', qml)
        self.assertIn("visible: !root.setupOpen", qml)
        self.assertIn("dependencies installed. Returning to setup", qml)
        self.assertIn("'{\\\"resumeSetup\\\":true}'", qml)
        self.assertNotIn("Press Enter to close this terminal", qml)
        self.assertIn('"--app-id=TUI.float"', qml)
        self.assertIn('"--title=Install OmaQuickCalc"', qml)
        self.assertIn("root.dismiss()", qml)
        self.assertNotIn("id: installerPoll", qml)

    def test_shortcut_setup_uses_plain_language(self):
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        self.assertIn("Your other keyboard shortcuts stay untouched.", qml)
        self.assertNotIn("marked binding block", qml)
        self.assertNotIn("clipboard-blind", qml)

    def test_user_values_are_not_interpolated_into_shell_commands(self):
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        self.assertIn('copyProcess.command = ["wl-copy", "--", String(value)]', qml)
        self.assertIn('"--expression", root.activeExpression', qml)
        self.assertNotRegex(qml, r"bash.*(?:expression|evaluatedResult|activeExpression|result)")

        transform = (REPOSITORY / "omaquickcalc_transform.py").read_text(encoding="utf-8")
        self.assertNotIn("shell=True", transform)
        self.assertIn('["wl-copy", "--", result]', transform)

    def test_calculator_process_and_transport_are_bounded(self):
        backend = (REPOSITORY / "omaquickcalc_backend.py").read_text(encoding="utf-8")
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        self.assertIn("def _run_qalc_bounded(", backend)
        self.assertIn("resource.RLIMIT_AS", backend)
        self.assertNotIn("capture_output=True", backend)
        self.assertIn("maximumLength: 4096", qml)

    def test_local_state_reads_and_dynamic_text_are_bounded(self):
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        plain_text = (REPOSITORY / "PlainText.qml").read_text(encoding="utf-8")
        state_helper = (REPOSITORY / "omaquickcalc_state.py").read_text(encoding="utf-8")
        self.assertIn("textFormat: Text.PlainText", plain_text)
        self.assertNotRegex(qml, r"(?<!Plain)Text\s*\{")
        self.assertIn("root.stateHelperPath", qml)
        self.assertIn('"read", "--kind"', qml)
        self.assertNotIn("text()", qml)
        self.assertNotIn(".reload()", qml)
        for identifier in ("configFile", "historyFile", "launchStateFile", "launcherFile"):
            view = qml.split(f"id: {identifier}", 1)[1].split("\n  }", 1)[0]
            self.assertIn("preload: false", view)
        self.assertIn("stream.read(byte_limit + 1)", state_helper)

        detail = qml.split("id: detailText", 1)[1].split("\n            }", 1)[0]
        self.assertIn("textFormat: TextEdit.PlainText", detail)

    def test_rate_cache_and_setup_transport_are_bounded(self):
        backend = (REPOSITORY / "omaquickcalc_backend.py").read_text(encoding="utf-8")
        setup = (REPOSITORY / "omaquickcalc_setup.py").read_text(encoding="utf-8")
        self.assertIn("def _read_rate_cache(", backend)
        self.assertNotIn('read_text(encoding="utf-8", errors="replace")[:200_000]', backend)
        self.assertIn("def _run_bounded(", setup)
        self.assertIn("MAX_SETUP_JSON_BYTES", setup)
        self.assertNotIn("capture_output=True", setup)
        self.assertNotIn(".read_text(", setup)

    def test_transform_in_place_contract(self):
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        setup = (REPOSITORY / "omaquickcalc_setup.py").read_text(encoding="utf-8")
        self.assertIn('root.submit("replace-selection")', qml)
        self.assertIn('if (root.transformActive || root.resultKind === "easter-egg") return', qml)
        self.assertIn('"consume", "--token"', qml)
        self.assertIn('return query + " " + operand', qml)
        self.assertIn('return operand + " to " + query.replace', qml)
        self.assertIn('root.transformActive ? "↵ Replace" : "↵ Copy"', qml)
        self.assertIn('else if (root.transformActive) root.submit("replace-selection")', qml)
        self.assertNotIn("Reading selected text", qml)
        self.assertNotIn("No numeric selection found", qml)
        self.assertIn("state.version === 2", qml)
        self.assertIn("capture-and-summon", setup)
        transform_label = qml.split("id: transformOperandLabel", 1)[1].split(
            "\n          }", 1
        )[0]
        self.assertIn("textFormat: Text.PlainText", transform_label)

    def test_valid_result_uses_a_distinct_copyable_second_row(self):
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        self.assertIn("readonly property bool resultRowReserved:", qml)
        self.assertIn("readonly property int resultRowHeight: resultRowReserved", qml)
        self.assertIn("interval: 200", qml)
        self.assertIn("if (Boolean(payload.pending)) root.errorText = \"\"", qml)
        self.assertIn("id: resultRow", qml)
        self.assertIn('root.transformActive ? "↵ Replace" : "↵ Copy"', qml)
        self.assertIn("Math.round(Style.font.heading * 1.5)", qml)
        self.assertIn('onClicked: root.submit("copy-close")', qml)

    def test_idle_capability_examples_reuse_the_result_row(self):
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        self.assertIn("id: capabilityExamplesTimer", qml)
        self.assertIn("interval: 3000", qml)
        self.assertIn("readonly property bool capabilityExamplesVisible:", qml)
        self.assertIn("readonly property bool resultRowReserved: capabilityExamplesVisible", qml)
        self.assertIn("root.scheduleCapabilityExamples()", qml)
        self.assertIn("visible: !root.capabilityExamplesVisible", qml)
        self.assertIn("id: capabilityExampleRow", qml)
        success_body = qml.split("if (payload.ok && payload.result)", 1)[1].split(
            "} else {", 1
        )[0]
        self.assertIn("root.capabilityExamplesReady = false", success_body)
        for example in ("20% off 125", "100 CAD in USD", "1pm pacific", "1000 tax"):
            self.assertIn(f'"{example}"', qml)

        close_body = qml.split("function close()", 1)[1].split("function dismiss()", 1)[0]
        self.assertIn("capabilityExamplesTimer.stop()", close_body)
        self.assertIn("root.capabilityExamplesReady = false", close_body)

    def test_time_format_is_available_in_preferences(self):
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        model = (REPOSITORY / "OmaQuickCalcModel.js").read_text(encoding="utf-8")
        self.assertIn('{ id: "clock-format", label: "Time format"', qml)
        self.assertIn('readonly property var clockFormatChoices: ["12", "24", "auto"]', qml)
        self.assertIn('root.updateSettings({ clockFormat:', qml)
        self.assertIn('clockFormat: "12"', model)

    def test_a_finished_state_read_cannot_fail_the_next_one(self):
        """The exit fallback of one read must not mark the following read unreadable."""
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        process = qml.split("id: stateReadProcess", 1)[1].split("\n  }", 1)[0]
        fallback = process.split("onRunningChanged:", 1)[1]
        self.assertIn("var serial = root.stateReadSerial", fallback)
        self.assertIn("serial === root.stateReadSerial", fallback)
        start = qml.split("function startNextStateRead()", 1)[1].split("\n  }", 1)[0]
        self.assertIn("root.stateReadSerial += 1", start)

    def test_preferences_use_the_tested_model_rules(self):
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        self.assertIn("CalcModel.steppedOpacity(", qml)
        self.assertNotIn("opacityChoices", qml)
        self.assertIn("CalcModel.choicesIncluding(root.currencyChoices", qml)
        self.assertEqual(qml.count("CalcModel.historyForMode("), 2)
        self.assertNotIn("else root.history = []", qml)
        self.assertIn('"ILS", "RUB"', qml)

    def test_automatic_rate_stamp_does_not_announce_saved_preferences(self):
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        self.assertIn(
            "root.updateSettings({ lastExchangeRefreshDate: root.localDateStamp() }, true)", qml)

    def test_preferences_pane_grows_with_its_rows(self):
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        height = qml.split("property int preferencesExtraHeight:", 1)[1].split(
            "readonly property", 1)[0]
        self.assertIn("preferenceItems.length", height)

    def test_tax_locations_match_the_bundled_rate_table(self):
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        model = (REPOSITORY / "OmaQuickCalcModel.js").read_text(encoding="utf-8")
        catalog = json.loads((REPOSITORY / "data/tax_schemes.json").read_text(encoding="utf-8"))
        bundled = {entry["id"] for entry in catalog["jurisdictions"]}
        offered = qml.split("property var taxLocationChoices: [", 1)[1].split("]", 1)[0]
        accepted = model.split("    if ([\n      \"CA-AB\"", 1)[1].split("]", 1)[0]
        self.assertEqual(set(re.findall(r'"([A-Z-]+)"', offered)), bundled)
        self.assertEqual({"CA-AB", *re.findall(r'"([A-Z-]+)"', accepted)}, bundled)

    def test_rows_follow_the_pointer_only_when_it_moves(self):
        """A rebuilt or scrolled row under a resting pointer must not take the selection."""
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        self.assertNotRegex(qml, r"onEntered:[^\n]*SelectedIndex|onEntered:[^\n]*Selected\w*Index")
        self.assertIn("readonly property PointerMoveGate pointerGate: PointerMoveGate {}", qml)
        self.assertEqual(qml.count("if (root.pointerMoved("), 4)
        open_body = qml.split("function open(payloadJson)", 1)[1].split("function close()", 1)[0]
        self.assertIn("root.pointerGate.reset()", open_body)

    def test_translucent_card_tracks_wallpaper_contrast(self):
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        self.assertIn('root.contrastHelperPath', qml)
        self.assertIn('onBackgroundChanged: root.scheduleContrastRefresh()', qml)
        self.assertIn('onFileChanged: root.scheduleContrastRefresh()', qml)
        self.assertIn('readonly property color foreground: contrastForeground', qml)
        self.assertIn('readonly property color accent: readableTextColor(themeAccent)', qml)

    def test_help_and_preferences_are_discoverable_without_a_result(self):
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        self.assertIn('return statusText || (!expression && !transformActive ? "Ctrl+? Help" : "")', qml)
        self.assertIn('event.key === Qt.Key_Comma', qml)
        self.assertIn('event.key === Qt.Key_Question', qml)
        self.assertIn('id: preferencesPane', qml)
        self.assertIn('id: shortcutHelpPane', qml)
        self.assertIn('items.push({ id: "preferences"', qml)
        self.assertNotIn('if (!root.result) return\n    root.historyOpen', qml)
        self.assertIn('else root.moveHistorySelection(root.historyOpen ? 1 : 0)', qml)

    def test_quattro_easter_egg_stays_subtle_and_copyable(self):
        qml = (REPOSITORY / "OmaQuickCalc.qml").read_text(encoding="utf-8")
        self.assertIn('readonly property string easterEggName:', qml)
        self.assertIn('readonly property bool quattroEasterEggActive:', qml)
        self.assertIn('text: root.resultNote || root.rateSummary', qml)
        for motif in (
            'id: quattroMotif', 'id: eulerOrbit', 'id: fibonacciMotif',
            'id: gaussMotif', 'id: ramanujanMotif', 'id: dhhMotif',
        ):
            self.assertIn(motif, qml)
        self.assertIn('!root.settings.reducedMotion', qml)
        self.assertIn('Behavior on height {\n        enabled: !root.settings.reducedMotion', qml)
        self.assertIn('root.resultKind === "easter-egg"', qml)
        self.assertIn('root.queueCopy(evaluatedResult, keepOpen)', qml)
        self.assertIn('Some names calculate too', qml)


if __name__ == "__main__":
    unittest.main()
