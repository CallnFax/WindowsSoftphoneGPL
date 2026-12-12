// CallnFax: "Sign in to your CallnFax account" screen (account gate). The logic lives in CallnFaxGate.qml.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Control
import Linphone
import ConstantsCpp
import CallnFaxCredentialsCpp
import 'qrc:/qt/qml/Linphone/view/Control/Tool/Helper/utils.js' as Utils
import 'qrc:/qt/qml/Linphone/view/Style/buttonStyle.js' as ButtonStyle

LoginLayout {
	id: mainItem
	property var gate
	property string statusMessage: ""
	property int remainingWaitSeconds: 0

	function updateStatusFromLockReason() {
		if (!gate) return
		if (gate.lockReason === "rejected")
			//: "Your CallnFax app password is no longer accepted. Please sign in again."
			statusMessage = qsTr("callnfax_gate_rejected_locked")
		else if (gate.lockReason === "offline")
			//: "CallnFax couldn't confirm your account for 14 days. Connect to the internet; the app unlocks as soon as your account is confirmed."
			statusMessage = qsTr("callnfax_gate_offline_locked")
		else if (gate.lockReason === "unverified")
			//: "Can't reach callnfax.com right now. Check your internet connection and try again."
			statusMessage = qsTr("callnfax_gate_unreachable")
		else statusMessage = ""
	}
	function updateWait() {
		remainingWaitSeconds = gate ? Math.max(0, Math.ceil((gate.waitUntil - Date.now()) / 1000)) : 0
		if (remainingWaitSeconds > 0)
			//: "Too many attempts. Please wait %1 seconds and try again."
			statusMessage = qsTr("callnfax_gate_wait").arg(remainingWaitSeconds)
		else if (waitTimer.running) {
			waitTimer.stop()
			statusMessage = ""
		}
	}
	function submit() {
		statusMessage = ""
		if (usernameEdit.text.trim().length === 0 || passwordEdit.text.length === 0) {
			//: "Please enter your CallnFax username and app password."
			statusMessage = qsTr("callnfax_gate_missing_fields")
			return
		}
		updateWait()
		if (remainingWaitSeconds > 0) {
			waitTimer.start()
			return
		}
		gate.login(usernameEdit.text.trim(), passwordEdit.text)
	}

	Component.onCompleted: {
		updateStatusFromLockReason()
		var storedUser = gate ? gate.rememberedUsername() : CallnFaxCredentialsCpp.username()
		if (storedUser.length > 0) usernameEdit.text = storedUser
		updateWait()
		if (remainingWaitSeconds > 0) waitTimer.start()
	}
	Connections {
		target: mainItem.gate
		function onLockReasonChanged() { mainItem.updateStatusFromLockReason() }
		function onLoginFinished(status) {
			if (status === 200) {
				mainItem.statusMessage = ""
				passwordEdit.text = ""
			} else if (status === 401) {
				//: "Username or app password not recognised"
				mainItem.statusMessage = qsTr("callnfax_gate_rejected")
				mainItem.updateWait()
				if (mainItem.remainingWaitSeconds > 0) waitTimer.start()
			} else if (status === -1) {
				mainItem.updateWait()
				waitTimer.start()
			} else if (status === -2) {
				//: "Your app password couldn't be saved in Windows Credential Manager. Please try again."
				mainItem.statusMessage = qsTr("callnfax_gate_store_failed")
			} else {
				mainItem.statusMessage = qsTr("callnfax_gate_unreachable")
			}
		}
	}
	Timer {
		id: waitTimer
		interval: 1000
		repeat: true
		onTriggered: mainItem.updateWait()
	}

	titleContent: [
		RowLayout {
			Layout.leftMargin: Utils.getSizeWithScreenRatio(119)
			spacing: Utils.getSizeWithScreenRatio(21)
			EffectImage {
				fillMode: Image.PreserveAspectFit
				imageSource: AppIcons.profile
				Layout.preferredHeight: Utils.getSizeWithScreenRatio(34)
				Layout.preferredWidth: Utils.getSizeWithScreenRatio(34)
				colorizationColor: DefaultStyle.main2_600
			}
			Text {
				Accessible.role: Accessible.Heading
				Accessible.name: text
				//: "Sign in to your CallnFax account"
				text: qsTr("callnfax_gate_title")
				font {
					pixelSize: Typography.h1.pixelSize
					weight: Typography.h1.weight
				}
				scaleLettersFactor: 1.1
			}
		},
		Item {
			Layout.fillWidth: true
		}
	]

	centerContent: [
		ColumnLayout {
			anchors.left: parent.left
			anchors.top: parent.top
			anchors.leftMargin: Utils.getSizeWithScreenRatio(127)
			width: Utils.getSizeWithScreenRatio(360)
			spacing: Utils.getSizeWithScreenRatio(10)

			FormItemLayout {
				id: username
				//: "CallnFax username"
				label: qsTr("callnfax_gate_username")
				mandatory: true
				Layout.fillWidth: true
				contentItem: TextField {
					id: usernameEdit
					width: parent.width
					enabled: !mainItem.gate || !mainItem.gate.checking
					KeyNavigation.down: passwordEdit
					Accessible.name: qsTr("callnfax_gate_username")
				}
			}
			FormItemLayout {
				id: password
				//: "CallnFax app password"
				label: qsTr("callnfax_gate_app_password")
				mandatory: true
				Layout.fillWidth: true
				contentItem: TextField {
					id: passwordEdit
					hidden: true
					width: parent.width
					enabled: !mainItem.gate || !mainItem.gate.checking
					KeyNavigation.up: usernameEdit
					KeyNavigation.down: helpLink
					accessibleName: qsTr("callnfax_gate_app_password")
					Keys.onReturnPressed: mainItem.submit()
					Keys.onEnterPressed: mainItem.submit()
				}
			}
			Text {
				Layout.fillWidth: true
				wrapMode: Text.WordWrap
				color: DefaultStyle.main2_600
				//: "This is your CallnFax App Password, not your website password or your phone (SIP) password."
				text: qsTr("callnfax_gate_password_help")
				font {
					pixelSize: Typography.p2.pixelSize
					weight: Typography.p2.weight
				}
			}
			// CallnFax: styled as a web link (CallnFax blue, underline on hover or keyboard focus, pointer cursor)
			Text {
				id: helpLink
				Layout.alignment: Qt.AlignLeft
				//: "How do I get an App Password?"
				text: qsTr("callnfax_gate_how_to_get")
				color: "#0B6BCB"
				font {
					pixelSize: Typography.p2.pixelSize
					weight: Typography.p2.weight
					underline: helpLinkArea.containsMouse || helpLink.activeFocus
				}
				activeFocusOnTab: true
				Accessible.role: Accessible.Link
				Accessible.name: text
				Accessible.focusable: true
				Accessible.onPressAction: Qt.openUrlExternally(ConstantsCpp.ContactUrl)
				Keys.onPressed: (event) => {
					if (event.key === Qt.Key_Space || event.key === Qt.Key_Enter || event.key === Qt.Key_Return) {
						Qt.openUrlExternally(ConstantsCpp.ContactUrl)
						event.accepted = true
					}
				}
				KeyNavigation.up: passwordEdit
				KeyNavigation.down: continueButton
				MouseArea {
					id: helpLinkArea
					anchors.fill: parent
					hoverEnabled: true
					cursorShape: Qt.PointingHandCursor
					onClicked: Qt.openUrlExternally(ConstantsCpp.ContactUrl)
				}
			}
			Text {
				id: statusText
				Layout.fillWidth: true
				Layout.topMargin: Utils.getSizeWithScreenRatio(5)
				visible: text.length > 0
				wrapMode: Text.WordWrap
				color: mainItem.gate && mainItem.gate.checking ? DefaultStyle.main2_600 : DefaultStyle.danger_500_main
				text: mainItem.gate && mainItem.gate.checking
					//: "Confirming your CallnFax account…"
					? qsTr("callnfax_gate_checking") : mainItem.statusMessage
				Accessible.role: Accessible.AlertMessage
				Accessible.name: text
				font {
					pixelSize: Typography.p2.pixelSize
					weight: Typography.p2.weight
				}
			}
			BigButton {
				id: continueButton
				Layout.fillWidth: true
				Layout.topMargin: Utils.getSizeWithScreenRatio(15)
				style: ButtonStyle.main
				enabled: !mainItem.gate || (!mainItem.gate.checking && mainItem.remainingWaitSeconds === 0)
				//: "Continue"
				text: qsTr("callnfax_gate_continue")
				onClicked: mainItem.submit()
				KeyNavigation.up: helpLink
			}
		},
		Image {
			z: -1
			anchors.top: parent.top
			anchors.right: parent.right
			anchors.topMargin: Utils.getSizeWithScreenRatio(129)
			anchors.rightMargin: Utils.getSizeWithScreenRatio(127)
			width: Utils.getSizeWithScreenRatio(395)
			height: Utils.getSizeWithScreenRatio(350)
			fillMode: Image.PreserveAspectFit
			source: AppIcons.loginImage
		}
	]
}
