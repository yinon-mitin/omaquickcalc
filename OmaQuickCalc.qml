pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "OmaQuickCalcModel.js" as CalcModel

Item {
  id: root

  // Selection follows the pointer only when it really moves: Qt also reports
  // hover for rows that appear or scroll under a resting pointer.
  readonly property PointerMoveGate pointerGate: PointerMoveGate {}
  function pointerMoved(area, mouse) {
    pointerGate.referenceItem = area.Window.contentItem
    return pointerGate.moved(area, mouse)
  }

  // Injected by omarchy-shell when the plugin is loaded.
  property var shell: null
  property var manifest: null

  property bool opened: false
  property string expression: ""
  property string result: ""
  property string rawResult: ""
  property string resultKind: "math"
  property string normalizedExpression: ""
  property string swapExpression: ""
  property bool resultDynamic: false
  property string resultColor: ""
  property var resultFormats: []
  property string resultNote: ""
  property var resultReport: ({})
  property string rateDate: ""
  property string rateSource: ""
  property int rateAgeDays: -1
  property bool rateStale: false
  property string rateStatusOverride: ""
  property string errorText: ""
  property string statusText: ""
  property string pendingAction: ""
  property string activeAction: ""
  property bool capabilityExamplesReady: false

  property var settings: CalcModel.parseSettings("{}")
  property var history: []
  property bool historyOpen: false
  property string historyQuery: ""
  property int selectedHistoryIndex: -1
  property bool detailOpen: false
  property bool actionMenuOpen: false
  property bool helpOpen: false
  property bool preferencesOpen: false
  property int selectedActionIndex: 0
  property int selectedPreferenceIndex: 0
  property var actionItems: []
  property bool clearConfirmOpen: false

  // Launch setup is deliberately separate from calculator preferences. A
  // shortcut is written only after the user selects it and confirms the
  // exact change in the first-run screen.
  property bool launchStateLoaded: false
  property bool launchSetupComplete: false
  property bool setupOpen: false
  property bool setupForced: false
  property string setupPage: "choices"
  property int setupSelectedIndex: 0
  property var setupShortcutOptions: [
    { shortcut: "SUPER + ALT + Q", conflict: false, checked: false, description: "" },
    { shortcut: "SUPER + SHIFT + Q", conflict: false, checked: false, description: "" },
    { shortcut: "SUPER + CTRL + ALT + Q", conflict: false, checked: false, description: "" }
  ]
  property string setupPendingShortcut: ""
  property string setupPendingDescription: ""
  property string setupError: ""
  property string setupStatusOutput: ""
  property string setupApplyOutput: ""
  property bool setupApplyStarted: false
  property bool launcherChecked: false
  property bool launcherReady: false
  property bool launcherPresenceStarted: false

  property bool storageReady: false
  property bool defaultConfigWritten: false
  property bool settingsMigrationWritten: false
  property var stateReadQueue: []
  property string activeStateKind: ""
  property int stateReadSerial: 0
  property string stateReadContent: ""
  property bool configStateWritable: false
  property bool historyStateWritable: false
  property bool launchStateWritable: false
  property bool launcherStateWritable: false
  property bool backendChecked: false
  property bool backendAvailable: false
  property bool backendCheckStarted: false
  property bool qalcChecked: false
  property bool qalcAvailable: false
  property bool pythonChecked: false
  property bool pythonAvailable: false
  property bool pythonCheckStarted: false
  property bool clipboardChecked: false
  property bool clipboardAvailable: false
  property bool clipboardCheckStarted: false
  property bool installRequested: false
  readonly property bool dependencyChecksComplete: qalcChecked && pythonChecked
    && clipboardChecked
  readonly property bool dependenciesAvailable: qalcAvailable && pythonAvailable
    && clipboardAvailable
  readonly property bool dependencyInstallSupported: settings.qalcBinary === "qalc"
  readonly property string missingDependencyPackages: {
    var missing = []
    if (qalcChecked && !qalcAvailable)
      missing.push(settings.qalcBinary === "qalc" ? "libqalculate" : settings.qalcBinary)
    if (pythonChecked && !pythonAvailable) missing.push("python")
    if (clipboardChecked && !clipboardAvailable) missing.push("wl-clipboard")
    return missing.join(", ")
  }
  property bool exchangeRefreshStarted: false
  property bool exchangeRefreshForResult: false
  property bool exchangeRefreshForOpen: false
  property string exchangeRefreshErrorOutput: ""
  property bool copyCloseAfter: false
  property bool copyProcessStarted: false
  property var pasteTarget: null
  property int pasteSerial: 0
  property string pasteOutput: ""
  property bool pasteStdoutFinished: false
  property bool pasteExited: false
  property int pasteExitCode: -1
  property bool transformActive: false
  property string transformToken: ""
  property string transformOperand: ""
  property string transformOriginWindow: ""
  property int transformOriginPid: 0
  property bool transformOriginTerminal: false
  property string transformReadOutput: ""
  property bool transformReadStarted: false
  property bool replaceProcessStarted: false

  // Evaluation state. Processes are allowed to finish while the user types;
  // generations ensure an old result can never replace a newer expression.
  property int evaluationGeneration: 0
  property int activeGeneration: -1
  property string pendingExpression: ""
  property int pendingTimeoutMs: 250
  property string activeExpression: ""
  property string activeOutput: ""
  property string activeErrorOutput: ""
  property int activeExitCode: -1
  property bool activeProcessExited: true
  property bool activeStdoutFinished: true
  property bool activeStderrFinished: true
  property bool rerunPending: false

  readonly property string home: Quickshell.env("HOME")
  readonly property string dataHome: Quickshell.env("XDG_DATA_HOME") || (home + "/.local/share")
  readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (home + "/.config")
  readonly property string dataDir: dataHome + "/omaquickcalc"
  readonly property string configDir: configHome + "/omaquickcalc"
  readonly property string historyPath: dataDir + "/history.json"
  readonly property string configPath: configDir + "/config.json"
  readonly property string launchStatePath: configDir + "/launch.json"
  readonly property string launcherPath: dataHome + "/applications/"
    + pluginId + ".desktop"
  readonly property string pluginDir: decodeURIComponent(
    String(Qt.resolvedUrl(".")).replace(/^file:\/\//, "")
  ).replace(/\/$/, "")
  readonly property string backendPath: pluginDir + "/omaquickcalc_backend.py"
  readonly property string ratesHelperPath: pluginDir + "/omaquickcalc_rates.py"
  readonly property string setupHelperPath: pluginDir + "/omaquickcalc_setup.py"
  readonly property string transformHelperPath: pluginDir + "/omaquickcalc_transform.py"
  readonly property string contrastHelperPath: pluginDir + "/omaquickcalc_contrast.py"
  readonly property string stateHelperPath: pluginDir + "/omaquickcalc_state.py"
  readonly property string pasteHelperPath: pluginDir + "/omaquickcalc_paste.py"

  property string fontFamily: Style.font.menuFamily
  property color background: Commons.Color.menu.background
  property color themeForeground: Commons.Color.menu.text
  property color contrastCandidate: Commons.Color.background
  property color contrastForeground: themeForeground
  property color sampledSurface: background
  property real easterEggProgress: 0
  readonly property color foreground: contrastForeground
  property color border: Commons.Color.menu.border
  property color scrim: Commons.Color.menu.scrim
  property color themeAccent: Commons.Color.accent
  property color themeUrgent: Commons.Color.urgent
  readonly property color accent: readableTextColor(themeAccent)
  readonly property color urgent: readableTextColor(themeUrgent)
  readonly property color cardBackground: Util.alpha(background, settings.backgroundOpacity)
  property var borderSpec: Border.surfaceSpec("menu", "border", border, Math.max(1, Style.space(2)))
  readonly property int cornerRadius: Style.cornerRadius
  readonly property int contentMargin: Style.space(18)
  readonly property int rowContentHeight: Math.max(Style.space(36), Style.font.heading + Style.space(8))
  readonly property var capabilityExamples: [
    "20% off 125", "100 CAD in USD", "1pm pacific", "1000 tax"
  ]
  readonly property bool capabilityExamplesVisible: capabilityExamplesReady
    && opened && backendAvailable && !setupOpen && !transformActive
    && result.length === 0 && errorText.length === 0
    && !historyOpen && !detailOpen && !actionMenuOpen && !helpOpen && !preferencesOpen
  readonly property bool resultRowReserved: capabilityExamplesVisible
    || expression.trim().length > 0
    || (transformActive && transformOperand.trim().length > 0)
  readonly property int resultRowHeight: resultRowReserved ? Style.space(68) : 0
  readonly property int baseCardHeight: rowContentHeight + resultRowHeight + contentMargin * 2
  readonly property var displayHistory: CalcModel.filterHistory(history, historyQuery)
  readonly property int visibleHistoryRows: Math.min(5, displayHistory.length)
  readonly property int historyExtraHeight: historyOpen
    ? Style.space(54) + Math.max(1, visibleHistoryRows) * Style.space(42) + Style.space(26)
    : 0
  readonly property int detailExtraHeight: detailOpen ? Style.space(194) : 0
  readonly property bool taxReportAvailable: resultKind === "tax"
    && resultReport && resultReport.sections
    && resultReport.sections.length > 0
  readonly property bool taxReportReserved: (resultKind === "tax"
    || /\s(?:sales\s+)?tax(?:\s+(?:in\s+.+|at\s+\d+(?:[.,]\d+)?\s*%))?$/i
      .test(calculationExpression())) && !historyOpen && !detailOpen
    && !actionMenuOpen && !helpOpen && !preferencesOpen
  readonly property bool taxReportVisible: taxReportAvailable && !historyOpen && !detailOpen
    && !actionMenuOpen && !helpOpen && !preferencesOpen
  readonly property int taxReportExtraHeight: taxReportReserved ? Style.space(210) : 0
  readonly property int actionExtraHeight: actionMenuOpen
    ? Style.space(14) + Math.min(7, Math.max(1, actionItems.length)) * Style.space(42) + Style.space(26)
    : 0
  readonly property int helpExtraHeight: helpOpen ? Style.space(330) : 0
  // Title and help line, then one 40px row and 2px gap per preference.
  readonly property int preferencesExtraHeight: preferencesOpen
    ? Style.space(80) + preferenceItems.length * Style.space(42) : 0
  readonly property int cardWidth: Math.min(Style.space(720), panel.width - Style.gapsOut * 2)
  readonly property int cardHeight: setupOpen ? Style.space(380) : baseCardHeight
    + Math.max(historyExtraHeight, detailExtraHeight, actionExtraHeight,
      helpExtraHeight, preferencesExtraHeight, taxReportExtraHeight)
  readonly property string pluginId: (manifest && manifest.id)
    || "io.github.camerontucker.omaquickcalc"
  readonly property string pluginVersion: (manifest && manifest.version) || "0"
  property int contrastGeneration: 0
  property int activeContrastGeneration: -1
  property string contrastOutput: ""
  readonly property var preferenceItems: [
    { id: "tax-location", label: "Tax location", value: taxLocationLabel },
    { id: "to-currency", label: "Default target currency",
      value: settings.defaultToCurrency === "ILS" ? "NIS (ILS)" : settings.defaultToCurrency },
    { id: "from-currency", label: "Default source currency",
      value: settings.defaultFromCurrency === "ILS" ? "NIS (ILS)" : settings.defaultFromCurrency },
    { id: "opacity", label: "Card opacity",
      value: Math.round(settings.backgroundOpacity * 100) + "%" },
    { id: "history", label: "History", value: settings.historyMode === "persistent"
      ? "Persistent" : (settings.historyMode === "session" ? "This session" : "Off") },
    { id: "motion", label: "Motion", value: settings.reducedMotion ? "Reduced" : "Full" },
    { id: "clock-format", label: "Time format", value: settings.clockFormat === "12"
      ? "12-hour" : (settings.clockFormat === "24" ? "24-hour" : "System") },
    { id: "tax-custom-rate",
      label: settings.taxLocation === "custom"
        ? "Custom tax rate" : "Custom tax rate (used with Custom location)",
      value: Number(settings.taxCustomRate).toFixed(2).replace(/\.00$/, "") + "%" }
  ]
  readonly property var shortcutItems: [
    { keys: "Enter", label: transformActive ? "Replace selected text" : "Copy result and close" },
    { keys: "Ctrl+Enter", label: "Copy result and stay" },
    { keys: "Shift+Enter", label: transformActive ? "Replace selected text" : "Copy question and answer" },
    { keys: "Tab", label: "Use the answer as new input" },
    { keys: "Alt+Enter", label: "Show calculation details" },
    { keys: "Ctrl+H", label: "Search calculation history" },
    { keys: "Ctrl+K", label: "Open actions" },
    { keys: "Ctrl+,", label: "Open preferences" },
    { keys: "Esc", label: "Close the current surface" }
  ]
  readonly property var historyChoices: ["persistent", "session", "disabled"]
  readonly property var clockFormatChoices: ["12", "24", "auto"]
  readonly property var currencyChoices: [
    "USD", "CAD", "EUR", "GBP", "JPY", "AUD", "NZD", "CHF", "CNY", "INR", "ILS", "RUB"
  ]
  readonly property var taxLocationChoices: [
    "auto", "custom", "CA-AB", "CA-BC", "CA-MB", "CA-NB", "CA-NL", "CA-NS", "CA-NT",
    "CA-NU", "CA-ON", "CA-PE", "CA-QC", "CA-SK", "CA-YT", "AU", "NZ", "GB",
    "DE", "FR", "IT", "ES", "PL", "NL", "IN", "CN", "JP", "MX", "SG", "ZA",
    "SA", "AE", "IL"
  ]
  readonly property var taxLocationLabels: ({
    "CA-AB": "Alberta", "CA-BC": "British Columbia", "CA-MB": "Manitoba",
    "CA-NB": "New Brunswick", "CA-NL": "Newfoundland & Labrador",
    "CA-NS": "Nova Scotia", "CA-NT": "Northwest Territories", "CA-NU": "Nunavut",
    "CA-ON": "Ontario", "CA-PE": "Prince Edward Island", "CA-QC": "Quebec",
    "CA-SK": "Saskatchewan", "CA-YT": "Yukon", "AU": "Australia",
    "NZ": "New Zealand", "GB": "United Kingdom", "DE": "Germany", "FR": "France",
    "IT": "Italy", "ES": "Spain", "PL": "Poland", "NL": "Netherlands", "IN": "India",
    "CN": "China", "JP": "Japan", "MX": "Mexico", "SG": "Singapore",
    "ZA": "South Africa", "SA": "Saudi Arabia", "AE": "United Arab Emirates",
    "IL": "Israel"
  })
  readonly property string taxLocationLabel: settings.taxLocation === "auto"
    ? (resultReport && resultReport.locationName
      ? "Auto · " + String(resultReport.locationName) : "Auto")
    : (settings.taxLocation === "custom" ? "Custom combined rate"
      : String(taxLocationLabels[settings.taxLocation] || settings.taxLocation))
  readonly property var setupItems: {
    if (setupPage === "dependencies") return [
      {
        id: "install-dependencies",
        label: "Install calculator engine",
        detail: "Missing: " + (missingDependencyPackages || "required packages")
          + " · opens a terminal",
        enabled: dependencyInstallSupported
      },
      {
        id: "close",
        label: "Not now",
        detail: "Close OmaQuickCalc without installing anything",
        enabled: true
      }
    ]
    if (setupPage === "dependency-error") return [
      {
        id: "retry-dependencies",
        label: "Check again",
        detail: "Retry after fixing the configured calculator path",
        enabled: true
      },
      { id: "close", label: "Close", detail: "Keep your current configuration", enabled: true }
    ]
    if (setupPage === "choices") return [
      {
        id: "replace",
        label: "Replace Omacalc shortcut",
        detail: "Super + Ctrl + Q · enables selection transforms",
        enabled: true
      },
      {
        id: "alternate",
        label: "Choose another shortcut",
        detail: "Pick a shortcut for launch and selection transforms",
        enabled: true
      },
      {
        id: "skip",
        label: "Skip shortcut setup",
        detail: launcherReady ? "Launch from Super + Space anytime"
          : "Continue without changing a shortcut",
        enabled: true
      }
    ]
    if (setupPage === "alternatives") {
      var alternatives = []
      for (var optionIndex = 0; optionIndex < setupShortcutOptions.length; optionIndex += 1) {
        var option = setupShortcutOptions[optionIndex]
        alternatives.push({
          id: "shortcut",
          shortcut: option.shortcut,
          label: root.prettyShortcut(option.shortcut),
          detail: !option.checked ? "Checking existing bindings…"
            : (option.inspectionFailed ? "Couldn’t inspect this shortcut"
              : (option.conflict ? "Currently: " + option.description : "Available")),
          description: option.description,
          checked: option.checked,
          enabled: true
        })
      }
      return alternatives
    }
    if (setupPage === "confirm") return [
      {
        id: "apply",
        label: "Use " + root.prettyShortcut(setupPendingShortcut),
        detail: setupPendingDescription
          ? "Replace “" + setupPendingDescription + "”"
          : "Add this OmaQuickCalc shortcut",
        enabled: true
      },
      { id: "back", label: "Go back", detail: "Make no changes", enabled: true }
    ]
    if (setupPage === "error") return [
      { id: "retry", label: "Try again", detail: setupError, enabled: true },
      { id: "back", label: "Go back", detail: "Make no changes", enabled: true }
    ]
    return []
  }
  readonly property string setupTitle: {
    if (setupPage === "checking-dependencies") return "Getting OmaQuickCalc ready"
    if (setupPage === "dependencies") return "Install calculator engine"
    if (setupPage === "installing-dependencies") return "Installing calculator engine…"
    if (setupPage === "dependency-error") return "Calculator engine unavailable"
    if (setupPage === "alternatives") return "Choose a shortcut"
    if (setupPage === "confirm") return "Confirm shortcut change"
    if (setupPage === "applying") return "Applying shortcut…"
    if (setupPage === "error") return "Shortcut wasn’t changed"
    return "How should OmaQuickCalc launch?"
  }
  readonly property string setupDescription: {
    if (setupPage === "checking-dependencies")
      return "Checking the local tools used for calculations and copying results."
    if (setupPage === "dependencies") {
      if (!dependencyInstallSupported)
        return "The custom calculator path is unavailable. Update qalcBinary in " + configPath + "."
      return "Qalculate powers math, conversions, currencies, and time zones. Installation uses Omarchy and may ask for your password in a terminal."
    }
    if (setupPage === "installing-dependencies")
      return "OmaQuickCalc will hide while a centered terminal installs the required packages, then return here automatically."
    if (setupPage === "dependency-error") return setupError
    if (setupPage === "alternatives")
      return "We check whether each shortcut is already in use before you confirm it."
    if (setupPage === "confirm")
      return "This changes only the shortcut you confirm. Your other keyboard shortcuts stay untouched."
    if (setupPage === "applying")
      return "Checking that the shortcut works. If it fails, your current shortcuts will be restored."
    if (setupPage === "error") return "Your existing shortcuts are unchanged."
    if (!launcherChecked) return "Preparing the Super + Space launcher entry. A shortcut is optional."
    if (launcherReady)
      return "A launcher entry is ready in Super + Space. A keyboard shortcut is optional."
    return "An existing unowned launcher entry was left untouched. A shortcut is optional."
  }
  readonly property string displayResult: CalcModel.singleLine(result)
  readonly property string easterEggName: resultKind === "easter-egg"
    ? normalizedExpression.toLowerCase() : ""
  readonly property bool easterEggActive: easterEggName.length > 0
  readonly property bool quattroEasterEggActive: easterEggName === "quattro"
  readonly property string rateSummary: {
    if (resultKind !== "currency" || !rateDate) return ""
    if (rateStatusOverride) return rateStatusOverride
    if (rateStale) return (rateSource || "Rates") + " · " + rateDate + " · " + String(rateAgeDays) + "d old"
    return (rateSource || "Rates") + " · " + rateDate
  }
  readonly property bool statusIsError: errorText.length > 0
  readonly property string visibleStatus: {
    if (!backendChecked) return "Checking calculator…"
    if (!backendAvailable) {
      if (installRequested) return "Installing… authenticate in the terminal"
      if (settings.qalcBinary !== "qalc" && qalcChecked && !qalcAvailable)
        return "Calculator engine unavailable"
      if (pythonChecked && !pythonAvailable) return "Enter to install Python"
      return "Enter to install calculator support"
    }
    if (errorText) return resultRowReserved ? "" : CalcModel.singleLine(errorText)
    if (clipboardChecked && !clipboardAvailable) return "Enter to install clipboard support"
    if (resultRowReserved && statusText === "Calculating…") return ""
    return statusText || (!expression && !transformActive ? "Ctrl+? Help" : "")
  }

  onExpressionChanged: {
    if (root.opened && !root.setupOpen) {
      root.scheduleEvaluation()
      root.scheduleCapabilityExamples()
    }
  }

  onSettingsChanged: {
    if (root.settings.reducedMotion) {
      easterEggAnimation.stop()
      root.easterEggProgress = 0
    }
  }

  onBackgroundChanged: root.scheduleContrastRefresh()
  onThemeForegroundChanged: root.scheduleContrastRefresh()
  onContrastCandidateChanged: root.scheduleContrastRefresh()
  onScrimChanged: root.scheduleContrastRefresh()
  onCardBackgroundChanged: root.scheduleContrastRefresh()
  onCardWidthChanged: root.scheduleContrastRefresh()
  onCardHeightChanged: root.scheduleContrastRefresh()
  onEasterEggActiveChanged: {
    easterEggAnimation.stop()
    root.easterEggProgress = 0
    if (root.easterEggActive && !root.settings.reducedMotion)
      easterEggAnimation.restart()
  }

  function colorHex(value) {
    function channel(number) {
      var encoded = Math.round(Math.max(0, Math.min(1, number)) * 255).toString(16)
      return encoded.length < 2 ? "0" + encoded : encoded
    }
    return "#" + channel(value.r) + channel(value.g) + channel(value.b)
  }

  function colorLuminance(value) {
    function linear(channel) {
      return channel <= 0.03928 ? channel / 12.92
        : Math.pow((channel + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear(value.r) + 0.7152 * linear(value.g)
      + 0.0722 * linear(value.b)
  }

  function colorContrast(first, second) {
    var firstLuminance = root.colorLuminance(first)
    var secondLuminance = root.colorLuminance(second)
    var high = Math.max(firstLuminance, secondLuminance)
    var low = Math.min(firstLuminance, secondLuminance)
    return (high + 0.05) / (low + 0.05)
  }

  function bestForeground(surface) {
    return root.colorContrast(root.themeForeground, surface)
      >= root.colorContrast(root.contrastCandidate, surface)
      ? root.themeForeground : root.contrastCandidate
  }

  function readableTextColor(candidate) {
    return root.colorContrast(candidate, root.sampledSurface) >= 4.5
      ? candidate : root.foreground
  }

  function scheduleContrastRefresh() {
    // Give the UI an immediate palette-based answer while the wallpaper crop
    // is sampled asynchronously. A missing ImageMagick simply keeps this safe
    // fallback, matching Omarchy's transparent-bar behavior.
    root.sampledSurface = root.background
    root.contrastForeground = root.bestForeground(root.background)
    root.contrastGeneration += 1
    if (root.opened) contrastRefreshTimer.restart()
  }

  function startContrastRefresh() {
    if (!root.opened || contrastProcess.running || panel.width < 1 || panel.height < 1)
      return
    root.activeContrastGeneration = root.contrastGeneration
    root.contrastOutput = ""
    var cardX = Math.max(0, Math.round((panel.width - root.cardWidth) / 2))
    var cardY = Math.max(Style.gapsOut,
      Math.round((panel.height - root.cardHeight) * 0.24))
    contrastProcess.command = [
      "python3", root.contrastHelperPath,
      "--screen-width", String(Math.round(panel.width)),
      "--screen-height", String(Math.round(panel.height)),
      "--x", String(cardX), "--y", String(cardY),
      "--width", String(Math.round(root.cardWidth)),
      "--height", String(Math.round(root.cardHeight)),
      "--scrim", root.colorHex(root.scrim),
      "--scrim-opacity", String(root.scrim.a),
      "--card", root.colorHex(root.background),
      "--card-opacity", String(root.settings.backgroundOpacity),
      "--light", root.colorHex(root.themeForeground),
      "--dark", root.colorHex(root.contrastCandidate)
    ]
    contrastProcess.running = true
  }

  function finishContrastRefresh(exitCode) {
    var finishedGeneration = root.activeContrastGeneration
    if (exitCode === 0 && root.activeContrastGeneration === root.contrastGeneration) {
      var match = root.contrastOutput.trim().match(/^(#[0-9A-Fa-f]{6}) (#[0-9A-Fa-f]{6})$/)
      if (match) {
        root.contrastForeground = match[1]
        root.sampledSurface = match[2]
      }
    }
    root.activeContrastGeneration = -1
    if (root.opened && root.contrastGeneration !== finishedGeneration)
      contrastRefreshTimer.restart()
  }

  function open(payloadJson) {
    var payload = ({})
    try { payload = JSON.parse(payloadJson || "{}") } catch (error) { payload = ({}) }

    if (payload.fontFamily) root.fontFamily = String(payload.fontFamily)
    root.opened = true
    root.pointerGate.reset()
    root.exchangeRefreshStarted = false
    Qt.callLater(function() { root.scheduleContrastRefresh() })
    root.setupForced = Boolean(payload.setup)
    root.historyOpen = false
    root.historyQuery = ""
    root.detailOpen = false
    root.actionMenuOpen = false
    root.helpOpen = false
    root.preferencesOpen = false
    root.clearConfirmOpen = false
    root.pendingAction = ""
    root.transformActive = false
    root.transformToken = String(payload.transformToken || "")
    root.transformOperand = ""
    root.transformOriginWindow = ""
    root.transformOriginPid = 0
    root.transformOriginTerminal = false
    root.expression = payload.expression ? String(payload.expression) : ""
    root.result = ""
    root.clearResultMetadata()
    root.errorText = ""
    // Shortcut selection capture completes after the palette appears. Keep
    // that probe silent so a no-selection launch feels like a normal launch.
    root.statusText = ""

    if (root.transformToken) root.startTransformRead()

    if (!root.backendChecked || !root.backendAvailable) root.startBackendCheck()
    else root.maybeRefreshExchangeRates()
    if (root.setupForced) root.beginLaunchSetup()
    else if (root.launchStateLoaded) {
      if (!root.launchSetupComplete) root.beginLaunchSetup()
      else root.focusCalculator()
    }
  }

  function close() {
    expressionInput.cancelPaste()
    historySearchInput.cancelPaste()
    if (root.opened && root.settings.saveOnClose && root.result)
      root.addCurrentToHistory()
    root.opened = false
    root.historyOpen = false
    root.historyQuery = ""
    root.detailOpen = false
    root.actionMenuOpen = false
    root.helpOpen = false
    root.preferencesOpen = false
    root.clearConfirmOpen = false
    root.setupOpen = false
    root.setupForced = false
    root.pendingAction = ""
    root.transformActive = false
    root.transformToken = ""
    root.transformOperand = ""
    root.transformOriginWindow = ""
    root.transformOriginPid = 0
    root.transformOriginTerminal = false
    root.installRequested = false
    capabilityExamplesTimer.stop()
    root.capabilityExamplesReady = false
    evaluationTimer.stop()
    root.evaluationGeneration += 1
    root.pendingExpression = ""
    root.expression = ""
    root.result = ""
    root.clearResultMetadata()
    root.errorText = ""
    root.statusText = ""
  }

  function dismiss() {
    root.close()
    if (root.shell && typeof root.shell.hide === "function")
      root.shell.hide(root.pluginId)
  }

  function toggle() {
    if (root.opened) root.dismiss()
    else root.open("{}")
  }

  function prettyShortcut(shortcut) {
    return String(shortcut || "")
      .replace(/SUPER/g, "Super")
      .replace(/CTRL/g, "Ctrl")
      .replace(/ALT/g, "Alt")
      .replace(/SHIFT/g, "Shift")
  }

  function launcherContents() {
    return "[Desktop Entry]\n"
      + "Type=Application\n"
      + "Name=OmaQuickCalc\n"
      + "GenericName=Calculator\n"
      + "Comment=Summon a fast calculation palette\n"
      + "Exec=omarchy-shell shell summon " + root.pluginId + " {}\n"
      + "Icon=accessories-calculator\n"
      + "Terminal=false\n"
      + "Categories=Utility;Calculator;\n"
      + "Keywords=calculator;calc;math;currency;units;timezone;color;\n"
      + "StartupNotify=false\n"
      + "Actions=Setup;\n"
      + "X-OmaQuickCalc-Managed=true\n"
      + "X-OmaQuickCalc-Version=" + root.pluginVersion + "\n\n"
      + "[Desktop Action Setup]\n"
      + "Name=Configure launch shortcut\n"
      + "Exec=omarchy-shell shell summon " + root.pluginId + " {\"setup\":true}\n"
  }

  function requestStateRead(kind, path) {
    var next = []
    for (var index = 0; index < root.stateReadQueue.length; index += 1) {
      if (root.stateReadQueue[index].kind !== kind) next.push(root.stateReadQueue[index])
    }
    next.push({ kind: String(kind), path: String(path) })
    root.stateReadQueue = next
    root.startNextStateRead()
  }

  function startNextStateRead() {
    if (stateReadProcess.running || root.activeStateKind || root.stateReadQueue.length === 0)
      return
    var request = root.stateReadQueue[0]
    root.stateReadQueue = root.stateReadQueue.slice(1)
    root.activeStateKind = request.kind
    root.stateReadSerial += 1
    root.stateReadContent = ""
    stateReadProcess.command = [
      "python3", root.stateHelperPath, "read", "--kind", request.kind,
      "--path", request.path
    ]
    stateReadProcess.running = true
  }

  function finishStateRead(exitCode, raw) {
    var kind = root.activeStateKind
    if (!kind) return
    root.activeStateKind = ""
    var missing = exitCode === 10
    var readable = exitCode === 0 || missing
    var value = exitCode === 0 ? String(raw || "") : ""
    root.stateReadContent = ""

    if (kind === "config") {
      root.configStateWritable = readable
      root.loadSettings(value, readable)
    } else if (kind === "history") {
      root.historyStateWritable = readable
      root.loadHistory(exitCode === 0 ? value : "[]")
    } else if (kind === "launch") {
      root.launchStateWritable = readable
      root.loadLaunchState(exitCode === 0 ? value : "{}")
    } else if (kind === "launcher") {
      root.launcherStateWritable = readable
      if (readable) root.ensureLauncher(value)
      else {
        root.launcherChecked = true
        root.launcherReady = false
      }
    }

    if (!readable && root.opened)
      root.statusText = "Local " + kind + " state is too large or invalid"
    Qt.callLater(function() { root.startNextStateRead() })
  }

  function requestCoreStateReads() {
    root.requestStateRead("config", root.configPath)
    root.requestStateRead("launch", root.launchStatePath)
  }

  function ensureLauncher(raw) {
    var current = String(raw || "")
    root.launcherChecked = true
    if (current && current.indexOf("X-OmaQuickCalc-Managed=true") < 0) {
      root.launcherReady = false
      return
    }
    var expected = root.launcherContents()
    if (current !== expected) launcherFile.setText(expected)
    root.launcherReady = true
  }

  function focusCalculator() {
    root.setupOpen = false
    root.scheduleCapabilityExamples()
    Qt.callLater(function() {
      expressionInput.forceActiveFocus()
      expressionInput.selectAll()
    })
  }

  function startTransformRead() {
    if (!root.transformToken || selectionRead.running) return
    root.transformReadOutput = ""
    root.transformReadStarted = true
    selectionRead.command = [
      "python3", root.transformHelperPath, "consume", "--token", root.transformToken
    ]
    selectionRead.running = true
  }

  function finishTransformRead(exitCode) {
    if (!root.transformReadStarted) return
    root.transformReadStarted = false
    root.transformToken = ""
    var payload = ({})
    try { payload = JSON.parse(root.transformReadOutput || "{}") } catch (error) { payload = ({}) }
    root.transformReadOutput = ""
    if (!root.opened) return
    if (exitCode !== 0 || !payload.selection || !payload.windowAddress || !payload.windowPid) {
      root.statusText = ""
      return
    }
    root.transformActive = true
    root.transformOperand = String(payload.selection)
    root.transformOriginWindow = String(payload.windowAddress)
    root.transformOriginPid = Number(payload.windowPid)
    root.transformOriginTerminal = Boolean(payload.terminal)
    root.statusText = ""
    root.scheduleEvaluation()
    root.focusCalculator()
  }

  function calculationExpression() {
    var query = root.expression.trim()
    var operand = root.transformOperand.trim()
    if (!root.transformActive || !operand) return query
    if (!query) return operand
    if (/^[+-]?\d+(?:\.\d+)?%\s+off$/i.test(query)) return query + " " + operand
    if (/^[+-]?\d+(?:\.\d+)?%\s+tip$/i.test(query)) return query + " on " + operand
    if (/^in\s+/i.test(query)) return operand + " to " + query.replace(/^in\s+/i, "")
    return operand + " " + query
  }

  function scheduleCapabilityExamples() {
    capabilityExamplesTimer.stop()
    if (!root.opened || root.setupOpen || root.transformActive) {
      root.capabilityExamplesReady = false
      return
    }
    if (root.expression.trim().length === 0) {
      root.capabilityExamplesReady = false
      capabilityExamplesTimer.restart()
    }
  }

  function beginShortcutSetup() {
    root.setupOpen = true
    root.setupPage = "choices"
    root.setupSelectedIndex = 0
    root.setupPendingShortcut = ""
    root.setupPendingDescription = ""
    root.setupError = ""
    if (!shortcutStatus.running) {
      root.setupStatusOutput = ""
      shortcutStatus.command = [
        "python3", root.setupHelperPath, "shortcut-status",
        "SUPER + CTRL + Q", "SUPER + ALT + Q", "SUPER + SHIFT + Q",
        "SUPER + CTRL + ALT + Q"
      ]
      shortcutStatus.running = true
    }
    Qt.callLater(function() { setupPane.forceActiveFocus() })
  }

  function showDependencySetup() {
    root.setupOpen = true
    root.setupPage = !root.dependencyChecksComplete ? "checking-dependencies"
      : (root.installRequested ? "installing-dependencies" : "dependencies")
    root.setupSelectedIndex = 0
    root.setupError = ""
    Qt.callLater(function() { setupPane.forceActiveFocus() })
  }

  function beginLaunchSetup() {
    if (!root.dependencyChecksComplete || !root.dependenciesAvailable) {
      root.showDependencySetup()
      return
    }
    root.beginShortcutSetup()
  }

  function continueAfterDependencies() {
    if (root.setupForced || !root.launchSetupComplete) root.beginShortcutSetup()
    else root.focusCalculator()
  }

  function loadLaunchState(raw) {
    var state = ({})
    try { state = JSON.parse(String(raw || "{}")) } catch (error) { state = ({}) }
    root.launchSetupComplete = state.version === 2 && Boolean(state.complete)
    root.launchStateLoaded = true
    if (!root.opened) return
    if (root.setupForced || !root.launchSetupComplete) {
      if (!root.setupOpen) root.beginLaunchSetup()
    } else root.focusCalculator()
  }

  function saveLaunchState(choice, shortcut) {
    var state = {
      version: 2,
      complete: true,
      choice: String(choice || "skip"),
      shortcut: String(shortcut || "")
    }
    if (root.launchStateWritable)
      launchStateFile.setText(JSON.stringify(state, null, 2) + "\n")
    root.launchSetupComplete = true
  }

  function finishLaunchSetup(choice, shortcut) {
    root.saveLaunchState(choice, shortcut)
    root.setupForced = false
    root.focusCalculator()
  }

  function finishShortcutStatus(exitCode) {
    var payload = ({})
    try { payload = JSON.parse(root.normalizeOutput(root.setupStatusOutput) || "{}") }
    catch (error) { payload = ({}) }
    if (exitCode !== 0 || !payload.ok || !Array.isArray(payload.shortcuts)) {
      var unchecked = []
      for (var failedIndex = 0; failedIndex < root.setupShortcutOptions.length; failedIndex += 1) {
        unchecked.push({
          shortcut: root.setupShortcutOptions[failedIndex].shortcut,
          conflict: true,
          checked: true,
          inspectionFailed: true,
          description: "Existing binding status unknown"
        })
      }
      root.setupShortcutOptions = unchecked
      return
    }
    var alternatives = []
    for (var index = 0; index < payload.shortcuts.length; index += 1) {
      var status = payload.shortcuts[index]
      if (status.shortcut === "SUPER + CTRL + Q") continue
      alternatives.push({
        shortcut: String(status.shortcut),
        conflict: Boolean(status.conflict),
        checked: true,
        inspectionFailed: false,
        description: String(status.description || "")
      })
    }
    if (alternatives.length > 0) root.setupShortcutOptions = alternatives
  }

  function chooseSetupItem(index) {
    if (index < 0 || index >= root.setupItems.length) return
    var item = root.setupItems[index]
    if (item.enabled === false || root.setupPage === "applying") return

    if (root.setupPage === "dependencies") {
      if (item.id === "install-dependencies") root.requestDependencyInstall()
      else if (item.id === "close") root.dismiss()
      return
    }

    if (root.setupPage === "dependency-error") {
      if (item.id === "retry-dependencies") {
        root.setupPage = "checking-dependencies"
        root.startBackendCheck()
      } else if (item.id === "close") root.dismiss()
      return
    }

    if (root.setupPage === "choices") {
      if (item.id === "replace") {
        root.setupPendingShortcut = "SUPER + CTRL + Q"
        root.setupPendingDescription = "Calculator (Omacalc)"
        root.setupPage = "confirm"
      } else if (item.id === "alternate") {
        root.setupPage = "alternatives"
      } else if (item.id === "skip") {
        root.finishLaunchSetup("skip", "")
        return
      }
      root.setupSelectedIndex = 0
      return
    }

    if (root.setupPage === "alternatives") {
      root.setupPendingShortcut = String(item.shortcut)
      root.setupPendingDescription = String(item.description || "")
      root.setupPage = "confirm"
      root.setupSelectedIndex = 0
      return
    }

    if (item.id === "back") {
      root.setupPage = "choices"
      root.setupSelectedIndex = 0
      return
    }
    if (item.id === "apply" || item.id === "retry") root.applySetupShortcut()
  }

  function applySetupShortcut() {
    if (!root.setupPendingShortcut || setupApply.running) return
    root.setupPage = "applying"
    root.setupSelectedIndex = 0
    root.setupError = ""
    root.setupApplyOutput = ""
    root.setupApplyStarted = true
    setupApply.command = [
      "python3", root.setupHelperPath, "apply-shortcut", root.setupPendingShortcut,
      "--plugin-id", root.pluginId
    ]
    setupApply.running = true
  }

  function finishSetupApply(exitCode) {
    if (!root.setupApplyStarted) return
    root.setupApplyStarted = false
    var payload = ({})
    try { payload = JSON.parse(root.normalizeOutput(root.setupApplyOutput) || "{}") }
    catch (error) { payload = ({}) }
    if (exitCode === 0 && payload.ok) {
      root.finishLaunchSetup("shortcut", root.setupPendingShortcut)
      return
    }
    root.setupError = String(payload.error || "Could not apply this shortcut")
    root.setupPage = "error"
    root.setupSelectedIndex = 0
    Qt.callLater(function() { setupPane.forceActiveFocus() })
  }

  function moveSetupSelection(delta) {
    if (root.setupItems.length === 0) return
    root.setupSelectedIndex = Math.max(0, Math.min(root.setupItems.length - 1,
      root.setupSelectedIndex + delta))
  }

  function setupBack() {
    if (root.setupPage === "alternatives" || root.setupPage === "confirm"
        || root.setupPage === "error") {
      root.setupPage = "choices"
      root.setupSelectedIndex = 0
    } else root.dismiss()
  }

  function handleSetupKey(event) {
    if (event.key === Qt.Key_Escape) {
      root.setupBack()
      return true
    }
    if (event.key === Qt.Key_Up) {
      root.moveSetupSelection(-1)
      return true
    }
    if (event.key === Qt.Key_Down) {
      root.moveSetupSelection(1)
      return true
    }
    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      root.chooseSetupItem(root.setupSelectedIndex)
      return true
    }
    return false
  }

  function normalizeOutput(raw) {
    return String(raw || "")
      .replace(/\x1b\[[0-9;]*m/g, "")
      .replace(/\r\n/g, "\n")
      .trim()
  }

  function clearResultMetadata() {
    root.rawResult = ""
    root.resultKind = "math"
    root.normalizedExpression = ""
    root.swapExpression = ""
    root.resultDynamic = false
    root.resultColor = ""
    root.resultFormats = []
    root.resultNote = ""
    root.resultReport = ({})
    root.rateDate = ""
    root.rateSource = ""
    root.rateAgeDays = -1
    root.rateStale = false
    root.rateStatusOverride = ""
    root.actionItems = []
  }

  function loadSettings(raw, allowWrites) {
    var rawText = String(raw || "").trim()
    var writable = allowWrites !== false
    var oldBinary = root.settings.qalcBinary
    var previousHistoryMode = root.settings.historyMode
    root.settings = CalcModel.parseSettings(raw)
    root.pendingTimeoutMs = root.settings.previewTimeoutMs

    if (writable && !rawText && root.storageReady && !root.defaultConfigWritten) {
      root.defaultConfigWritten = true
      configFile.setText(JSON.stringify(root.settings, null, 2) + "\n")
    } else if (writable && rawText && root.storageReady && !root.settingsMigrationWritten) {
      var parsed = ({})
      try { parsed = JSON.parse(rawText) } catch (error) { parsed = ({}) }
      if (parsed.version !== root.settings.version
          || parsed.backgroundOpacity === undefined
          || parsed.historyRetentionDays === undefined
          || parsed.remPx === undefined
          || parsed.workdayHours === undefined
          || parsed.precision === undefined
          || parsed.clockFormat === undefined
          || parsed.defaultFromCurrency === undefined
          || parsed.defaultToCurrency === undefined
          || parsed.taxLocation === undefined
          || parsed.taxCustomRate === undefined
          || parsed.lastExchangeRefreshDate === undefined
          || parsed.rateStaleDays === undefined
          || parsed.reducedMotion === undefined) {
        root.settingsMigrationWritten = true
        configFile.setText(JSON.stringify(root.settings, null, 2) + "\n")
      }
    }

    if (root.settings.historyMode === "persistent")
      root.requestStateRead("history", root.historyPath)
    else root.history = CalcModel.historyForMode(previousHistoryMode,
      root.settings.historyMode, root.history)

    if (oldBinary !== root.settings.qalcBinary || !root.backendChecked)
      root.startBackendCheck()
  }

  // `quiet` is for bookkeeping the user did not ask for.
  function updateSettings(changes, quiet) {
    var previousHistoryMode = root.settings.historyMode
    root.settings = CalcModel.patchSettings(root.settings, changes)
    root.pendingTimeoutMs = root.settings.previewTimeoutMs
    if (root.storageReady && root.configStateWritable)
      configFile.setText(JSON.stringify(root.settings, null, 2) + "\n")

    if (previousHistoryMode !== root.settings.historyMode) {
      if (root.settings.historyMode === "persistent")
        root.requestStateRead("history", root.historyPath)
      else root.history = CalcModel.historyForMode(previousHistoryMode,
        root.settings.historyMode, root.history)
    }
    if (quiet) return
    if (root.expression.trim()) root.scheduleEvaluation()
    root.statusText = root.configStateWritable
      ? "Preferences saved" : "Configuration file is too large or invalid"
  }

  function adjustPreference(delta) {
    if (!root.preferencesOpen || delta === 0) return
    var item = root.preferenceItems[root.selectedPreferenceIndex]
    if (!item) return
    if (item.id === "opacity") {
      root.updateSettings({ backgroundOpacity:
        CalcModel.steppedOpacity(root.settings.backgroundOpacity, delta) })
    } else if (item.id === "history") {
      root.updateSettings({ historyMode: CalcModel.wrappedChoice(root.historyChoices,
        root.settings.historyMode, delta) })
    } else if (item.id === "motion") {
      root.updateSettings({ reducedMotion: !root.settings.reducedMotion })
    } else if (item.id === "clock-format") {
      root.updateSettings({ clockFormat: CalcModel.wrappedChoice(root.clockFormatChoices,
        root.settings.clockFormat, delta) })
    } else if (item.id === "tax-location") {
      root.updateSettings({ taxLocation: CalcModel.wrappedChoice(root.taxLocationChoices,
        root.settings.taxLocation, delta) })
    } else if (item.id === "tax-custom-rate") {
      root.updateSettings({ taxCustomRate: Math.max(0, Math.min(100,
        Math.round((Number(root.settings.taxCustomRate) + delta * 0.25) * 100) / 100)) })
    } else {
      var settingName = item.id === "from-currency" ? "defaultFromCurrency" : "defaultToCurrency"
      var otherName = item.id === "from-currency" ? "defaultToCurrency" : "defaultFromCurrency"
      var candidate = CalcModel.wrappedChoice(
        CalcModel.choicesIncluding(root.currencyChoices, root.settings[settingName]),
        root.settings[settingName], delta)
      var changes = ({})
      changes[settingName] = candidate
      if (candidate === root.settings[otherName]) changes[otherName] = root.settings[settingName]
      root.updateSettings(changes)
    }
  }

  function togglePreferences() {
    var opening = !root.preferencesOpen
    root.historyOpen = false
    root.detailOpen = false
    root.actionMenuOpen = false
    root.helpOpen = false
    root.preferencesOpen = opening
    root.selectedPreferenceIndex = 0
    Qt.callLater(function() { expressionInput.forceActiveFocus() })
  }

  function toggleHelp() {
    var opening = !root.helpOpen
    root.historyOpen = false
    root.detailOpen = false
    root.actionMenuOpen = false
    root.preferencesOpen = false
    root.helpOpen = opening
    Qt.callLater(function() { expressionInput.forceActiveFocus() })
  }

  function loadHistory(raw) {
    if (root.settings.historyMode !== "persistent") {
      root.history = []
      return
    }
    root.history = CalcModel.parseHistory(raw, root.settings.historyLimit,
      root.settings.historyRetentionDays)
  }

  function saveHistory() {
    if (root.settings.historyMode !== "persistent" || !root.storageReady
        || !root.historyStateWritable) return
    historyFile.setText(JSON.stringify(root.history, null, 2) + "\n")
  }

  function addCurrentToHistory() {
    // Selected text is intentionally session-only and never written to history.
    if (root.transformActive || root.resultKind === "easter-egg") return
    if (root.settings.historyMode === "disabled" || !root.expression.trim() || !root.result) return
    root.history = CalcModel.addHistoryEntry(root.history, {
      expression: root.expression.trim(),
      result: root.result,
      rawResult: root.rawResult,
      kind: root.resultKind,
      dynamic: root.resultDynamic,
      timestamp: Date.now()
    }, root.settings.historyLimit)
    root.saveHistory()
  }

  function removeSelectedHistory() {
    if (root.selectedHistoryIndex < 0 || root.selectedHistoryIndex >= root.displayHistory.length) return
    var historyIndex = root.displayHistory[root.selectedHistoryIndex].historyIndex
    root.history = CalcModel.removeHistoryEntry(root.history, historyIndex)
    root.saveHistory()
    if (root.displayHistory.length === 0) {
      root.historyOpen = false
      root.selectedHistoryIndex = -1
    } else {
      root.selectedHistoryIndex = Math.min(root.selectedHistoryIndex, root.displayHistory.length - 1)
      historyList.positionViewAtIndex(root.selectedHistoryIndex, ListView.Contain)
    }
  }

  function toggleSelectedHistoryPin() {
    if (root.selectedHistoryIndex < 0 || root.selectedHistoryIndex >= root.displayHistory.length) return
    var historyIndex = root.displayHistory[root.selectedHistoryIndex].historyIndex
    root.history = CalcModel.toggleHistoryPin(root.history, historyIndex)
    root.saveHistory()
    root.selectedHistoryIndex = Math.min(root.selectedHistoryIndex,
      Math.max(0, root.displayHistory.length - 1))
  }

  function requestClearHistory() {
    if (root.history.length === 0) return
    clearConfirm.selectedIndex = 1
    root.clearConfirmOpen = true
  }

  function confirmClearHistory() {
    root.history = []
    root.saveHistory()
    root.clearConfirmOpen = false
    root.historyOpen = false
    root.selectedHistoryIndex = -1
    expressionInput.forceActiveFocus()
  }

  function toggleHistory() {
    if (root.settings.historyMode === "disabled") {
      root.statusText = "History is off · turn it on with Ctrl+,"
      return
    }
    root.detailOpen = false
    root.actionMenuOpen = false
    root.helpOpen = false
    root.preferencesOpen = false
    root.historyOpen = !root.historyOpen
    root.historyQuery = ""
    root.selectedHistoryIndex = root.historyOpen && root.displayHistory.length > 0 ? 0 : -1
    if (root.historyOpen && root.selectedHistoryIndex >= 0)
      historyList.positionViewAtIndex(root.selectedHistoryIndex, ListView.Beginning)
    if (root.historyOpen) {
      root.refreshDynamicHistory()
      Qt.callLater(function() { historySearchInput.forceActiveFocus() })
    } else Qt.callLater(function() { expressionInput.forceActiveFocus() })
  }

  function moveHistorySelection(delta) {
    if (!root.historyOpen) {
      root.toggleHistory()
      return
    }
    if (root.displayHistory.length === 0) return
    root.selectedHistoryIndex = Math.max(0, Math.min(root.displayHistory.length - 1,
      root.selectedHistoryIndex + delta))
    historyList.positionViewAtIndex(root.selectedHistoryIndex, ListView.Contain)
  }

  function recallSelectedHistory() {
    if (root.selectedHistoryIndex < 0 || root.selectedHistoryIndex >= root.displayHistory.length) return
    var entry = root.displayHistory[root.selectedHistoryIndex]
    root.historyOpen = false
    root.historyQuery = ""
    root.detailOpen = false
    root.expression = entry.expression
    Qt.callLater(function() {
      expressionInput.forceActiveFocus()
      expressionInput.selectAll()
    })
  }

  function toggleDetail() {
    if (!root.result && !root.errorText) return
    root.historyOpen = false
    root.actionMenuOpen = false
    root.helpOpen = false
    root.preferencesOpen = false
    root.detailOpen = !root.detailOpen
  }

  function scheduleEvaluation() {
    root.pendingAction = ""
    root.evaluationGeneration += 1
    root.pendingExpression = root.calculationExpression()
    root.pendingTimeoutMs = root.settings.previewTimeoutMs
    root.result = ""
    root.clearResultMetadata()
    root.errorText = ""
    root.statusText = ""
    root.detailOpen = false
    evaluationTimer.restart()
  }

  function requestImmediateEvaluation(action) {
    evaluationTimer.stop()
    root.evaluationGeneration += 1
    root.pendingExpression = root.calculationExpression()
    root.pendingTimeoutMs = root.settings.submitTimeoutMs
    root.pendingAction = action
    root.result = ""
    root.clearResultMetadata()
    root.errorText = ""
    root.statusText = ""
    root.startEvaluation()
  }

  function startEvaluation() {
    if (!root.pendingExpression) {
      root.result = ""
      root.errorText = ""
      root.statusText = ""
      return
    }
    if (!root.backendChecked || !root.backendAvailable) return

    if (evaluationProcess.running || !root.activeProcessExited
        || !root.activeStdoutFinished || !root.activeStderrFinished) {
      root.rerunPending = true
      return
    }

    root.rerunPending = false
    root.activeGeneration = root.evaluationGeneration
    root.activeExpression = root.pendingExpression
    root.activeAction = root.pendingAction
    root.activeOutput = ""
    root.activeErrorOutput = ""
    root.activeExitCode = -1
    root.activeProcessExited = false
    root.activeStdoutFinished = false
    root.activeStderrFinished = false
    root.statusText = "Calculating…"

    evaluationProcess.command = root.backendArguments("evaluate").concat([
      "--expression", root.activeExpression,
      "--timeout-ms", String(root.pendingTimeoutMs)
    ])
    evaluationProcess.running = true
  }

  function backendArguments(mode) {
    return [
      "python3", root.backendPath, mode,
      "--qalc", root.settings.qalcBinary,
      "--unicode", root.settings.unicode ? "1" : "0",
      "--digit-grouping", String(root.settings.digitGrouping),
      "--precision", String(root.settings.precision),
      "--clock-format", root.settings.clockFormat,
      "--default-from", root.settings.defaultFromCurrency,
      "--default-to", root.settings.defaultToCurrency,
      "--tax-location", root.settings.taxLocation,
      "--tax-custom-rate", String(root.settings.taxCustomRate),
      "--rate-stale-days", String(root.settings.rateStaleDays),
      "--rem-px", String(root.settings.remPx),
      "--workday-hours", String(root.settings.workdayHours)
    ]
  }

  function finishEvaluationIfReady() {
    if (!root.activeProcessExited || !root.activeStdoutFinished || !root.activeStderrFinished) return

    var isCurrent = root.activeGeneration === root.evaluationGeneration
      && root.activeExpression === root.calculationExpression()

    if (isCurrent) {
      var nextResult = root.normalizeOutput(root.activeOutput)
      var nextError = root.normalizeOutput(root.activeErrorOutput)
      var payload = ({})
      try { payload = JSON.parse(nextResult || "{}") } catch (error) { payload = ({}) }

      if (payload.ok && payload.result) {
        root.capabilityExamplesReady = false
        root.result = String(payload.result)
        root.rawResult = String(payload.rawResult || payload.result)
        root.resultKind = String(payload.kind || "math")
        root.normalizedExpression = String(payload.normalizedExpression || root.activeExpression)
        root.swapExpression = String(payload.swapExpression || "")
        root.resultDynamic = Boolean(payload.dynamic)
        root.resultColor = String(payload.colorHex || "")
        root.resultFormats = Array.isArray(payload.formats) ? payload.formats : []
        root.resultNote = String(payload.note || "")
        root.resultReport = payload.report && typeof payload.report === "object"
          ? payload.report : ({})
        root.rateDate = String(payload.rateDate || "")
        root.rateSource = String(payload.rateSource || "")
        root.rateAgeDays = Number(payload.rateAgeDays === undefined ? -1 : payload.rateAgeDays)
        root.rateStale = Boolean(payload.rateStale)
        root.errorText = ""
        root.statusText = ""
        root.rebuildActionItems()
        if (root.activeAction) root.completeAction(root.activeAction)
      } else {
        root.result = ""
        root.clearResultMetadata()
        if (Boolean(payload.pending)) root.errorText = ""
        else if (root.activeExitCode === 124) root.errorText = "Calculation timed out"
        else root.errorText = String(payload.error || nextError || "No result")
        root.statusText = ""
      }
    }

    root.activeAction = ""
    if (root.activeGeneration !== root.evaluationGeneration || root.rerunPending) {
      root.rerunPending = false
      Qt.callLater(function() { root.startEvaluation() })
    }
  }

  function submit(action) {
    var requestedAction = action || root.settings.defaultAction
    if (!root.backendChecked) return
    if (!root.backendAvailable) {
      root.requestDependencyInstall()
      return
    }
    if (!root.calculationExpression()) {
      root.dismiss()
      return
    }
    if (root.result) {
      root.completeAction(requestedAction)
      return
    }
    root.requestImmediateEvaluation(requestedAction)
  }

  function completeAction(action) {
    if (!root.result) return
    root.addCurrentToHistory()

    if (action === "replace-selection") {
      root.replaceSelection()
      return
    }

    if (action === "reuse") {
      var reused = root.rawResult || root.result
      root.actionMenuOpen = false
      root.expression = reused
      root.statusText = "Result reused"
      Qt.callLater(function() {
        expressionInput.forceActiveFocus()
        expressionInput.selectAll()
      })
      return
    }

    if (action === "copy-equation") {
      root.copyEquation()
      return
    }

    root.copyResult(action === "copy-stay")
  }

  function copyResult(keepOpen) {
    // Capture the evaluated value before dismiss() clears the component state.
    var evaluatedResult = root.result
    if (!evaluatedResult) return
    root.queueCopy(evaluatedResult, keepOpen)
  }

  function copyText(value, keepOpen) {
    var copied = String(value || "")
    if (!copied) return
    root.queueCopy(copied, keepOpen)
  }

  function queueCopy(value, keepOpen) {
    if (!root.clipboardChecked || !root.clipboardAvailable) {
      root.statusText = "Clipboard support is unavailable"
      if (root.clipboardChecked) root.requestDependencyInstall()
      else root.startBackendCheck()
      return
    }
    if (copyProcess.running) return
    root.copyCloseAfter = !keepOpen
    root.copyProcessStarted = true
    root.actionMenuOpen = false
    root.statusText = "Copying…"
    copyProcess.command = ["wl-copy", "--", String(value)]
    copyProcess.running = true
  }

  function copyEquation() {
    if (!root.result) return
    root.queueCopy(root.calculationExpression() + " = " + root.result, false)
  }

  function replaceSelection() {
    if (!root.transformActive || !root.result || !root.transformOriginWindow
        || root.transformOriginPid <= 0) return
    if (!root.clipboardChecked || !root.clipboardAvailable) {
      root.statusText = "Clipboard support is unavailable"
      if (root.clipboardChecked) root.requestDependencyInstall()
      else root.startBackendCheck()
      return
    }
    if (replaceProcess.running) return
    root.replaceProcessStarted = true
    replaceProcess.command = [
      "python3", root.transformHelperPath, "replace",
      "--window-address", root.transformOriginWindow,
      "--window-pid", String(root.transformOriginPid),
      "--result=" + String(root.result)
    ]
    if (root.transformOriginTerminal) replaceProcess.command.push("--terminal")
    replaceProcess.running = true
    Qt.callLater(function() { root.dismiss() })
  }

  function rebuildActionItems() {
    var items = []
    if (root.result) {
      items = [
        { id: "copy", label: "Copy Answer", value: root.result, enabled: root.clipboardAvailable },
        { id: "copy-raw", label: "Copy Unformatted", value: root.rawResult || root.result, enabled: root.clipboardAvailable },
        { id: "copy-equation", label: "Copy Question & Answer", value: "", enabled: root.clipboardAvailable },
        { id: "reuse", label: "Use Answer as Input", value: "", enabled: true }
      ]
      if (root.transformActive)
        items.splice(1, 0, { id: "replace-selection", label: "Replace Selection", value: "",
          enabled: root.clipboardAvailable })
      if (root.swapExpression)
        items.push({ id: "swap", label: "Swap Units", value: root.swapExpression, enabled: true })
      if (root.resultKind === "currency") {
        items.push({ id: "refresh-currency", label: "Refresh Currency Rates", value: root.rateDate, enabled: true })
        items.push({ id: "currency-attribution", label: "Rates by ExchangeRate-API", value: "", enabled: true })
      }
      if (root.resultKind === "tax" && root.resultReport.copyText)
        items.push({ id: "copy-report", label: "Copy Tax Report", value: "",
          enabled: root.clipboardAvailable })
      for (var index = 0; index < root.resultFormats.length; index += 1) {
        var format = root.resultFormats[index]
        items.push({ id: "format", label: "Copy " + String(format.label), value: String(format.value),
          enabled: root.clipboardAvailable })
      }
    }
    items.push({ id: "preferences", label: "Preferences", value: "Ctrl+,", enabled: true })
    items.push({ id: "help", label: "Keyboard Shortcuts", value: "Ctrl+?", enabled: true })
    root.actionItems = items
  }

  function toggleActionMenu() {
    root.historyOpen = false
    root.detailOpen = false
    root.helpOpen = false
    root.preferencesOpen = false
    root.actionMenuOpen = !root.actionMenuOpen
    root.rebuildActionItems()
    root.selectedActionIndex = 0
  }

  function moveActionSelection(delta) {
    if (!root.actionMenuOpen || root.actionItems.length === 0) return
    root.selectedActionIndex = Math.max(0, Math.min(root.actionItems.length - 1,
      root.selectedActionIndex + delta))
    actionList.positionViewAtIndex(root.selectedActionIndex, ListView.Contain)
  }

  function executeSelectedAction() {
    if (root.selectedActionIndex < 0 || root.selectedActionIndex >= root.actionItems.length) return
    var action = root.actionItems[root.selectedActionIndex]
    if (action.enabled === false) {
      root.actionMenuOpen = false
      root.statusText = "Clipboard support is unavailable"
      root.requestDependencyInstall()
      return
    }
    if (action.id === "copy") root.copyText(root.result, false)
    else if (action.id === "replace-selection") root.completeAction("replace-selection")
    else if (action.id === "copy-raw" || action.id === "format") root.copyText(action.value, false)
    else if (action.id === "copy-report") root.copyText(root.resultReport.copyText, false)
    else if (action.id === "copy-equation") {
      root.copyText(root.calculationExpression() + " = " + root.result, false)
    } else if (action.id === "reuse") root.completeAction("reuse")
    else if (action.id === "swap") {
      root.actionMenuOpen = false
      root.expression = action.value
      Qt.callLater(function() { expressionInput.forceActiveFocus(); expressionInput.selectAll() })
    } else if (action.id === "currency-attribution") {
      root.actionMenuOpen = false
      Qt.openUrlExternally("https://www.exchangerate-api.com")
    } else if (action.id === "refresh-currency") {
      root.actionMenuOpen = false
      root.exchangeRefreshForResult = true
      root.exchangeRefreshErrorOutput = ""
      root.rateStatusOverride = "Refreshing currency rates…"
      root.statusText = "Refreshing currency rates…"
      if (!exchangeRefresh.running) {
        exchangeRefresh.command = ["python3", root.ratesHelperPath, "refresh"]
        exchangeRefresh.running = true
      }
    } else if (action.id === "preferences") root.togglePreferences()
    else if (action.id === "help") root.toggleHelp()
  }

  function refreshDynamicHistory() {
    if (historyRefresh.running || !root.backendAvailable) return
    var expressions = []
    for (var index = 0; index < root.history.length && expressions.length < 50; index += 1) {
      if (root.history[index].dynamic) expressions.push(root.history[index].expression)
    }
    if (expressions.length === 0) return
    historyRefresh.command = root.backendArguments("batch").concat([
      "--expressions", JSON.stringify(expressions),
      "--timeout-ms", String(root.settings.submitTimeoutMs)
    ])
    historyRefresh.running = true
  }

  function applyHistoryRefresh(raw) {
    var updates = []
    try { updates = JSON.parse(String(raw || "[]")) } catch (error) { return }
    if (!Array.isArray(updates)) return
    var byExpression = ({})
    for (var index = 0; index < updates.length; index += 1)
      if (updates[index].ok) byExpression[String(updates[index].expression)] = updates[index]
    var changed = false
    var next = root.history.slice()
    for (var historyIndex = 0; historyIndex < next.length; historyIndex += 1) {
      var update = byExpression[next[historyIndex].expression]
      if (!update || String(update.result) === next[historyIndex].result) continue
      var entry = ({})
      for (var key in next[historyIndex]) entry[key] = next[historyIndex][key]
      entry.result = String(update.result)
      entry.rawResult = String(update.rawResult || update.result)
      entry.kind = String(update.kind || entry.kind)
      entry.dynamic = Boolean(update.dynamic)
      next[historyIndex] = entry
      changed = true
    }
    if (changed) {
      root.history = next
      root.saveHistory()
    }
  }

  function handleEscape() {
    if (root.clearConfirmOpen) {
      root.clearConfirmOpen = false
    } else if (root.actionMenuOpen) {
      root.actionMenuOpen = false
    } else if (root.preferencesOpen) {
      root.preferencesOpen = false
    } else if (root.helpOpen) {
      root.helpOpen = false
    } else if (root.detailOpen) {
      root.detailOpen = false
    } else if (root.historyOpen) {
      root.historyOpen = false
      root.historyQuery = ""
      expressionInput.forceActiveFocus()
    } else if (root.expression) {
      root.expression = ""
      expressionInput.forceActiveFocus()
    } else {
      root.dismiss()
    }
  }

  function startBackendCheck() {
    if (backendCheck.running || pythonCheck.running || clipboardCheck.running) return
    root.backendChecked = false
    root.backendAvailable = false
    root.qalcChecked = false
    root.qalcAvailable = false
    root.pythonChecked = false
    root.pythonAvailable = false
    root.clipboardChecked = false
    root.clipboardAvailable = false
    root.backendCheckStarted = true
    root.pythonCheckStarted = true
    root.clipboardCheckStarted = true
    backendCheck.command = [root.settings.qalcBinary, "--version"]
    pythonCheck.command = ["python3", "--version"]
    clipboardCheck.command = ["wl-copy", "--version"]
    backendCheck.running = true
    pythonCheck.running = true
    clipboardCheck.running = true
  }

  function finishBackendCheck(available) {
    if (!root.backendCheckStarted || root.qalcChecked) return
    root.backendCheckStarted = false
    root.qalcAvailable = available
    root.qalcChecked = true
    root.updateDependencyState()
  }

  function finishPythonCheck(available) {
    if (!root.pythonCheckStarted || root.pythonChecked) return
    root.pythonCheckStarted = false
    root.pythonAvailable = available
    root.pythonChecked = true
    if (available && root.storageReady && !stateReadProcess.running
        && !root.activeStateKind && root.stateReadQueue.length === 0) {
      if (!root.configStateWritable || !root.launchStateWritable)
        root.requestCoreStateReads()
      if (!root.historyStateWritable && root.settings.historyMode === "persistent")
        root.requestStateRead("history", root.historyPath)
      if (!root.launcherStateWritable)
        root.requestStateRead("launcher", root.launcherPath)
    }
    root.updateDependencyState()
  }

  function finishClipboardCheck(available) {
    if (!root.clipboardCheckStarted || root.clipboardChecked) return
    root.clipboardCheckStarted = false
    root.clipboardAvailable = available
    root.clipboardChecked = true
    if (root.result) root.rebuildActionItems()
    root.updateDependencyState()
  }

  function updateDependencyState() {
    if (!root.qalcChecked || !root.pythonChecked) return
    var available = root.qalcAvailable && root.pythonAvailable
    root.backendAvailable = available
    root.backendChecked = true

    if (available) {
      if (root.dependenciesAvailable) {
        root.installRequested = false
      }
      root.maybeRefreshExchangeRates()
      if (root.pendingExpression) root.startEvaluation()
    }

    if (!root.dependencyChecksComplete || !root.opened) return
    if (root.dependenciesAvailable) {
      if (root.setupOpen && [
          "checking-dependencies", "dependencies", "installing-dependencies",
          "dependency-error"
        ].indexOf(root.setupPage) >= 0) root.continueAfterDependencies()
    } else if (!root.setupOpen || [
        "checking-dependencies", "dependencies", "installing-dependencies",
        "dependency-error"
      ].indexOf(root.setupPage) >= 0) {
      root.showDependencySetup()
    }
  }

  function localDateStamp() {
    var current = new Date()
    var month = String(current.getMonth() + 1).padStart(2, "0")
    var day = String(current.getDate()).padStart(2, "0")
    return String(current.getFullYear()) + "-" + month + "-" + day
  }

  function maybeRefreshExchangeRates() {
    if (!root.opened || !root.backendAvailable || !root.settings.refreshExchangeRates
        || root.exchangeRefreshStarted || exchangeRefresh.running) return
    if (root.settings.lastExchangeRefreshDate === root.localDateStamp()) return
    root.exchangeRefreshStarted = true
    root.exchangeRefreshForOpen = true
    root.exchangeRefreshErrorOutput = ""
    root.rateStatusOverride = "Refreshing currency rates…"
    exchangeRefresh.command = ["python3", root.ratesHelperPath, "refresh"]
    exchangeRefresh.running = true
  }

  function requestDependencyInstall() {
    if (!root.qalcAvailable && root.settings.qalcBinary !== "qalc") {
      root.setupError = "Set a valid qalcBinary in " + root.configPath + "."
      if (root.setupOpen) root.setupPage = "dependency-error"
      else root.statusText = root.setupError
      return
    }
    if (root.installRequested) return
    root.installRequested = true
    if (root.setupOpen) root.setupPage = "installing-dependencies"
    Quickshell.execDetached([
      "omarchy-launch-terminal",
      "--app-id=TUI.float",
      "--title=Install OmaQuickCalc",
      "bash", "-lc",
      "omarchy pkg add libqalculate wl-clipboard python; status=$?; "
        + "if [ $status -eq 0 ]; then "
        + "printf '\\nOmaQuickCalc dependencies installed. Returning to setup...\\n'; "
        + "else printf '\\nDependency installation failed. Review the output above, then press Enter to return...'; read -r; fi; "
        + "omarchy-shell shell summon io.github.camerontucker.omaquickcalc "
        + "'{\"resumeSetup\":true}' >/dev/null 2>&1; exit $status"
    ])
    root.dismiss()
  }

  function beginPaste(target, primary, capacity, serial) {
    if (!root.opened || pasteProcess.running || root.pasteTarget) {
      root.statusText = "A paste request is already running"
      return
    }
    root.pasteTarget = target
    root.pasteSerial = serial
    root.pasteOutput = ""
    root.pasteStdoutFinished = false
    root.pasteExited = false
    root.pasteExitCode = -1
    pasteProcess.command = ["python3", root.pasteHelperPath,
      "--max-characters", String(capacity)]
    if (primary) pasteProcess.command.push("--primary")
    pasteProcess.running = true
  }

  function finishPaste() {
    if (!root.pasteExited || !root.pasteStdoutFinished || !root.pasteTarget) return
    var target = root.pasteTarget
    var serial = root.pasteSerial
    root.pasteTarget = null
    if (!root.opened) return
    try {
      var payload = JSON.parse(root.pasteOutput)
      if (root.pasteExitCode !== 0 || !payload.ok) {
        root.statusText = String(payload.error || "Clipboard text is unavailable")
        return
      }
      if (!target.applyPaste(String(payload.text || ""), serial))
        root.statusText = "Paste cancelled because the input changed"
    } catch (error) {
      root.statusText = "Clipboard text is unavailable"
    }
  }

  function handleInputKey(event) {
    if (root.clearConfirmOpen && clearConfirm.handleKey(event)) return true

    var control = (event.modifiers & Qt.ControlModifier) !== 0
    var shift = (event.modifiers & Qt.ShiftModifier) !== 0
    var alt = (event.modifiers & Qt.AltModifier) !== 0

    if (event.key === Qt.Key_Escape) {
      root.handleEscape()
      return true
    }
    if (control && event.key === Qt.Key_Comma) {
      root.togglePreferences()
      return true
    }
    if (control && (event.key === Qt.Key_Slash || event.key === Qt.Key_Question)) {
      root.toggleHelp()
      return true
    }
    if (control && shift && event.key === Qt.Key_Delete) {
      root.requestClearHistory()
      return true
    }
    if (control && event.key === Qt.Key_K) {
      root.toggleActionMenu()
      return true
    }
    if (event.key === Qt.Key_Up) {
      if (root.helpOpen) return true
      if (root.preferencesOpen)
        root.selectedPreferenceIndex = Math.max(0, root.selectedPreferenceIndex - 1)
      else if (root.actionMenuOpen) root.moveActionSelection(-1)
      else root.moveHistorySelection(root.historyOpen ? -1 : 0)
      return true
    }
    if (event.key === Qt.Key_Down) {
      if (root.helpOpen) return true
      if (root.preferencesOpen)
        root.selectedPreferenceIndex = Math.min(root.preferenceItems.length - 1,
          root.selectedPreferenceIndex + 1)
      else if (root.actionMenuOpen) root.moveActionSelection(1)
      else root.moveHistorySelection(root.historyOpen ? 1 : 0)
      return true
    }
    if (root.helpOpen && (event.key === Qt.Key_Left || event.key === Qt.Key_Right)) return true
    if (root.preferencesOpen && (event.key === Qt.Key_Left || event.key === Qt.Key_Right)) {
      root.adjustPreference(event.key === Qt.Key_Left ? -1 : 1)
      return true
    }
    if (event.key === Qt.Key_Delete && root.historyOpen) {
      root.removeSelectedHistory()
      return true
    }
    if (control && event.key === Qt.Key_P && root.historyOpen) {
      root.toggleSelectedHistoryPin()
      return true
    }
    if (control && event.key === Qt.Key_H) {
      root.toggleHistory()
      return true
    }
    if (event.key === Qt.Key_Tab && !shift) {
      if (root.helpOpen || root.preferencesOpen) return true
      root.submit("reuse")
      return true
    }
    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      if (root.preferencesOpen) root.adjustPreference(1)
      else if (root.helpOpen) return true
      else if (root.actionMenuOpen) root.executeSelectedAction()
      else if (root.historyOpen) root.recallSelectedHistory()
      else if (alt) root.toggleDetail()
      else if (shift && root.transformActive) root.submit("replace-selection")
      else if (shift) root.submit("copy-equation")
      else if (control) root.submit("copy-stay")
      else if (root.transformActive) root.submit("replace-selection")
      else root.submit("")
      return true
    }
    if (control && event.key === Qt.Key_U) {
      root.expression = ""
      return true
    }
    if (control && event.key === Qt.Key_L) {
      expressionInput.selectAll()
      return true
    }
    return false
  }

  Component.onCompleted: initStorage.running = true

  Timer {
    id: evaluationTimer
    interval: 200
    repeat: false
    onTriggered: root.startEvaluation()
  }

  Timer {
    id: capabilityExamplesTimer
    interval: 3000
    repeat: false
    onTriggered: {
      if (root.opened && !root.setupOpen && !root.transformActive
          && root.expression.trim().length === 0)
        root.capabilityExamplesReady = true
    }
  }

  NumberAnimation {
    id: easterEggAnimation
    target: root
    property: "easterEggProgress"
    from: 0
    to: 1
    duration: 680
    easing.type: Easing.OutCubic
  }

  Timer {
    id: contrastRefreshTimer
    interval: 60
    repeat: false
    onTriggered: root.startContrastRefresh()
  }

  FileView {
    path: Quickshell.env("HOME") + "/.local/state/omarchy/current/background"
    preload: false
    watchChanges: true
    printErrors: false
    onFileChanged: root.scheduleContrastRefresh()
  }

  Process {
    id: contrastProcess
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.contrastOutput = text
    }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(exitCode) { root.finishContrastRefresh(exitCode) }
  }

  Process {
    id: stateReadProcess
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.stateReadContent = text
    }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(exitCode) {
      Qt.callLater(function() { root.finishStateRead(exitCode, root.stateReadContent) })
    }
    onRunningChanged: {
      if (!running && root.activeStateKind) {
        // Only for the read that just stopped: by the time this runs, onExited
        // may have finished it and already started the next one.
        var serial = root.stateReadSerial
        Qt.callLater(function() {
          if (serial === root.stateReadSerial && root.activeStateKind)
            root.finishStateRead(127, "")
        })
      }
    }
  }

  FileView {
    id: configFile
    path: root.configPath
    preload: false
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onFileChanged: root.requestStateRead("config", root.configPath)
  }

  FileView {
    id: historyFile
    path: root.historyPath
    preload: false
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onFileChanged: root.requestStateRead("history", root.historyPath)
  }

  FileView {
    id: launchStateFile
    path: root.launchStatePath
    preload: false
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onFileChanged: root.requestStateRead("launch", root.launchStatePath)
  }

  FileView {
    id: launcherFile
    path: root.launcherPath
    preload: false
    atomicWrites: true
    printErrors: false
  }

  Process {
    id: launcherPresence
    onExited: function(exitCode) {
      root.launcherPresenceStarted = false
      if (exitCode === 0) root.requestStateRead("launcher", root.launcherPath)
      else if (exitCode === 1) {
        root.launcherStateWritable = true
        root.ensureLauncher("")
      }
      else {
        root.launcherChecked = true
        root.launcherReady = false
      }
    }
    onRunningChanged: {
      if (!running && root.launcherPresenceStarted) {
        Qt.callLater(function() {
          if (!root.launcherPresenceStarted) return
          root.launcherPresenceStarted = false
          root.launcherChecked = true
          root.launcherReady = false
        })
      }
    }
  }

  Process {
    id: initStorage
    command: ["mkdir", "-p", root.dataDir, root.configDir, root.dataHome + "/applications"]
    onExited: {
      root.storageReady = true
      root.requestCoreStateReads()
      root.launcherPresenceStarted = true
      launcherPresence.command = ["test", "-e", root.launcherPath]
      launcherPresence.running = true
      if (!root.backendChecked) root.startBackendCheck()
    }
  }

  Process {
    id: shortcutStatus
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.setupStatusOutput = text
    }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(exitCode) {
      Qt.callLater(function() { root.finishShortcutStatus(exitCode) })
    }
  }

  Process {
    id: setupApply
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.setupApplyOutput = text
    }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(exitCode) {
      Qt.callLater(function() { root.finishSetupApply(exitCode) })
    }
    onRunningChanged: {
      if (!running && root.setupApplyStarted) {
        Qt.callLater(function() {
          if (root.setupApplyStarted) root.finishSetupApply(127)
        })
      }
    }
  }

  Process {
    id: selectionRead
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.transformReadOutput = text
    }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(exitCode) {
      Qt.callLater(function() { root.finishTransformRead(exitCode) })
    }
    onRunningChanged: {
      if (!running && root.transformReadStarted) {
        Qt.callLater(function() {
          if (root.transformReadStarted) root.finishTransformRead(127)
        })
      }
    }
  }

  Process {
    id: replaceProcess
    stdout: StdioCollector { waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: root.replaceProcessStarted = false
    onRunningChanged: {
      if (!running && root.replaceProcessStarted)
        Qt.callLater(function() { root.replaceProcessStarted = false })
    }
  }

  Process {
    id: backendCheck
    stdout: StdioCollector { waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(exitCode) { root.finishBackendCheck(exitCode === 0) }
    onRunningChanged: {
      // Failed process starts do not emit exited(). Let a normal exit win the
      // event-loop race before marking qalc unavailable.
      if (!running && root.backendCheckStarted && !root.qalcChecked) {
        Qt.callLater(function() {
          if (!root.qalcChecked) root.finishBackendCheck(false)
        })
      }
    }
  }

  Process {
    id: pythonCheck
    stdout: StdioCollector { waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(exitCode) { root.finishPythonCheck(exitCode === 0) }
    onRunningChanged: {
      if (!running && root.pythonCheckStarted && !root.pythonChecked) {
        Qt.callLater(function() {
          if (!root.pythonChecked) root.finishPythonCheck(false)
        })
      }
    }
  }

  Process {
    id: clipboardCheck
    stdout: StdioCollector { waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(exitCode) { root.finishClipboardCheck(exitCode === 0) }
    onRunningChanged: {
      if (!running && root.clipboardCheckStarted && !root.clipboardChecked) {
        Qt.callLater(function() {
          if (!root.clipboardChecked) root.finishClipboardCheck(false)
        })
      }
    }
  }

  Process {
    id: pasteProcess
    stdout: StdioCollector {
      onStreamFinished: {
        root.pasteOutput = text
        root.pasteStdoutFinished = true
        root.finishPaste()
      }
    }
    onExited: function(exitCode) {
      root.pasteExitCode = exitCode
      root.pasteExited = true
      root.finishPaste()
    }
    onRunningChanged: {
      if (!running && root.pasteTarget && !root.pasteExited) {
        Qt.callLater(function() {
          if (!pasteProcess.running && root.pasteTarget && !root.pasteExited) {
            root.pasteExitCode = -1
            root.pasteExited = true
            root.pasteStdoutFinished = true
            root.finishPaste()
          }
        })
      }
    }
  }

  Process {
    id: copyProcess
    stdout: StdioCollector { waitForEnd: true }
    stderr: StdioCollector { waitForEnd: true }
    onExited: function(exitCode) {
      if (!root.copyProcessStarted) return
      root.copyProcessStarted = false
      if (exitCode === 0) {
        root.clipboardAvailable = true
        root.clipboardChecked = true
        if (root.copyCloseAfter) root.dismiss()
        else {
          root.statusText = "Copied"
          expressionInput.forceActiveFocus()
        }
      } else {
        root.clipboardAvailable = false
        root.clipboardChecked = true
        root.statusText = "Copy failed · install wl-clipboard"
        root.rebuildActionItems()
      }
    }
    onRunningChanged: {
      if (!running && root.copyProcessStarted) {
        Qt.callLater(function() {
          if (!root.copyProcessStarted) return
          root.copyProcessStarted = false
          root.clipboardAvailable = false
          root.clipboardChecked = true
          root.statusText = "Copy failed · install wl-clipboard"
          root.rebuildActionItems()
        })
      }
    }
  }

  Process {
    id: exchangeRefresh
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.exchangeRefreshErrorOutput += String(text || "")
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.exchangeRefreshErrorOutput = String(text || "")
    }
    onExited: function(exitCode) {
      var refreshForOpen = root.exchangeRefreshForOpen
      root.exchangeRefreshForOpen = false
      var refreshSucceeded = exitCode === 0
      if (refreshSucceeded && (refreshForOpen || root.exchangeRefreshForResult))
        root.updateSettings({ lastExchangeRefreshDate: root.localDateStamp() }, true)
      if (refreshSucceeded && refreshForOpen) {
        root.rateStatusOverride = ""
        if (root.expression.trim()) root.requestImmediateEvaluation("")
      }
      if (refreshForOpen && !refreshSucceeded)
        root.rateStatusOverride = "Refresh failed · cached " + (root.rateDate || "rates")
      if (root.exchangeRefreshForResult) {
        root.exchangeRefreshForResult = false
        if (refreshSucceeded) root.requestImmediateEvaluation("")
        else {
          root.rateStatusOverride = "Refresh failed · cached " + (root.rateDate || "rates")
          root.statusText = "Currency refresh failed"
        }
      }
    }
  }

  Process {
    id: historyRefresh
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyHistoryRefresh(text)
    }
    stderr: StdioCollector { waitForEnd: true }
  }

  Process {
    id: evaluationProcess

    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root.activeOutput = text
        root.activeStdoutFinished = true
        root.finishEvaluationIfReady()
      }
    }

    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root.activeErrorOutput = text
        root.activeStderrFinished = true
        root.finishEvaluationIfReady()
      }
    }

    onExited: function(exitCode) {
      root.activeExitCode = exitCode
      root.activeProcessExited = true
      root.finishEvaluationIfReady()
    }

    onRunningChanged: {
      if (!running && root.activeGeneration >= 0 && !root.activeProcessExited) {
        Qt.callLater(function() {
          if (root.activeProcessExited) return
          root.backendAvailable = false
          root.activeExitCode = 127
          root.activeProcessExited = true
          root.activeStdoutFinished = true
          root.activeStderrFinished = true
          root.activeErrorOutput = "Calculator engine unavailable"
          root.finishEvaluationIfReady()
        })
      }
    }
  }

  PanelWindow {
    id: panel
    visible: root.opened
    onWidthChanged: root.scheduleContrastRefresh()
    onHeightChanged: root.scheduleContrastRefresh()
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "omaquickcalc"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    Rectangle { anchors.fill: parent; color: root.scrim }

    MouseArea {
      anchors.fill: parent
      onClicked: root.dismiss()
    }

    BorderSurface {
      id: card
      width: root.cardWidth
      height: root.cardHeight
      anchors.horizontalCenter: parent.horizontalCenter
      y: Math.max(Style.gapsOut, Math.round((panel.height - height) * 0.24))
      radius: root.cornerRadius
      color: root.cardBackground
      borderSpec: root.borderSpec
      padding: root.contentMargin

      Behavior on height {
        enabled: !root.settings.reducedMotion
        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
      }

      MouseArea {
        anchors.fill: parent
        onClicked: {
          if (root.setupOpen) setupPane.forceActiveFocus()
          else expressionInput.forceActiveFocus()
        }
      }

      Item {
        id: content
        anchors.fill: parent
        anchors.topMargin: card.contentTopInset
        anchors.rightMargin: card.contentRightInset
        anchors.bottomMargin: card.contentBottomInset
        anchors.leftMargin: card.contentLeftInset

        FocusScope {
          id: setupPane
          anchors.fill: parent
          visible: root.setupOpen
          focus: root.setupOpen
          z: 10

          Keys.onPressed: function(event) {
            if (root.handleSetupKey(event)) event.accepted = true
          }

          PlainText {
            id: setupTitle
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            text: root.setupTitle
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.heading
            font.weight: Font.DemiBold
            elide: Text.ElideRight
          }

          PlainText {
            id: setupDescription
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: setupTitle.bottom
            anchors.topMargin: Style.space(7)
            text: root.setupDescription
            color: root.foreground
            opacity: 0.58
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
            wrapMode: Text.Wrap
          }

          Column {
            id: setupRows
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: setupDescription.bottom
            anchors.topMargin: Style.space(16)
            spacing: Style.space(4)
            visible: root.setupItems.length > 0

            Repeater {
              model: root.setupItems

              delegate: Rectangle {
                id: setupRow
                required property int index
                required property var modelData
                width: setupRows.width
                height: Style.space(56)
                radius: Math.max(3, root.cornerRadius - Style.space(3))
                color: index === root.setupSelectedIndex
                  ? Util.alpha(root.accent, 0.13) : Util.alpha(root.foreground, 0.025)
                border.width: index === root.setupSelectedIndex ? Math.max(1, Style.space(1)) : 0
                border.color: Util.alpha(root.accent, 0.52)
                opacity: setupRow.modelData.enabled === false ? 0.45 : 1

                PlainText {
                  anchors.left: parent.left
                  anchors.leftMargin: Style.space(14)
                  anchors.right: parent.right
                  anchors.rightMargin: Style.space(14)
                  anchors.verticalCenter: parent.verticalCenter
                  anchors.verticalCenterOffset: -Style.space(9)
                  text: setupRow.modelData.label
                  color: setupRow.index === root.setupSelectedIndex ? root.accent : root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  font.weight: Font.DemiBold
                  elide: Text.ElideRight
                }

                PlainText {
                  anchors.left: parent.left
                  anchors.leftMargin: Style.space(14)
                  anchors.right: parent.right
                  anchors.rightMargin: Style.space(14)
                  anchors.verticalCenter: parent.verticalCenter
                  anchors.verticalCenterOffset: Style.space(10)
                  text: setupRow.modelData.detail || ""
                  color: setupRow.modelData.detail === "Available" ? root.accent : root.foreground
                  opacity: setupRow.modelData.detail === "Available" ? 0.82 : 0.48
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideRight
                }

                MouseArea {
                  id: setupMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onPositionChanged: function(mouse) { if (root.pointerMoved(setupMouse, mouse)) root.setupSelectedIndex = setupRow.index }
                  onClicked: {
                    setupPane.forceActiveFocus()
                    root.setupSelectedIndex = setupRow.index
                    root.chooseSetupItem(setupRow.index)
                  }
                }
              }
            }
          }

          PlainText {
            anchors.centerIn: parent
            visible: root.setupPage === "applying"
              || root.setupPage === "checking-dependencies"
              || root.setupPage === "installing-dependencies"
            text: root.setupPage === "applying" ? "Checking Hyprland configuration…"
              : (root.setupPage === "checking-dependencies" ? "Checking local tools…"
                : "Complete installation in the terminal")
            color: root.accent
            font.family: root.fontFamily
            font.pixelSize: Style.font.title
          }

          PlainText {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            text: root.setupPage === "choices" || root.setupPage === "dependencies"
              || root.setupPage === "dependency-error"
              ? "↑↓ select   Enter continue   Escape close"
              : (root.setupPage === "checking-dependencies"
                || root.setupPage === "installing-dependencies"
                ? "Escape close" : "↑↓ select   Enter continue   Escape go back")
            color: root.foreground
            opacity: 0.42
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
          }
        }

        Item {
          id: inputRow
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          height: root.rowContentHeight
          visible: !root.setupOpen

          PlainText {
            id: transformOperandLabel
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            visible: root.transformActive && root.transformOperand.length > 0
            width: visible ? Math.min(inputRow.width * 0.38,
              Math.max(Style.space(90), root.transformOperand.length * Style.font.heading * 0.62)) : 0
            text: root.transformOperand + "  →"
            textFormat: Text.PlainText
            color: root.accent
            opacity: 0.72
            font.family: root.fontFamily
            font.pixelSize: Style.font.heading
            elide: Text.ElideRight
          }

          PlainText {
            anchors.left: transformOperandLabel.visible ? transformOperandLabel.right : parent.left
            anchors.leftMargin: transformOperandLabel.visible ? Style.spacing.md : 0
            anchors.right: outputArea.left
            anchors.rightMargin: Style.spacing.md
            anchors.verticalCenter: parent.verticalCenter
            visible: root.expression.length === 0
            text: root.transformActive ? "in USD, 20% off, in cm…" : root.settings.inputHint
            color: root.foreground
            opacity: 0.48
            font.family: root.fontFamily
            font.pixelSize: Style.font.heading
            elide: Text.ElideRight
          }

          GuardedInput {
            id: expressionInput
            anchors.left: transformOperandLabel.visible ? transformOperandLabel.right : parent.left
            anchors.leftMargin: transformOperandLabel.visible ? Style.spacing.md : 0
            anchors.right: outputArea.left
            anchors.rightMargin: Style.spacing.md
            anchors.verticalCenter: parent.verticalCenter
            height: parent.height
            clip: true
            value: root.expression
            maximumLength: 4096
            color: root.foreground
            opacity: root.result.length > 0 ? 0.72 : 1
            selectionColor: Style.selectionFill
            selectedTextColor: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.heading
            cursorVisible: root.opened && activeFocus

            onEdited: function(value) {
              root.historyOpen = false
              root.actionMenuOpen = false
              root.helpOpen = false
              root.preferencesOpen = false
              root.expression = value
            }
            onPasteRequested: function(primary, capacity, serial) {
              root.beginPaste(expressionInput, primary, capacity, serial)
            }
            onRejected: function(message) { root.statusText = message }
            onShortcutPressed: function(event) {
              if (root.handleInputKey(event)) event.accepted = true
            }
          }

          Item {
            id: outputArea
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: (!root.result && root.visibleStatus)
              ? Math.min(Style.space(310), parent.width * 0.47)
              : 0
            height: parent.height
            visible: width > 0

            PlainText {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              text: root.visibleStatus
              color: root.statusIsError ? root.urgent : root.foreground
              opacity: root.statusIsError ? 1 : 0.5
              font.family: root.fontFamily
              font.pixelSize: root.visibleStatus.length > 32 ? Style.font.title : Style.font.heading
              horizontalAlignment: Text.AlignRight
              elide: Text.ElideLeft
            }

            MouseArea {
              anchors.fill: parent
              enabled: !root.backendAvailable && root.backendChecked
              cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
              onClicked: root.requestDependencyInstall()
            }
          }
        }

        Item {
          id: resultRow
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: inputRow.bottom
          height: root.resultRowHeight
          visible: height > 0 && !root.setupOpen

          Rectangle {
            id: resultDivider
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: Math.max(1, Style.space(1))
            color: root.border
            opacity: 0.62
          }

          Item {
            id: resultContent
            readonly property real motifCenterX: resultValue.x
              + Math.min(resultValue.paintedWidth, resultValue.width) / 2
            readonly property real motifCenterY: height / 2
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: resultDivider.bottom
            anchors.bottom: parent.bottom
            anchors.topMargin: Style.space(7)

            Rectangle {
              id: resultColorSwatch
              visible: root.resultColor.length > 0
              width: visible ? Style.space(26) : 0
              height: width
              radius: Math.max(2, root.cornerRadius - Style.space(5))
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              color: root.resultColor || "transparent"
              border.width: visible ? 1 : 0
              border.color: root.border
            }

            PlainText {
              id: copyResultHint
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              text: root.transformActive ? "↵ Replace" : "↵ Copy"
              color: root.foreground
              opacity: root.result.length > 0 ? 0.46 : 0
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
            }

            PlainText {
              id: rateMetadata
              visible: root.rateSummary.length > 0 || root.resultNote.length > 0
              width: visible ? Math.min(implicitWidth, Style.space(220)) : 0
              anchors.right: copyResultHint.left
              anchors.rightMargin: visible ? Style.spacing.md : 0
              anchors.verticalCenter: parent.verticalCenter
              text: root.resultNote || root.rateSummary
              color: root.rateStale ? root.urgent : root.foreground
              opacity: root.rateStale ? 0.9 : 0.5
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              horizontalAlignment: Text.AlignRight
              elide: Text.ElideLeft
            }

            PlainText {
              id: resultValue
              visible: !root.capabilityExamplesVisible
              anchors.left: resultColorSwatch.visible ? resultColorSwatch.right : parent.left
              anchors.leftMargin: resultColorSwatch.visible ? Style.spacing.md : 0
              anchors.right: rateMetadata.visible ? rateMetadata.left : copyResultHint.left
              anchors.rightMargin: Style.spacing.md
              anchors.verticalCenter: parent.verticalCenter
              text: root.result.length > 0 ? root.displayResult
                : (root.errorText.length > 0 ? CalcModel.singleLine(root.errorText) : "…")
              color: root.errorText.length > 0 ? root.urgent
                : (root.result.length > 0 ? root.accent : root.foreground)
              opacity: root.result.length > 0 || root.errorText.length > 0 ? 1 : 0.36
              font.family: root.fontFamily
              font.pixelSize: root.result.length === 0 ? Style.font.heading
                : (root.displayResult.length > 42
                ? Math.round(Style.font.heading * 1.15)
                : Math.round(Style.font.heading * 1.5))
              font.weight: root.result.length > 0 ? Font.Bold : Font.Normal
              horizontalAlignment: Text.AlignLeft
              elide: Text.ElideRight
            }

            Row {
              id: capabilityExampleRow
              visible: root.capabilityExamplesVisible
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(8)

              PlainText {
                text: "Try"
                color: root.foreground
                opacity: 0.42
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
                font.weight: Font.DemiBold
              }

              Repeater {
                model: root.capabilityExamples

                delegate: PlainText {
                  id: capabilityExample
                  required property int index
                  required property string modelData
                  text: (index > 0 ? "·  " : "") + modelData
                  color: root.foreground
                  opacity: 0.66
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                }
              }
            }

            Repeater {
              id: quattroMotif
              model: 4

              delegate: Rectangle {
                id: quattroSpark
                required property int index
                readonly property real phase: root.settings.reducedMotion ? 1
                  : Math.max(0, Math.min(1,
                    (root.easterEggProgress - index * 0.07) / 0.79))
                readonly property real angle: index * Math.PI / 2 - Math.PI / 4
                width: Style.space(5)
                height: width
                radius: width / 2
                x: resultContent.motifCenterX
                  + Math.cos(angle) * Style.space(31) * phase - width / 2
                y: resultContent.motifCenterY
                  + Math.sin(angle) * Style.space(23) * phase - height / 2
                color: root.accent
                opacity: root.quattroEasterEggActive
                  ? (root.settings.reducedMotion ? 0.5
                    : Math.sin(phase * Math.PI) * 0.78) : 0
                scale: 0.45 + phase * 0.7
                z: 2
              }
            }

            Rectangle {
              id: eulerOrbit
              readonly property real angle: root.settings.reducedMotion ? -Math.PI / 4
                : root.easterEggProgress * Math.PI * 2 - Math.PI / 2
              width: Style.space(5)
              height: width
              radius: width / 2
              x: resultContent.motifCenterX + Math.cos(angle) * Style.space(35) - width / 2
              y: resultContent.motifCenterY + Math.sin(angle) * Style.space(21) - height / 2
              color: root.accent
              opacity: root.easterEggName === "euler"
                ? (root.settings.reducedMotion ? 0.52
                  : Math.sin(root.easterEggProgress * Math.PI) * 0.78) : 0
              z: 2
            }

            Repeater {
              id: fibonacciMotif
              model: 4

              delegate: Rectangle {
                id: fibonacciDot
                required property int index
                readonly property int sequenceValue: [1, 1, 2, 3][index]
                readonly property real phase: root.settings.reducedMotion ? 1
                  : Math.max(0, Math.min(1,
                    (root.easterEggProgress - index * 0.1) / 0.46))
                width: Style.space(3 + sequenceValue * 1.6)
                height: width
                radius: width / 2
                x: resultContent.motifCenterX - Style.space(29)
                  + index * Style.space(18) - width / 2
                y: resultContent.motifCenterY + Style.space(18) - height / 2
                color: root.accent
                opacity: root.easterEggName === "fibonacci"
                  ? (root.settings.reducedMotion ? 0.46
                    : Math.sin(phase * Math.PI) * 0.7) : 0
                scale: root.settings.reducedMotion ? 1 : 0.25 + phase * 0.75
                z: 2
              }
            }

            Repeater {
              id: gaussMotif
              model: 4

              delegate: Rectangle {
                id: gaussPair
                required property int index
                readonly property real progress: root.settings.reducedMotion
                  ? 1 : root.easterEggProgress
                readonly property real startOffset: [-58, -38, 38, 58][index]
                readonly property real endOffset: [-19, -7, 7, 19][index]
                readonly property real logicalOffset: startOffset
                  + (endOffset - startOffset) * progress
                readonly property real pixelOffset: logicalOffset < 0
                  ? -Style.space(-logicalOffset) : Style.space(logicalOffset)
                width: Style.space(8)
                height: Math.max(1, Style.space(2))
                radius: height / 2
                x: resultContent.motifCenterX + pixelOffset - width / 2
                y: resultContent.motifCenterY
                  + (index % 2 === 0 ? -Style.space(9) : Style.space(9)) - height / 2
                color: root.accent
                opacity: root.easterEggName === "gauss"
                  ? (root.settings.reducedMotion ? 0.48
                    : Math.sin(progress * Math.PI) * 0.72) : 0
                z: 2
              }
            }

            Repeater {
              id: ramanujanMotif
              model: 4

              delegate: PlainText {
                id: ramanujanCube
                required property int index
                readonly property real progress: root.settings.reducedMotion
                  ? 1 : root.easterEggProgress
                x: resultContent.motifCenterX - Style.space(29)
                  + index * Style.space(19) - width / 2
                y: resultContent.motifCenterY
                  + (index % 2 === 0 ? -Style.space(20) : Style.space(11)) - height / 2
                text: "³"
                color: root.accent
                opacity: root.easterEggName === "ramanujan"
                  ? (root.settings.reducedMotion ? 0.5
                    : Math.sin(progress * Math.PI) * 0.74) : 0
                rotation: root.settings.reducedMotion ? 0 : (progress - 0.5) * 70
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
                z: 2
              }
            }

            Repeater {
              id: dhhMotif
              model: 2

              delegate: Rectangle {
                id: dhhSignal
                required property int index
                readonly property real phase: root.settings.reducedMotion ? 1
                  : Math.max(0, Math.min(1,
                    (root.easterEggProgress - index * 0.13) / 0.72))
                width: Style.space(15 + phase * 34 + index * 8)
                height: width
                radius: width / 2
                x: resultContent.motifCenterX - width / 2
                y: resultContent.motifCenterY - height / 2
                color: "transparent"
                border.width: Math.max(1, Style.space(1))
                border.color: root.accent
                opacity: root.easterEggName === "dhh"
                  ? (root.settings.reducedMotion ? 0.28 - index * 0.06
                    : Math.sin(phase * Math.PI) * (0.56 - index * 0.1)) : 0
                z: 2
              }
            }

            MouseArea {
              anchors.fill: parent
              enabled: root.result.length > 0
              cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
              onClicked: root.submit("copy-close")
            }
          }
        }

        Item {
          id: taxReportPane
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: resultRow.bottom
          anchors.topMargin: Style.space(12)
          anchors.bottom: parent.bottom
          visible: root.taxReportVisible && !root.setupOpen

          Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: Math.max(1, Style.space(1))
            color: root.border
            opacity: 0.65
          }

          Row {
            id: taxSectionsRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: Style.space(10)
            anchors.bottom: taxReportFooter.top
            anchors.bottomMargin: Style.space(7)
            spacing: Style.space(10)
            property int sectionCount: root.taxReportAvailable
              ? root.resultReport.sections.length : 0

            Repeater {
              model: root.taxReportAvailable ? root.resultReport.sections : []

              delegate: Item {
                id: taxSection
                required property int index
                required property var modelData
                width: (taxSectionsRow.width
                  - taxSectionsRow.spacing * Math.max(0, taxSectionsRow.sectionCount - 1))
                  / Math.max(1, taxSectionsRow.sectionCount)
                height: taxSectionsRow.height

                Rectangle {
                  visible: taxSection.index > 0
                  anchors.left: parent.left
                  anchors.top: parent.top
                  anchors.bottom: parent.bottom
                  width: Math.max(1, Style.space(1))
                  color: root.border
                  opacity: 0.45
                }

                Column {
                  anchors.left: parent.left
                  anchors.leftMargin: taxSection.index > 0 ? Style.space(10) : 0
                  anchors.right: parent.right
                  anchors.top: parent.top
                  spacing: Style.space(3)

                  PlainText {
                    width: parent.width
                    text: String(taxSection.modelData.title || "")
                    color: root.accent
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                  }

                  Repeater {
                    model: taxSection.modelData.rows
                      ? taxSection.modelData.rows : []

                    delegate: Item {
                      id: taxReportRow
                      required property var modelData
                      width: taxSection.width - (taxSection.index > 0 ? Style.space(10) : 0)
                      height: Style.space(25)

                      PlainText {
                        anchors.left: parent.left
                        anchors.right: taxReportValue.left
                        anchors.rightMargin: Style.spacing.sm
                        anchors.verticalCenter: parent.verticalCenter
                        text: String(taxReportRow.modelData.label || "")
                        color: root.foreground
                        opacity: taxReportRow.modelData.emphasis ? 0.92 : 0.58
                        font.family: root.fontFamily
                        font.pixelSize: Style.font.caption
                        font.weight: taxReportRow.modelData.emphasis
                          ? Font.DemiBold : Font.Normal
                        elide: Text.ElideRight
                      }

                      PlainText {
                        id: taxReportValue
                        width: parent.width * 0.56
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: String(taxReportRow.modelData.value || "")
                        color: taxReportRow.modelData.emphasis ? root.accent : root.foreground
                        font.family: root.fontFamily
                        font.pixelSize: Style.font.body
                        font.weight: taxReportRow.modelData.emphasis ? Font.Bold : Font.Normal
                        horizontalAlignment: Text.AlignRight
                        elide: Text.ElideLeft
                      }

                      MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.copyText(taxReportRow.modelData.value, true)
                      }
                    }
                  }
                }
              }
            }
          }

          PlainText {
            id: taxReportFooter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            text: String(root.resultReport.assumption || "Standard taxable purchase")
              + (root.resultReport.reviewedOn
                ? " · rates reviewed " + String(root.resultReport.reviewedOn) : "")
            color: root.foreground
            opacity: 0.42
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
          }
        }

        Item {
          id: historyPane
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: resultRow.bottom
          anchors.topMargin: Style.space(12)
          anchors.bottom: parent.bottom
          visible: root.historyOpen && !root.setupOpen

          Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: Math.max(1, Style.space(1))
            color: root.border
            opacity: 0.65
          }

          PlainText {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: Style.space(16)
            visible: root.displayHistory.length === 0
            text: root.historyQuery ? "No matching calculations"
              : (root.settings.historyMode === "session" ? "No calculations this session" : "No calculation history")
            color: root.foreground
            opacity: 0.5
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
          }

          Rectangle {
            id: historySearch
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: Style.space(8)
            height: Style.space(34)
            radius: Math.max(3, root.cornerRadius - Style.space(4))
            color: Util.alpha(root.foreground, 0.055)

            PlainText {
              anchors.left: parent.left
              anchors.leftMargin: Style.space(10)
              anchors.verticalCenter: parent.verticalCenter
              visible: root.historyQuery.length === 0
              text: "Search history…"
              color: root.foreground
              opacity: 0.38
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
            }

            GuardedInput {
              id: historySearchInput
              anchors.fill: parent
              anchors.leftMargin: Style.space(10)
              anchors.rightMargin: Style.space(10)

              value: root.historyQuery
              color: root.foreground
              selectionColor: Style.selectionFill
              selectedTextColor: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
              onEdited: function(value) {
                root.historyQuery = value
                root.selectedHistoryIndex = root.displayHistory.length > 0 ? 0 : -1
              }
              onPasteRequested: function(primary, capacity, serial) {
                root.beginPaste(historySearchInput, primary, capacity, serial)
              }
              onRejected: function(message) { root.statusText = message }
              onShortcutPressed: function(event) {
                if (root.handleInputKey(event)) event.accepted = true
              }
            }
          }

          ListView {
            id: historyList
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: historySearch.bottom
            anchors.topMargin: Style.space(5)
            anchors.bottom: historyHelp.top
            clip: true
            spacing: Style.space(2)
            model: root.displayHistory
            currentIndex: root.selectedHistoryIndex
            visible: root.displayHistory.length > 0

            delegate: Rectangle {
              id: historyRow
              required property int index
              required property var modelData
              width: historyList.width
              height: Style.space(40)
              radius: Math.max(0, root.cornerRadius - Style.space(3))
              color: index === root.selectedHistoryIndex ? Util.alpha(root.accent, 0.13) : "transparent"

              PlainText {
                id: pinMark
                anchors.left: parent.left
                anchors.leftMargin: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                text: historyRow.modelData.pinned ? "◆" : ""
                color: root.accent
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
              }

              PlainText {
                anchors.left: parent.left
                anchors.leftMargin: historyRow.modelData.pinned ? Style.space(28) : Style.space(10)
                anchors.right: rowResult.left
                anchors.rightMargin: Style.spacing.md
                anchors.verticalCenter: parent.verticalCenter
                text: historyRow.modelData.expression
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
                elide: Text.ElideRight
              }

              PlainText {
                id: rowResult
                width: parent.width * 0.42
                anchors.right: parent.right
                anchors.rightMargin: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                text: CalcModel.singleLine(historyRow.modelData.result)
                color: root.accent
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideLeft
              }

              MouseArea {
                id: historyMouse
                anchors.fill: parent
                hoverEnabled: true
                onPositionChanged: function(mouse) { if (root.pointerMoved(historyMouse, mouse)) root.selectedHistoryIndex = historyRow.index }
                onClicked: {
                  root.selectedHistoryIndex = historyRow.index
                  root.recallSelectedHistory()
                }
              }
            }
          }

          PlainText {
            id: historyHelp
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            text: "↑↓ select   Enter recall   Ctrl+P pin   Delete remove"
            color: root.foreground
            opacity: 0.42
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
          }
        }

        Item {
          id: detailPane
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: resultRow.bottom
          anchors.topMargin: Style.space(12)
          anchors.bottom: parent.bottom
          visible: root.detailOpen && !root.setupOpen

          Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: Math.max(1, Style.space(1))
            color: root.border
            opacity: 0.65
          }

          Flickable {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: Style.space(12)
            anchors.bottom: detailHelp.top
            anchors.bottomMargin: Style.space(6)
            clip: true
            contentWidth: width
            contentHeight: detailText.implicitHeight

            TextEdit {
              id: detailText
              width: parent.width
              readOnly: true
              selectByMouse: true
              wrapMode: TextEdit.Wrap
              textFormat: TextEdit.PlainText
              text: root.errorText || (root.result
                ? (root.resultKind === "tax" && root.resultReport.detailText
                  ? String(root.resultReport.detailText)
                  : root.result
                    + (root.resultNote || root.rateSummary
                      ? "\n\n" + (root.resultNote || root.rateSummary) : ""))
                : "")
              color: root.errorText ? root.urgent : root.foreground
              selectionColor: Style.selectionFill
              selectedTextColor: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
            }
          }

          PlainText {
            id: detailHelp
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            text: root.transformActive
              ? "Alt+Enter collapse   Enter replace selection   Ctrl+Enter copy result"
              : "Alt+Enter collapse   Enter copy result   Shift+Enter copy equation"
            color: root.foreground
            opacity: 0.42
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
          }
        }

        Item {
          id: actionPane
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: resultRow.bottom
          anchors.topMargin: Style.space(12)
          anchors.bottom: parent.bottom
          visible: root.actionMenuOpen && !root.setupOpen

          Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: Math.max(1, Style.space(1))
            color: root.border
            opacity: 0.65
          }

          ListView {
            id: actionList
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: Style.space(7)
            anchors.bottom: actionHelp.top
            clip: true
            spacing: Style.space(2)
            model: root.actionItems
            currentIndex: root.selectedActionIndex

            delegate: Rectangle {
              id: actionRow
              required property int index
              required property var modelData
              width: actionList.width
              height: Style.space(40)
              radius: Math.max(0, root.cornerRadius - Style.space(3))
              color: index === root.selectedActionIndex
                ? Util.alpha(root.accent, 0.13) : "transparent"
              opacity: actionRow.modelData.enabled === false ? 0.46 : 1

              PlainText {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(10)
                anchors.right: actionValue.left
                anchors.rightMargin: Style.spacing.md
                anchors.verticalCenter: parent.verticalCenter
                text: actionRow.modelData.label
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
                elide: Text.ElideRight
              }

              PlainText {
                id: actionValue
                width: parent.width * 0.42
                anchors.right: parent.right
                anchors.rightMargin: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                text: actionRow.modelData.value || ""
                color: root.accent
                opacity: text ? 0.78 : 0
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideLeft
              }

              MouseArea {
                id: actionMouse
                anchors.fill: parent
                hoverEnabled: true
                onPositionChanged: function(mouse) { if (root.pointerMoved(actionMouse, mouse)) root.selectedActionIndex = actionRow.index }
                onClicked: {
                  root.selectedActionIndex = actionRow.index
                  root.executeSelectedAction()
                }
              }
            }
          }

          PlainText {
            id: actionHelp
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            text: "↑↓ select   Enter run   Escape close actions"
            color: root.foreground
            opacity: 0.42
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
          }
        }

        Item {
          id: preferencesPane
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: resultRow.bottom
          anchors.topMargin: Style.space(12)
          anchors.bottom: parent.bottom
          visible: root.preferencesOpen && !root.setupOpen

          Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: Math.max(1, Style.space(1))
            color: root.border
            opacity: 0.65
          }

          PlainText {
            id: preferencesTitle
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.topMargin: Style.space(10)
            text: "Preferences"
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.title
            font.weight: Font.DemiBold
          }

          ListView {
            id: preferencesList
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: preferencesTitle.bottom
            anchors.topMargin: Style.space(7)
            anchors.bottom: preferencesHelp.top
            clip: true
            interactive: true
            spacing: Style.space(2)
            model: root.preferenceItems
            currentIndex: root.selectedPreferenceIndex
            onCurrentIndexChanged: {
              if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
            }

            delegate: Rectangle {
              id: preferenceRow
              required property int index
              required property var modelData
              width: preferencesList.width
              height: Style.space(40)
              radius: Math.max(0, root.cornerRadius - Style.space(3))
              color: index === root.selectedPreferenceIndex
                ? Util.alpha(root.accent, 0.13) : "transparent"

              PlainText {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(10)
                anchors.right: preferenceValue.left
                anchors.rightMargin: Style.spacing.md
                anchors.verticalCenter: parent.verticalCenter
                text: preferenceRow.modelData.label
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
                elide: Text.ElideRight
              }

              PlainText {
                id: preferenceValue
                anchors.right: parent.right
                anchors.rightMargin: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                text: "‹  " + preferenceRow.modelData.value + "  ›"
                color: root.accent
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
              }

              MouseArea {
                id: preferenceMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPositionChanged: function(mouse) { if (root.pointerMoved(preferenceMouse, mouse)) root.selectedPreferenceIndex = preferenceRow.index }
                onClicked: {
                  root.selectedPreferenceIndex = preferenceRow.index
                  root.adjustPreference(1)
                }
              }
            }
          }

          PlainText {
            id: preferencesHelp
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            text: "↑↓ select   ←→ change   Ctrl+, close   Tax uses the standard taxable rate"
            color: root.foreground
            opacity: 0.42
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
          }
        }

        Item {
          id: shortcutHelpPane
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: resultRow.bottom
          anchors.topMargin: Style.space(12)
          anchors.bottom: parent.bottom
          visible: root.helpOpen && !root.setupOpen

          Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: Math.max(1, Style.space(1))
            color: root.border
            opacity: 0.65
          }

          PlainText {
            id: shortcutHelpTitle
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.topMargin: Style.space(10)
            text: "Keyboard shortcuts"
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.title
            font.weight: Font.DemiBold
          }

          ListView {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: shortcutHelpTitle.bottom
            anchors.topMargin: Style.space(7)
            anchors.bottom: shortcutHelpFooter.top
            interactive: false
            spacing: Style.space(1)
            model: root.shortcutItems

            delegate: Item {
              id: shortcutRow
              required property var modelData
              width: ListView.view.width
              height: Style.space(28)

              PlainText {
                width: parent.width * 0.28
                anchors.left: parent.left
                anchors.leftMargin: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                text: shortcutRow.modelData.keys
                color: root.accent
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
                font.weight: Font.DemiBold
              }

              PlainText {
                anchors.left: parent.left
                anchors.leftMargin: parent.width * 0.31
                anchors.right: parent.right
                anchors.rightMargin: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                text: shortcutRow.modelData.label
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
                elide: Text.ElideRight
              }
            }
          }

          PlainText {
            id: shortcutHelpFooter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            text: "Some names calculate too · Ctrl+? or Escape closes this guide"
            color: root.foreground
            opacity: 0.42
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
          }
        }

        ConfirmDialog {
          id: clearConfirm
          anchors.fill: parent
          opened: root.clearConfirmOpen
          z: 20
          message: "Delete all OmaQuickCalc history?"
          confirmText: "Delete"
          background: root.cardBackground
          foreground: root.foreground
          scrim: root.scrim
          selectedBackground: Util.alpha(root.accent, 0.13)
          selectedText: root.accent
          fontFamily: root.fontFamily
          cornerRadius: root.cornerRadius
          onCanceled: {
            root.clearConfirmOpen = false
            expressionInput.forceActiveFocus()
          }
          onConfirmed: root.confirmClearHistory()
        }
      }
    }
  }
}
