import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "FallbackEngine.js" as FallbackEngine

// Bar button + split-gutter quick-calc popup. Evaluates locally via
// FallbackEngine.js for zero-lag gutter alignment and probes `numbrero`
// to toggle Open App vs Get Full App.
Panel {
  id: root
  moduleName: "io.github.joonsp.numbrero"
  ipcTarget: "io.github.joonsp.numbrero"
  manageIpc: false

  readonly property color foreground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color dim: Qt.darker(foreground, 1.5)
  readonly property color accent: Commons.Color.accent
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  readonly property int precision: {
    var raw = Number(setting("precision", 6))
    if (raw === 2 || raw === 4 || raw === 6 || raw === 8) return raw
    return 6
  }

  property string scratchText:
    "# Pantry\n" +
    "apples = 3\n" +
    "oranges = 5\n" +
    "fruits = apples + oranges\n" +
    "\n" +
    "# Discount & Units\n" +
    "subtotal = $148.50\n" +
    "20% off subtotal\n" +
    "5 km in mi\n" +
    "255 in hex"

  property var lineResults: []
  property var varChips: []
  property bool appInstalled: false
  property bool appChecked: false
  property string copiedBanner: ""
  property int layoutRev: 0

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  function persistSettings(values) {
    var entry = { id: root.moduleName }
    for (var existing in root.settings) if (existing !== "id") entry[existing] = root.settings[existing]
    for (var key in values) {
      if (values[key] === undefined) delete entry[key]
      else entry[key] = values[key]
    }
    root.settings = entry
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
  }

  function cyclePrecision() {
    var cur = root.precision
    var next = cur < 4 ? 4 : (cur < 6 ? 6 : (cur < 8 ? 8 : 2))
    persistSettings({ precision: next })
    runEvaluation()
  }

  function runEvaluation() {
    var bounded = scratchText.length > 8192 ? scratchText.slice(0, 8192) : scratchText
    var parsed = FallbackEngine.evaluate(bounded, root.precision)

    var nextLines = []
    var limit = Math.min(parsed.lines.length, 120)
    for (var i = 0; i < limit; i++) {
      var row = parsed.lines[i]
      nextLines.push({
        line: Number(row.line || (i + 1)),
        charOffset: Number(row.charOffset || 0),
        kind: String(row.kind || "empty"),
        result: typeof row.result === "string" ? row.result.slice(0, 64) : "",
        error: typeof row.error === "string" ? row.error.slice(0, 120) : ""
      })
    }

    var nextVars = []
    var keys = Object.keys(parsed.variables || {})
    var vLimit = Math.min(keys.length, 24)
    for (var k = 0; k < vLimit; k++) {
      var name = String(keys[k]).slice(0, 48)
      var val = String(parsed.variables[keys[k]]).slice(0, 64)
      nextVars.push({ name: name, value: val })
    }

    lineResults = nextLines
    varChips = nextVars
    layoutRev += 1
  }

  function probeDesktopApp() {
    if (probeProc.running) return
    probeProc.sawExited = false
    probeProc.command = ["numbrero", "--version"]
    probeProc.running = true
  }

  function openDesktopApp() {
    root.close()
    Quickshell.execDetached(["numbrero"])
  }

  function openRepoPage() {
    root.close()
    Quickshell.execDetached(["xdg-open", "https://github.com/joonsp/numbrero"])
  }

  function copyValue(valueText, customBanner) {
    if (!valueText || valueText.length === 0)
      return
    Quickshell.execDetached(["wl-copy", String(valueText)])
    copiedBanner = customBanner || strings.t("copied")
    copiedResetTimer.restart()
  }

  function copyAllWithResults() {
    var bounded = scratchText.length > 8192 ? scratchText.slice(0, 8192) : scratchText
    var formatted = FallbackEngine.formatSheetWithResults(bounded, root.precision)
    copyValue(formatted, strings.t("copiedAll"))
  }

  function lineY(editorItem, charOffset, rev) {
    void(rev)
    if (!editorItem) return 0
    var pos = Math.max(0, Math.min(charOffset, editorItem.length))
    return editorItem.positionToRectangle(pos).y
  }

  function lineHeight(editorItem, charOffset, rev) {
    void(rev)
    if (!editorItem) return Style.space(20)
    var pos = Math.max(0, Math.min(charOffset, editorItem.length))
    return Math.max(Style.space(20), editorItem.positionToRectangle(pos).height)
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  onPrecisionChanged: if (opened) runEvaluation()

  onOpenedChanged: {
    if (opened) {
      panel.ensureContent()
      probeDesktopApp()
      runEvaluation()
      Qt.callLater(function() {
        root.layoutRev += 1
        if (panel.loadedContent && panel.loadedContent.scratchInput)
          panel.loadedContent.scratchInput.forceActiveFocus()
      })
    }
  }

  Timer {
    id: copiedResetTimer
    interval: 1600
    repeat: false
    onTriggered: root.copiedBanner = ""
  }

  Process {
    id: probeProc
    property bool sawExited: false
    onExited: function(code) {
      probeProc.sawExited = true
      root.appInstalled = (code === 0)
      root.appChecked = true
    }
    onRunningChanged: {
      if (!running && !sawExited) {
        root.appInstalled = false
        root.appChecked = true
      }
    }
  }

  ShellIpc {
    target: "io.github.joonsp.numbrero"

    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    tooltipText: strings.t("tooltip")
    iconComponent: Component {
      SombreroIcon {
        color: root.barForeground
        iconSize: Style.bar.iconSize
      }
    }
    onPressed: function(b) {
      if (b === Qt.RightButton) {
        if (!root.appChecked || root.appInstalled) root.openDesktopApp()
        else root.openRepoPage()
      } else {
        root.toggle()
      }
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent ? panel.loadedContent.scratchInput : panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(480))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      id: keyCatcher
      property alias scratchInput: scratchInput
      anchors.fill: parent
      implicitHeight: col.implicitHeight
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Column {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Style.space(10)

        // Header
        Item {
          width: parent.width
          implicitHeight: Math.max(titleRow.implicitHeight, headerActions.implicitHeight)

          Row {
            id: titleRow
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(8)

            SombreroIcon {
              color: root.foreground
              iconSize: Style.space(18)
              anchors.verticalCenter: parent.verticalCenter
            }

            Text {
              textFormat: Text.PlainText
              text: strings.t("title")
              font.family: root.fontFamily
              font.pixelSize: Style.font.subtitle
              font.weight: Font.DemiBold
              color: root.foreground
              anchors.verticalCenter: parent.verticalCenter
            }

            Text {
              textFormat: Text.PlainText
              text: root.copiedBanner
              opacity: root.copiedBanner.length > 0 ? 1 : 0
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              color: root.accent
              anchors.verticalCenter: parent.verticalCenter
              Behavior on opacity {
                NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic }
              }
            }
          }

          Row {
            id: headerActions
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(6)

            Button {
              text: strings.t("copyAll")
              onClicked: root.copyAllWithResults()
            }

            Button {
              text: (root.appChecked && !root.appInstalled) ? strings.t("getApp") : strings.t("openApp")
              onClicked: {
                if (root.appChecked && !root.appInstalled) root.openRepoPage()
                else root.openDesktopApp()
              }
            }
          }
        }

        // Split REPL worksheet + live aligned results gutter
        BorderSurface {
          width: parent.width
          implicitHeight: Math.max(Style.space(180), Math.min(Style.space(340), scratchInput.contentHeight + Style.space(24)))
          color: Qt.rgba(0, 0, 0, 0.28)
          radius: Style.cornerRadius
          borderSpec: Border.controlSpec("normal", root.foreground, root.accent)

          Flickable {
            id: sheetFlick
            anchors.fill: parent
            anchors.margins: Style.space(2)
            clip: true
            contentWidth: width
            contentHeight: Math.max(height, scratchInput.contentHeight + Style.space(20))
            boundsBehavior: Flickable.StopAtBounds

            readonly property int gutterWidth: Math.max(Style.space(120), Math.round(width * 0.34))

            // Active cursor line highlight across both panes
            Rectangle {
              x: 0
              y: scratchInput.y + scratchInput.cursorRectangle.y
              width: sheetFlick.width
              height: Math.max(Style.space(20), scratchInput.cursorRectangle.height)
              color: Qt.rgba(1, 1, 1, 0.04)
              visible: scratchInput.activeFocus
            }

            // Vertical hairline separator
            Rectangle {
              x: sheetFlick.width - sheetFlick.gutterWidth
              y: 0
              width: 1
              height: sheetFlick.contentHeight
              color: Qt.rgba(1, 1, 1, 0.08)
            }

            // Left pane: plain-text math scratchpad
            TextEdit {
              id: scratchInput
              x: Style.space(10)
              y: Style.space(8)
              width: Math.max(Style.space(120), sheetFlick.width - sheetFlick.gutterWidth - Style.space(18))
              height: Math.max(sheetFlick.height - Style.space(16), contentHeight)
              wrapMode: TextEdit.Wrap
              selectByMouse: true
              text: root.scratchText
              color: root.foreground
              selectionColor: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.25)
              selectedTextColor: root.foreground
              font.family: "monospace"
              font.pixelSize: Style.font.body

              function ensureCursorVisible() {
                var rect = cursorRectangle
                var top = y + rect.y
                var bottom = top + rect.height
                if (top < sheetFlick.contentY + Style.space(8))
                  sheetFlick.contentY = Math.max(0, top - Style.space(8))
                else if (bottom > sheetFlick.contentY + sheetFlick.height - Style.space(8))
                  sheetFlick.contentY = Math.max(0, bottom - sheetFlick.height + Style.space(8))
              }

              onTextChanged: {
                if (root.scratchText !== text) {
                  root.scratchText = text
                  root.runEvaluation()
                }
                root.layoutRev += 1
              }
              onWidthChanged: root.layoutRev += 1
              onContentHeightChanged: root.layoutRev += 1
              onCursorRectangleChanged: ensureCursorVisible()
              Keys.onEscapePressed: root.close()
            }

            // Right pane: aligned live results gutter
            Item {
              id: gutter
              x: sheetFlick.width - sheetFlick.gutterWidth + 1
              y: scratchInput.y
              width: sheetFlick.gutterWidth - 1
              height: scratchInput.height

              Repeater {
                model: root.lineResults

                Item {
                  required property var modelData
                  readonly property bool hasResult: modelData.result.length > 0
                  readonly property bool hasError: modelData.error.length > 0

                  x: 0
                  y: root.lineY(scratchInput, modelData.charOffset, root.layoutRev)
                  width: gutter.width
                  height: root.lineHeight(scratchInput, modelData.charOffset, root.layoutRev)

                  Rectangle {
                    anchors.fill: parent
                    anchors.leftMargin: Style.space(4)
                    anchors.rightMargin: Style.space(4)
                    radius: Style.cornerRadius
                    color: rowHover.hovered && hasResult ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
                  }

                  Text {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: Style.space(8)
                    anchors.rightMargin: Style.space(10)
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: hasError ? modelData.error : modelData.result
                    font.family: "monospace"
                    font.pixelSize: Style.font.body
                    font.weight: modelData.kind === "expression" ? Font.Medium : Font.Normal
                    color: hasError ? (bar ? bar.urgent : "#F87171")
                         : (modelData.kind === "assignment"
                            ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.85)
                            : root.accent)
                  }

                  HoverHandler { id: rowHover }

                  MouseArea {
                    anchors.fill: parent
                    enabled: hasResult
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.copyValue(modelData.result)
                  }
                }
              }
            }
          }
        }

        // Variable chips strip
        Flow {
          width: parent.width
          spacing: Style.space(6)
          visible: root.varChips.length > 0

          Repeater {
            model: root.varChips

            BorderSurface {
              required property var modelData
              implicitWidth: chipText.implicitWidth + Style.space(12)
              implicitHeight: Style.space(22)
              color: Qt.rgba(1, 1, 1, 0.05)
              radius: Style.cornerRadius
              borderSpec: Border.controlSpec("normal", root.foreground, root.accent)

              Text {
                id: chipText
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: modelData.name + " = " + modelData.value
                font.family: "monospace"
                font.pixelSize: Style.font.caption
                color: root.foreground
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.copyValue(modelData.value)
              }
            }
          }
        }

        // Footer: line/variable counts or standalone hint + precision toggle
        Item {
          width: parent.width
          implicitHeight: Math.max(footerInfo.implicitHeight, precBtn.implicitHeight)

          Text {
            id: footerInfo
            anchors.left: parent.left
            anchors.right: precBtn.left
            anchors.rightMargin: Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            textFormat: Text.PlainText
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            color: root.dim
            text: (root.appChecked && !root.appInstalled)
              ? strings.t("standaloneHint")
              : (strings.tn("linesCount", root.lineResults.length).arg(Commons.I18n.formatNumber(root.lineResults.length))
                 + "  ·  "
                 + strings.tn("varsCount", root.varChips.length).arg(Commons.I18n.formatNumber(root.varChips.length)))
          }

          Button {
            id: precBtn
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "." + Commons.I18n.formatNumber(root.precision)
            tooltipText: strings.t("decimals").arg(Commons.I18n.formatNumber(root.precision))
            horizontalPadding: Style.space(8)
            verticalPadding: Style.space(3)
            fontSize: Style.font.caption
            onClicked: root.cyclePrecision()
          }
        }
      }
    }
  }
}
