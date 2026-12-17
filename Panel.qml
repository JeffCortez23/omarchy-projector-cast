import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Ui
import qs.Commons
import qs.Commons as Commons
import "I18n.js" as I18n

Panel {
  id: root
  moduleName: "io.github.jeffcortez23.omarchy-projector-cast"
  ipcTarget: "io.github.jeffcortez23.omarchy-projector-cast"
  manageIpc: true

  readonly property string binDir: Qt.resolvedUrl("bin/").toString().replace(/^file:\/\//, "")
  function bin(name) { return binDir + name }

  // Idioma (auto detectado del sistema o seleccionable)
  property string selectedLang: "auto"
  readonly property string activeLang: selectedLang === "auto" ? I18n.detectLang() : selectedLang

  function t(key) {
    return I18n.tr(key, root.activeLang)
  }

  // Estado del backend
  property bool gndInstalled: true
  property bool gndRunning: false
  property string primaryMonitor: "eDP-1"
  property string currentResolution: "1920x1080@60"
  property string currentScale: "1"
  property string nativeResolution: "1920x1080@60"
  property string nativeScale: "1"
  property bool p2pSupported: true
  property string p2pInterface: "wlp1s0"
  property string wifiBand: "Unknown"
  property bool portalOk: true
  property bool presentationMode: false
  property var monitors: []
  property string selectedMonitor: ""
  property var firewallState: ({ ufwActive: false, firewallOk: true })

  // Categorías de Presets organizados por Relaciones de Aspecto en orden ascendente
  readonly property var resolutionCategories: [
    {
      titleKey: "cat16x9",
      presets: [
        { label: "720p HD", mode: "1280x720@60", scale: "1", descKey: "res720pDesc" },
        { label: "1080p", mode: "1920x1080@60", scale: "1", descKey: "res1080pDesc" },
        { label: "2K QHD", mode: "2560x1440@60", scale: "1.25", descKey: "res2kDesc" },
        { label: "4K UHD (2x)", mode: "3840x2160@60", scale: "2", descKey: "res4kDesc" },
        { label: "5K UHD (2x)", mode: "5120x2880@60", scale: "2", descKey: "res5kDesc" }
      ]
    },
    {
      titleKey: "cat16x10",
      presets: [
        { label: "WXGA (Epson)", mode: "1280x800@60", scale: "1", descKey: "resWxgaDesc" },
        { label: "WUXGA (16:10)", mode: "1920x1200@60", scale: "1", descKey: "resWuxgaDesc" },
        { label: "WQXGA (2K)", mode: "2560x1600@60", scale: "1.25", descKey: "resWqxgaDesc" },
        { label: "2.8K OLED", mode: "2880x1800@60", scale: "1.5", descKey: "res28kDesc" },
        { label: "3.2K OLED", mode: "3200x2000@60", scale: "1.6", descKey: "res32kDesc" }
      ]
    },
    {
      titleKey: "catUltrawide",
      presets: [
        { label: "3K (3:2)", mode: "3000x2000@60", scale: "1.5", descKey: "res3kDesc" },
        { label: "UW-FHD (21:9)", mode: "2560x1080@60", scale: "1", descKey: "resUwFhdDesc" },
        { label: "UW-QHD (21:9)", mode: "3440x1440@60", scale: "1.25", descKey: "resUwQhdDesc" },
        { label: "Super UW (32:9)", mode: "5120x1440@60", scale: "1.25", descKey: "resSuperUwDesc" }
      ]
    },
    {
      titleKey: "catClassic",
      presets: [
        { label: "XGA (4:3)", mode: "1024x768@60", scale: "1", descKey: "resXgaDesc" },
        { label: "SXGA (5:4)", mode: "1280x1024@60", scale: "1", descKey: "resSxgaDesc" }
      ]
    }
  ]

  function refresh() {
    if (!statusProc.running) statusProc.running = true
  }

  function runAction(command) {
    if (actionProc.running) return
    actionProc.command = command
    actionProc.running = true
  }

  function launchGND() {
    runAction([bin("omarchy-projector-helper"), "launch"])
  }

  function stopGND() {
    runAction([bin("omarchy-projector-helper"), "stop"])
  }

  function togglePresentationMode() {
    runAction([bin("omarchy-projector-helper"), "toggle-presentation-mode"])
  }

  function setResolution(mode, scale) {
    var cleanMode = String(mode || "").trim()
    var cleanScale = String(scale || "1").trim()
    var cleanMon = String(root.selectedMonitor || root.primaryMonitor || "").trim()

    // Strict client-side validation against injection
    if (!/^[0-9]{3,5}x[0-9]{3,5}(@[0-9]{1,3}(\.[0-9]+)?)?$/.test(cleanMode)) {
      return
    }
    if (!/^[0-9]+(\.[0-9]{1,2})?$/.test(cleanScale)) {
      cleanScale = "1"
    }

    if (cleanMon) {
      runAction([bin("omarchy-projector-helper"), "set-res", cleanMode, cleanScale, cleanMon])
    } else {
      runAction([bin("omarchy-projector-helper"), "set-res", cleanMode, cleanScale])
    }
  }

  function resetResolution() {
    var cleanMon = String(root.selectedMonitor || root.primaryMonitor || "").trim()
    if (cleanMon) {
      runAction([bin("omarchy-projector-helper"), "reset-res", cleanMon])
    } else {
      runAction([bin("omarchy-projector-helper"), "reset-res"])
    }
  }

  function fixFirewall() {
    runAction([bin("omarchy-projector-helper"), "copy-firewall-cmd"])
  }

  Component.onCompleted: root.refresh()
  onOpenedChanged: if (opened) root.refresh()

  Timer {
    interval: 2000
    running: root.opened || root.gndRunning
    repeat: true
    onTriggered: root.refresh()
  }

  Process {
    id: statusProc
    command: [bin("omarchy-projector-helper"), "status"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var res = JSON.parse(String(text || "{}"))
          root.gndInstalled = res.gndInstalled !== undefined ? !!res.gndInstalled : true
          root.gndRunning = !!res.gndRunning
          root.primaryMonitor = res.primaryMonitor || "eDP-1"
          root.currentResolution = res.currentResolution || "1920x1080@60"
          root.currentScale = res.currentScale ? String(res.currentScale) : "1"
          root.nativeResolution = res.nativeResolution || "1920x1080@60"
          root.nativeScale = res.nativeScale ? String(res.nativeScale) : "1"
          root.p2pSupported = res.p2pSupported !== undefined ? !!res.p2pSupported : true
          root.p2pInterface = res.p2pInterface || "wlp1s0"
          root.wifiBand = res.wifiBand || "Unknown"
          root.portalOk = res.portalOk !== undefined ? !!res.portalOk : true
          root.presentationMode = !!res.presentationMode
          root.monitors = Array.isArray(res.monitors) ? res.monitors : []
          if (res.firewall) root.firewallState = res.firewall
        } catch (e) {
          // Ignorar errores transitorios
        }
      }
    }
  }

  Process {
    id: actionProc
    onExited: settleTimer.restart()
  }

  Timer {
    id: settleTimer
    interval: 400
    onTriggered: root.refresh()
  }

  readonly property bool vertical: root.bar ? root.bar.vertical : false
  readonly property int barSize: root.bar && root.bar.barSize > 0
    ? root.bar.barSize
    : (root.vertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal)

  implicitWidth: root.vertical ? root.barSize : button.implicitWidth
  implicitHeight: root.vertical ? button.implicitHeight : root.barSize

  // Botón distintivo de Cast en la Barra Superior de Omarchy
  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.gndRunning ? "󰄙" : (root.presentationMode ? "🛡️" : "󰄘")
    foreground: root.gndRunning ? Commons.Color.accent : (root.presentationMode ? Commons.Color.accent : (root.bar ? root.bar.foreground : Commons.Color.foreground))
    tooltipText: root.gndRunning ? root.t("tooltipCasting") : (root.presentationMode ? root.t("presentationMode") + " (" + root.t("active") + ")" : root.t("tooltipIdle"))
    onPressed: function(b) {
      if (b === Qt.RightButton) {
        if (root.gndRunning) {
          root.stopGND()
        } else {
          root.resetResolution()
        }
      } else {
        root.toggle()
      }
    }
  }

  // Panel desplegable
  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    contentWidth: panel.fittedContentWidth(Style.space(520))
    contentHeight: panel.fittedContentHeight(panelColumn.implicitHeight)

    Column {
      id: panelColumn
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      spacing: Style.space(12)

      // ---------- Hero / Encabezado ----------
      PanelHero {
        title: root.t("title")
        meta: root.t("meta")
        detail: root.gndRunning ? root.t("statusCasting") : root.t("statusReady")
        foreground: root.bar ? root.bar.foreground : Commons.Color.foreground
        fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
        iconComponent: Component {
          Text {
            text: root.gndRunning ? "󰄙" : (root.presentationMode ? "🛡️" : "󰄘")
            color: root.gndRunning ? Commons.Color.accent : (root.presentationMode ? Commons.Color.accent : (root.bar ? root.bar.foreground : Commons.Color.foreground))
            font.family: root.bar ? root.bar.fontFamily : Style.font.family
            font.pixelSize: Style.font.display
          }
        }
        trailingControl: Component {
          Button {
            text: root.gndRunning ? root.t("btnStop") : root.t("btnMirror")
            iconText: root.gndRunning ? "󰓛" : "󰄘"
            bordered: true
            foreground: root.gndRunning ? Commons.Color.urgent : (root.bar ? root.bar.foreground : Commons.Color.foreground)
            fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
            onClicked: {
              if (root.gndRunning) {
                root.stopGND()
              } else {
                root.launchGND()
              }
            }
          }
        }
      }

      // Botón rápido de Modo Presentación (Anti-suspensión & No Molestar)
      Button {
        width: parent.width
        text: (root.presentationMode ? "🛡️ " : "☕ ") + root.t("presentationMode") + (root.presentationMode ? " (" + root.t("active") + ")" : "")
        tooltipText: root.t("presentationDesc")
        bordered: true
        active: root.presentationMode
        foreground: root.presentationMode ? Commons.Color.accent : (root.bar ? root.bar.foreground : Commons.Color.foreground)
        fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
        fontSize: Style.font.caption
        onClicked: root.togglePresentationMode()
      }

      // Aviso si falta instalar GNOME Network Displays
      Rectangle {
        visible: !root.gndInstalled
        width: parent.width
        height: Style.space(42)
        radius: Style.radius(6)
        color: Qt.rgba(1, 0.3, 0.2, 0.15)
        border.color: Commons.Color.urgent

        Row {
          anchors.fill: parent
          anchors.margins: Style.space(8)
          spacing: Style.space(8)

          Text {
            text: "⚠️"
            font.pixelSize: Style.font.body
            anchors.verticalCenter: parent.verticalCenter
          }

          Text {
            text: root.t("notInstalled")
            color: Commons.Color.urgent
            font.family: root.bar ? root.bar.fontFamily : Style.font.family
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
            anchors.verticalCenter: parent.verticalCenter
          }
        }
      }

      PanelSeparator { foreground: root.bar ? root.bar.foreground : Commons.Color.foreground }

      // ---------- Sección 1: Transmitir / Duplicar ----------
      PanelSectionHeader {
        text: root.t("secStream")
        foreground: root.bar ? root.bar.foreground : Commons.Color.foreground
        fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
      }

      Button {
        width: parent.width
        text: root.gndRunning ? root.t("btnFocusGND") : root.t("btnSearchMirror")
        iconText: "󰤨"
        bordered: true
        selected: true
        foreground: root.bar ? root.bar.foreground : Commons.Color.foreground
        fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
        onClicked: root.launchGND()
      }

      PanelSeparator { foreground: root.bar ? root.bar.foreground : Commons.Color.foreground }

      // ---------- Sección 2: Ajustar Resolución & Relación de Aspecto ----------
      PanelSectionHeader {
        text: root.t("secResolution")
        foreground: root.bar ? root.bar.foreground : Commons.Color.foreground
        fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
      }

      // Selector de Monitor de Destino (si hay múltiples pantallas conectadas)
      Row {
        visible: root.monitors.length > 1
        width: parent.width
        spacing: Style.space(6)

        Text {
          text: root.t("targetMonitor") + ":"
          color: root.bar ? root.bar.foreground : Commons.Color.foreground
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.caption
          font.bold: true
          anchors.verticalCenter: parent.verticalCenter
        }

        Repeater {
          model: root.monitors
          Button {
            required property var modelData
            text: modelData.name + (modelData.focused ? " ★" : "")
            bordered: true
            active: (root.selectedMonitor || root.primaryMonitor) === modelData.name
            foreground: ((root.selectedMonitor || root.primaryMonitor) === modelData.name) ? Commons.Color.accent : (root.bar ? root.bar.foreground : Commons.Color.foreground)
            fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
            fontSize: Style.font.caption
            onClicked: root.selectedMonitor = modelData.name
          }
        }
      }

      Text {
        width: parent.width
        text: root.t("resIntro")
        color: Qt.darker(root.bar ? root.bar.foreground : Commons.Color.foreground, 1.2)
        font.family: root.bar ? root.bar.fontFamily : Style.font.family
        font.pixelSize: Style.font.caption
        wrapMode: Text.WordWrap
      }

      // Categorías de Resoluciones
      Column {
        width: parent.width
        spacing: Style.space(10)

        Repeater {
          model: root.resolutionCategories
          Column {
            required property var modelData
            width: parent.width
            spacing: Style.space(4)

            Text {
              text: root.t(modelData.titleKey)
              color: root.bar ? root.bar.foreground : Commons.Color.foreground
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.caption
              font.bold: true
              opacity: 0.85
            }

            Flow {
              width: parent.width
              spacing: Style.space(6)

              Repeater {
                model: modelData.presets
                Button {
                  required property var modelData
                  text: modelData.label
                  tooltipText: root.t(modelData.descKey)
                  bordered: true
                  active: root.currentResolution.indexOf(modelData.mode.split("@")[0]) === 0
                  foreground: (root.currentResolution.indexOf(modelData.mode.split("@")[0]) === 0) ? Commons.Color.accent : (root.bar ? root.bar.foreground : Commons.Color.foreground)
                  fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
                  fontSize: Style.font.caption
                  onClicked: {
                    root.setResolution(modelData.mode, modelData.scale)
                  }
                }
              }
            }
          }
        }
      }

      // Input para Resolución Personalizada
      Column {
        width: parent.width
        spacing: Style.space(4)

        Text {
          text: "⚙️ " + root.t("secCustomRes")
          color: root.bar ? root.bar.foreground : Commons.Color.foreground
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.caption
          font.bold: true
          opacity: 0.85
        }

        Row {
          width: parent.width
          spacing: Style.space(6)

          Rectangle {
            height: Style.space(32)
            width: parent.width - scaleBox.width - customBtn.width - Style.space(12)
            radius: Style.radius(6)
            color: Qt.rgba(1, 1, 1, 0.07)
            border.color: customResInput.activeFocus ? Commons.Color.accent : Qt.rgba(1, 1, 1, 0.15)

            TextInput {
              id: customResInput
              anchors.fill: parent
              anchors.leftMargin: Style.space(8)
              anchors.rightMargin: Style.space(8)
              verticalAlignment: TextInput.AlignVCenter
              color: root.bar ? root.bar.foreground : Commons.Color.foreground
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.caption
              clip: true
              validator: RegularExpressionValidator {
                regularExpression: /^[0-9]{0,5}(x[0-9]{0,5}(@[0-9]{0,3}(\.[0-9]{0,2})?)?)?$/
              }

              Text {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                text: root.t("customResPlaceholder")
                color: Qt.rgba(1, 1, 1, 0.35)
                font.family: parent.font.family
                font.pixelSize: parent.font.pixelSize
                visible: !parent.text && !parent.activeFocus
              }
            }
          }

          Rectangle {
            id: scaleBox
            height: Style.space(32)
            width: Style.space(60)
            radius: Style.radius(6)
            color: Qt.rgba(1, 1, 1, 0.07)
            border.color: customScaleInput.activeFocus ? Commons.Color.accent : Qt.rgba(1, 1, 1, 0.15)

            TextInput {
              id: customScaleInput
              anchors.fill: parent
              anchors.leftMargin: Style.space(4)
              anchors.rightMargin: Style.space(4)
              verticalAlignment: TextInput.AlignVCenter
              horizontalAlignment: TextInput.AlignHCenter
              text: "1"
              color: root.bar ? root.bar.foreground : Commons.Color.foreground
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.caption
              clip: true
              validator: RegularExpressionValidator {
                regularExpression: /^[0-9]{0,2}(\.[0-9]{0,2})?$/
              }
            }
          }

          Button {
            id: customBtn
            text: root.t("btnApplyCustom")
            iconText: "󰄬"
            bordered: true
            foreground: Commons.Color.accent
            fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
            fontSize: Style.font.caption
            onClicked: {
              var modeVal = customResInput.text.trim()
              if (modeVal) {
                var scaleVal = customScaleInput.text.trim() || "1"
                root.setResolution(modeVal, scaleVal)
              }
            }
          }
        }
      }

      // Barra de estado de resolución actual y botón inteligente de restablecer nativa
      Row {
        spacing: Style.space(8)
        width: parent.width

        Text {
          text: root.t("currentMode") + ": " + root.currentResolution + " (" + root.t("scale") + " " + root.currentScale + "x)"
          color: Commons.Color.accent
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.caption
          font.bold: true
          anchors.verticalCenter: parent.verticalCenter
        }

        Item { width: Style.space(8); height: 1 }

        Button {
          text: root.t("btnResetNative") + " (" + root.nativeResolution.split("@")[0] + " " + root.nativeScale + "x)"
          iconText: "󰁯"
          bordered: true
          foreground: root.bar ? root.bar.foreground : Commons.Color.foreground
          fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
          fontSize: Style.font.caption
          onClicked: root.resetResolution()
        }
      }

      PanelSeparator { foreground: root.bar ? root.bar.foreground : Commons.Color.foreground }

      // ---------- Sección 3: Diagnóstico & Red ----------
      PanelSectionHeader {
        text: root.t("secStatus")
        foreground: root.bar ? root.bar.foreground : Commons.Color.foreground
        fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
      }

      // Wi-Fi Direct (P2P)
      Row {
        spacing: Style.space(8)
        Text {
          text: "• " + root.t("p2pLabel") + ":"
          color: root.bar ? root.bar.foreground : Commons.Color.foreground
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.caption
        }
        Text {
          text: root.p2pSupported ? root.t("supported") + " (" + root.p2pInterface + ") ✓" : root.t("notDetected") + " ✗"
          color: root.p2pSupported ? Commons.Color.accent : Commons.Color.urgent
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.caption
          font.bold: true
        }
      }

      // Banda Wi-Fi
      Row {
        spacing: Style.space(8)
        Text {
          text: "• " + root.t("wifiBandLabel") + ":"
          color: root.bar ? root.bar.foreground : Commons.Color.foreground
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.caption
        }
        Text {
          text: root.wifiBand === "5GHz" ? root.t("wifi5g") + " ✓" : (root.wifiBand === "2.4GHz" ? root.t("wifi24g") : root.wifiBand)
          color: root.wifiBand === "5GHz" ? Commons.Color.accent : (root.wifiBand === "2.4GHz" ? (Commons.Color.urgent || Commons.Color.accent) : (root.bar ? root.bar.foreground : Commons.Color.foreground))
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.caption
          font.bold: true
        }
      }

      // Portal ScreenCast
      Row {
        spacing: Style.space(8)
        Text {
          text: "• " + root.t("portalLabel") + ":"
          color: root.bar ? root.bar.foreground : Commons.Color.foreground
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.caption
        }
        Text {
          text: root.portalOk ? root.t("active") + " ✓" : root.t("notDetected") + " ✗"
          color: root.portalOk ? Commons.Color.accent : Commons.Color.urgent
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.caption
          font.bold: true
        }
      }

      // Firewall
      Row {
        spacing: Style.space(8)
        Text {
          text: "• " + root.t("firewallLabel") + ":"
          color: root.bar ? root.bar.foreground : Commons.Color.foreground
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.caption
        }
        Text {
          text: root.firewallState.firewallOk ? root.t("allowed") + " ✓" : root.t("blocked") + " ✗"
          color: root.firewallState.firewallOk ? Commons.Color.accent : Commons.Color.urgent
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.caption
          font.bold: true
        }
      }

      Button {
        visible: !root.firewallState.firewallOk
        text: root.t("btnFixFirewall")
        iconText: "󰒃"
        bordered: true
        foreground: Commons.Color.urgent
        fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
        onClicked: root.fixFirewall()
      }

      PanelSeparator { foreground: root.bar ? root.bar.foreground : Commons.Color.foreground }

      // ---------- Sección 4: Selector de Idioma ----------
      Flow {
        width: parent.width
        spacing: Style.space(4)

        Repeater {
          model: [
            { code: "auto", label: "🌐 Auto" },
            { code: "es", label: "ES" },
            { code: "en", label: "EN" },
            { code: "pt", label: "PT" },
            { code: "fr", label: "FR" },
            { code: "de", label: "DE" },
            { code: "zh", label: "中文" },
            { code: "ja", label: "日本語" },
            { code: "ko", label: "한국어" }
          ]

          Button {
            required property var modelData
            text: modelData.label
            bordered: true
            active: root.selectedLang === modelData.code
            foreground: root.selectedLang === modelData.code ? Commons.Color.accent : (root.bar ? root.bar.foreground : Commons.Color.foreground)
            fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
            fontSize: Style.font.caption
            onClicked: root.selectedLang = modelData.code
          }
        }
      }

    }
  }
}
