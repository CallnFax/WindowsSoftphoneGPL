import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls.Basic
import Linphone
import UtilsCpp
import SettingsCpp
import 'qrc:/qt/qml/Linphone/view/Control/Tool/Helper/utils.js' as Utils

AbstractWindow {
	id: mainWindow
    // height: Utils.getSizeWithScreenRatio(982)
    title: applicationName
	// TODO : handle this bool when security mode is implemented
	property bool firstConnection: true
    property int initialWidth
    property int initialHeight
    Component.onCompleted: {
        initialWidth = width
        initialHeight = height
    }

	// CallnFax: Windows paints a new window white until the app draws its first frame. Keep the window
	// fully transparent until that first (navy) frame is drawn, so there is no white flash (display only).
	property bool callnfaxWindowPainted: false
	opacity: callnfaxWindowPainted ? 1 : 0
	onFrameSwapped: if (!callnfaxWindowPainted) {
		callnfaxWindowPainted = true
		requestUpdate()
	}
	Timer {
		// display-only fallback: never keep the window invisible longer than this
		interval: 1500
		running: mainWindow.visible && !mainWindow.callnfaxWindowPainted
		onTriggered: mainWindow.callnfaxWindowPainted = true
	}
	// CallnFax: navy (splash colour) until the first screen is in place, so start-up never flashes white
	property bool callnfaxFirstPageShown: false
	color: callnfaxFirstPageShown ? DefaultStyle.grey_0 : "#002356"
	Timer {
		// display-only fallback: never keep the splash longer than this
		interval: 15000
		running: !mainWindow.callnfaxFirstPageShown
		onTriggered: mainWindow.callnfaxFirstPageShown = true
	}
	// CallnFax splash timing (display only; start-up itself is unchanged):
	// the artwork fades in from navy (0.6 s), holds (2 s in all once it is drawn), then cross-fades (0.8 s)
	// into the first screen. "Done" starts the cross-fade; "gone" removes the splash when it has finished.
	property bool callnfaxSplashMinimumDone: false
	property bool callnfaxSplashDone: AppCpp.coreStarted && callnfaxFirstPageShown && callnfaxSplashMinimumDone
	property bool callnfaxSplashGone: false
	Timer {
		// fallback in case the artwork can't be drawn: never hold for it longer than this
		interval: 5000
		running: mainWindow.visible && !mainWindow.callnfaxSplashMinimumDone
		onTriggered: mainWindow.callnfaxSplashMinimumDone = true
	}
	Connections {
		target: AppCpp
		// The core restarts after a setup link is applied: show the splash again until the new first screen is in place
		function onCoreStartedChanged() {
			if (!AppCpp.coreStarted) {
				mainWindow.callnfaxFirstPageShown = false
				mainWindow.callnfaxSplashGone = false
			}
		}
	}
    minimumWidth: Utils.getSizeWithScreenRatio(1020)
    minimumHeight: Utils.getSizeWithScreenRatio(700)

	signal callCreated()
	property var accountProxy

	// TODO : use this to make the border transparent
	flags: Qt.Window
	// menuBar: Rectangle {
	// 	width: parent.width
    // 	height: Utils.getSizeWithScreenRatio(40)
	// 	color: DefaultStyle.grey_100
	// }

	// CallnFax: account gate (CallnFaxGate.qml) and safety net ---------------------------------------
	property alias callnfaxGate: callnfaxGateItem
	property real callnfaxLastConfirmed: callnfaxGateItem.lastConfirmed // shown under Troubleshooting
	property bool callnfaxGateReady: false
	property bool callnfaxSilentSave: false

	CallnFaxGate {
		id: callnfaxGateItem
		onUnlockedChanged: {
			if (!mainWindow.callnfaxGateReady) return
			if (unlocked) mainWindow.callnfaxUnlocked()
			else mainWindow.callnfaxLock()
		}
	}
	Loader {
		id: callnfaxCallsLoader
		active: AppCpp.coreStarted
		sourceComponent: CallProxy {
			sourceModel: AppCpp.calls
			showCurrentCall: true
		}
	}
	function onWelcomePage() {
		return mainStackViewLoader.item?.currentItem?.objectName === "welcomePage"
	}
	function showCallnFaxGate() {
		// The welcome slides always finish first; their last button leads to the gate (goToLogin).
		if (onWelcomePage()) return
		if (mainStackViewLoader.item && mainStackViewLoader.item.currentItem?.objectName !== "callnfaxGatePage")
			mainStackViewLoader.item.replace(callnfaxGatePage, StackView.Immediate)
	}
	// Gate closed: hang up, disconnect the SIP account (kept configured) and show the CallnFax login screen.
	function callnfaxLock() {
		var account = accountProxy ? accountProxy.defaultAccount : null
		if (account && account.core && account.core.registerEnabled) {
			callnfaxGateItem.setAccountDisabledByGate(true)
			account.core.lSetRegisterEnabled(false)
		}
		var currentCall = callnfaxCallsLoader.item ? callnfaxCallsLoader.item.currentCall : null
		if (currentCall && currentCall.core) currentCall.core.lTerminateAllCalls()
		showCallnFaxGate()
	}
	// Gate open again: reconnect the SIP account if the gate disconnected it, then carry on.
	function callnfaxUnlocked() {
		var account = accountProxy ? accountProxy.defaultAccount : null
		if (callnfaxGateItem.accountDisabledByGate) {
			if (account && account.core) account.core.lSetRegisterEnabled(true)
			callnfaxGateItem.setAccountDisabledByGate(false)
		}
		if (onWelcomePage()) return // let the welcome slides finish; their last button continues

		if (accountProxy && accountProxy.haveAccount) openMainPage()
		else goToLogin()
	}
	// Safety net: a provisioning file (or anything else) must not weaken these. Restores them if needed.
	function enforceCallnFaxPolicy() {
		var restored = []
		if (SettingsCpp.maxAccount !== 1) {
			SettingsCpp.maxAccount = 1
			restored.push("max_account=1")
		}
		var encryption = SettingsCpp.mediaEncryption
		if (!encryption || encryption.id !== LinphoneEnums.MediaEncryption.Srtp || !SettingsCpp.mediaEncryptionMandatory) {
			var encryptions = SettingsCpp.mediaEncryptions
			for (var i = 0; i < encryptions.length; ++i)
				if (encryptions[i].id === LinphoneEnums.MediaEncryption.Srtp) SettingsCpp.mediaEncryption = encryptions[i]
			SettingsCpp.mediaEncryptionMandatory = true
			callnfaxSilentSave = true
			SettingsCpp.save()
			restored.push("SRTP mandatory")
		}
		var account = accountProxy ? accountProxy.defaultAccount : null
		if (account && account.core) {
			var core = account.core
			if (core.transport !== "TLS" || core.registrarUri.indexOf("dat.cnfax.info") < 0) {
				core.registrarUri = "sip:dat.cnfax.info;transport=tls"
				core.transport = "TLS"
				core.save()
				restored.push("TLS to dat.cnfax.info")
			}
		}
		if (restored.length > 0) console.warn("[CallnFax] Safety net restored: " + restored.join(", "))
	}
	Connections {
		target: mainWindow.accountProxy ?? null // null until the accounts are loaded (avoids a start-up warning)
		function onDefaultAccountChanged() {
			if (mainWindow.callnfaxGateReady) mainWindow.enforceCallnFaxPolicy()
		}
	}
	// -------------------------------------------------------------------------------------------------

	function openMainPage(connectionSucceed){
		// CallnFax: nothing opens while the account gate is closed
		if (callnfaxGateReady && !callnfaxGateItem.unlocked) {
			callnfaxLock()
			return
		}
		enforceCallnFaxPolicy()
		if (!mainStackViewLoader.item || !mainStackViewLoader.item.currentItem || mainStackViewLoader.item.currentItem.objectName !== "mainPage") mainStackViewLoader.item.replace(mainPage, StackView.Immediate)
        //: "Connexion réussie"
        if (connectionSucceed) mainWindow.showInformationPopup(qsTr("information_popup_connexion_succeed_title"),
                                                               //: "Vous êtes connecté en mode %1"
                                                               qsTr("information_popup_connexion_succeed_message").arg(
                                                               //: interopérable
                                                               qsTr("interoperable")))
	}
	function goToCallHistory() {
		openMainPage()
		mainStackViewLoader.item.currentItem.goToCallHistory()
	}
	function goToNewCall() {
		openMainPage()
		mainStackViewLoader.item.currentItem.goToNewCall()
	}
	function displayContactPage(contactAddress) {
		openMainPage()
		mainStackViewLoader.item?.currentItem.displayContactPage(contactAddress)
	}
	function displayCreateContactPage(name, contactAddress) {
		openMainPage()
		mainStackViewLoader.item?.currentItem.createContact(name, contactAddress)
	}
	function displayChatPage(contactAddress) {
		openMainPage()
		mainStackViewLoader.item?.currentItem.displayChatPage(contactAddress)
	}
	function openChat(chat) {
		openMainPage()
		mainStackViewLoader.item?.currentItem.openChat(chat)
	}
	function transferCallSucceed() {
		openMainPage()
        //: "Appel transféré"
        mainWindow.showInformationPopup(qsTr("call_transfer_successful_toast_title"),
                                        //: "Votre correspondant a été transféré au contact sélectionné"
                                        qsTr("call_transfer_successful_toast_message"))
	}
	function initStackViewItem() {
        if(accountProxy && accountProxy.isInitialized) {
            // CallnFax: decide on the account gate first (once), then apply the safety net
            if (!callnfaxGateItem.evaluated) callnfaxGateItem.evaluate()
            callnfaxGateReady = true
            enforceCallnFaxPolicy()
            if (!callnfaxGateItem.unlocked) {
                if (!accountProxy.haveAccount && SettingsCpp.getFirstLaunch()) mainStackViewLoader.item.replace(welcomePage, StackView.Immediate)
                else callnfaxLock()
            }
            else if (accountProxy.haveAccount) openMainPage()
            else if (SettingsCpp.getFirstLaunch()) mainStackViewLoader.item.replace(welcomePage, StackView.Immediate)
            else if (SettingsCpp.assistantGoDirectlyToThirdPartySipAccountLogin) mainStackViewLoader.item.replace(sipLoginPage, StackView.Immediate)
            else mainStackViewLoader.item.replace(loginPage, StackView.Immediate)
        }
    }
	
	function goToLogin() {
		// CallnFax: the CallnFax account gate comes before the SIP sign-in
		if (callnfaxGateReady && !callnfaxGateItem.unlocked)
			showCallnFaxGate()
		else if (SettingsCpp.assistantGoDirectlyToThirdPartySipAccountLogin)
			mainStackViewLoader.item.replace(sipLoginPage)
		else
			mainStackViewLoader.item.replace(loginPage)
	}

	function scheduleMeeting(subject, addresses) {
		openMainPage()
		mainStackViewLoader.item.currentItem.scheduleMeeting(subject, addresses)
	}

	property bool authenticationPopupOpened: false
	Component {
		id: authenticationPopupComp
		AuthenticationDialog{
			onOpened: mainWindow.authenticationPopupOpened = true
			onClosed: {
				mainWindow.authenticationPopupOpened = false
				destroy()
			}
		}
	}

	function reauthenticateAccount(identity, domain, callback){
		if (authenticationPopupOpened) return
		if (mainStackViewLoader.item?.currentItem.objectName === "loginPage" 
		|| mainStackViewLoader.item?.currentItem.objectName === "sipLoginPage"
		|| mainStackViewLoader.item?.currentItem.objectName === "callnfaxGatePage")
			return
		console.log("Showing authentication dialog")
		var popup = authenticationPopupComp.createObject(mainWindow, {"identity": identity, "domain": domain, "callback":callback})	// Callback ownership is not passed
		popup.open()
		popup.announce()
	}

	Connections {
		target: SettingsCpp
		function onAssistantGoDirectlyToThirdPartySipAccountLoginChanged() {
            initStackViewItem()
		}
		function onIsSavedChanged(saved) {
            // CallnFax: no "changes saved" popup when the safety net saved on its own
            if (saved && mainWindow.callnfaxSilentSave) {
                mainWindow.callnfaxSilentSave = false
                return
            }
            if (saved) UtilsCpp.showInformationPopup(qsTr("information_popup_success_title"),
                                                                   //: "Les changements ont été sauvegardés"
                                                                   qsTr("information_popup_changes_saved"), true, mainWindow)
        }
	}

	Connections {
		target: LoginPageCpp
		function onRegistrationStateChanged() {
			if (LoginPageCpp.registrationState === LinphoneEnums.RegistrationState.Ok) {
				openMainPage(true)
				proposeH264CodecsDownload()
			}
		}
	}

	Loader {
		id: accountProxyLoader
		active: AppCpp.coreStarted
		sourceComponent: AccountProxy {
            onInitializedChanged: if (isInitialized) {
				mainWindow.accountProxy = this
				mainWindow.initStackViewItem()
            }
		}
	}

	// CallnFax: gentle banner from day 10 without a successful account check
	Rectangle {
		id: callnfaxOfflineBanner
		anchors.top: parent.top
		anchors.left: parent.left
		anchors.right: parent.right
		visible: AppCpp.coreStarted && callnfaxGateItem.unlocked && callnfaxGateItem.showOfflineBanner
		height: visible ? Utils.getSizeWithScreenRatio(36) : 0
		color: DefaultStyle.main1_100
		Text {
			anchors.centerIn: parent
			width: parent.width - Utils.getSizeWithScreenRatio(40)
			horizontalAlignment: Text.AlignHCenter
			elide: Text.ElideRight
			color: DefaultStyle.main2_700
			//: "Please connect to the internet so CallnFax can confirm your account."
			text: qsTr("callnfax_gate_offline_banner")
			Accessible.role: Accessible.AlertMessage
			Accessible.name: text
			font {
				pixelSize: Typography.p2.pixelSize
				weight: Typography.p2.weight
			}
		}
	}

	Loader {
		id: mainStackViewLoader
		active: AppCpp.coreStarted
		anchors.top: callnfaxOfflineBanner.bottom
		anchors.left: parent.left
		anchors.right: parent.right
		anchors.bottom: parent.bottom
		sourceComponent: mainStackViewComp
	}

	Loader {
		anchors.fill: parent
		// CallnFax: keep the splash until its cross-fade into the first screen has finished
		active: !AppCpp.coreStarted || !mainWindow.callnfaxSplashGone
		sourceComponent: splashScreen
	}

	Loader {
		anchors.fill: parent
		active: AppCpp.coreGlobalState === 4
		sourceComponent: ssoPage
	}

	Component {
		id: mainStackViewComp
		StackView {
			id: mainWindowStackView
			// CallnFax: the first screen is in place, so the navy start-up splash can go
			onCurrentItemChanged: if (currentItem) mainWindow.callnfaxFirstPageShown = true
			// H264 Cisco codec download
			PayloadTypeProxy {
				id: downloadableVideoPayloadTypeProxy
				filterType: PayloadTypeProxy.Video | PayloadTypeProxy.Downloadable
			}
			Repeater {
				id: codecDownloader
				model: null
				Item {
					Component.onCompleted: {
						if (modelData.core.mimeType == "H264")
							Utils.openCodecOnlineInstallerDialog(mainWindow, modelData.core)
					}
				}
			}
			function proposeH264CodecsDownload() {
				codecDownloader.model = downloadableVideoPayloadTypeProxy
			}
		}
	}

	Component {
		id: splashScreen
		Rectangle {
			// CallnFax: navy splash with the brand kit's "Landscape (Windows)" artwork, filling the window
			id: callnfaxSplash
			color: "#002356"
			// cross-fade out into the first screen, then remove the splash
			opacity: mainWindow.callnfaxSplashDone ? 0 : 1
			Behavior on opacity { NumberAnimation { duration: 800; easing.type: Easing.InOutQuad } }
			onOpacityChanged: if (opacity === 0 && mainWindow.callnfaxSplashDone) mainWindow.callnfaxSplashGone = true
			Image {
				id: callnfaxSplashArt
				anchors.fill: parent
				source: AppIcons.callnfaxSplashLandscape
				fillMode: Image.PreserveAspectCrop
				smooth: true
				// fade in from navy once the artwork is ready
				opacity: status === Image.Ready ? 1 : 0
				Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.OutQuad } }
				onStatusChanged: if (status === Image.Error) mainWindow.callnfaxSplashMinimumDone = true
				Accessible.ignored: true
			}
			Timer {
				// 0.6 s fade-in + hold: at least 2 s of artwork on screen
				interval: 2000
				running: callnfaxSplashArt.status === Image.Ready && !mainWindow.callnfaxSplashMinimumDone
				onTriggered: mainWindow.callnfaxSplashMinimumDone = true
			}
			// clicks don't reach the screen behind the splash until it starts fading out
			MouseArea { anchors.fill: parent; enabled: !mainWindow.callnfaxSplashDone }
		}
	}
	Component {
		id: welcomePage
		WelcomePage {
			objectName: "welcomePage" // CallnFax: lets the gate wait until the slides are finished
			onStartButtonPressed: {
				// CallnFax: after the slides, the CallnFax account gate (if closed), else the usual sign-in
				if (callnfaxGateReady && !callnfaxGateItem.unlocked) mainStackViewLoader.item.replace(callnfaxGatePage)
				else goToLogin() // Replacing the first item will destroy the old.
				SettingsCpp.setFirstLaunch(false)
			}
		}
	}
	Component {
		id: ssoPage
		Rectangle {
			color: DefaultStyle.grey_0
			Image {
				id: logoImage
				anchors.centerIn: parent
				source: AppIcons.splashscreenLogo
                sourceSize.width: Utils.getSizeWithScreenRatio(395)
                sourceSize.height: Utils.getSizeWithScreenRatio(395)
                width: Utils.getSizeWithScreenRatio(395)
                height: Utils.getSizeWithScreenRatio(395)
			}
			ColumnLayout {
				anchors.top: logoImage.bottom
				anchors.topMargin: Utils.getSizeWithScreenRatio(24)
				anchors.horizontalCenter: parent.horizontalCenter
				Text {
					Layout.alignment: Qt.AlignHCenter
					//: "Trying to connect to single sign on on web page ..."
					text: qsTr("oidc_connection_waiting_message")
					font: Typography.h2
					horizontalAlignment: Text.AlignHCenter
				}
				Text {
					Layout.alignment: Qt.AlignHCenter
					text: UtilsCpp.formatDuration(AppCpp.remainingTimeBeforeOidcTimeout)
					font: Typography.h3m
					horizontalAlignment: Text.AlignHCenter
				}
				Button {
					Layout.alignment: Qt.AlignHCenter
					//: Cancel
					text: qsTr("cancel")
					onClicked: AppCpp.lForceOidcTimeout()
				}
			}
		}
	}
	Component {
		id: callnfaxGatePage
		CallnFaxGatePage {
			objectName: "callnfaxGatePage"
			gate: callnfaxGateItem
		}
	}
	Component {
		id: loginPage
		LoginPage {
			objectName: "loginPage"
			onGoBack: openMainPage()
			onUseSIPButtonClicked: mainStackViewLoader.item.push(sipLoginPage)
			onGoToRegister: mainStackViewLoader.item.replace(registerPage)
            showBackButton: false
            StackView.onActivated: if (mainWindow.accountProxy?.haveAccount) showBackButton = true
		}
	}
	Component {
		id: sipLoginPage
		SIPLoginPage {
			objectName: "sipLoginPage"
			onGoBack: {
				if(SettingsCpp.assistantGoDirectlyToThirdPartySipAccountLogin){
					openMainPage()
				}else
					mainStackViewLoader.item.pop()
			}
			onGoToRegister: mainStackViewLoader.item.replace(registerPage)
            showBackButton: false
            StackView.onActivated: if (!SettingsCpp.assistantGoDirectlyToThirdPartySipAccountLogin || mainWindow.accountProxy?.haveAccount) showBackButton = true
		}
	}
	Component {
		id: registerPage
		RegisterPage {
			onReturnToLogin: goToLogin()
            //: "Veuillez valider le captcha sur la page web"
            onBrowserValidationRequested: mainWindow.showLoadingPopup(qsTr("captcha_validation_loading_message"), true)
			Connections {
				target: RegisterPageCpp
				function onNewAccountCreationSucceed(withEmail, address, sipIdentityAddress) {
					mainStackViewLoader.item.push(checkingPage, {"registerWithEmail": withEmail, "address": address, "sipIdentityAddress": sipIdentityAddress})
				}
				function onRegisterNewAccountFailed(errorMessage) {
                    //: "Erreur lors de la création"
                    mainWindow.showInformationPopup(qsTr("assistant_register_error_title"), errorMessage, false)
					mainWindow.closeLoadingPopup()
				}
				function onTokenConversionSucceed(){ mainWindow.closeLoadingPopup()}
			}
		}
	}
	Component {
		id: checkingPage
		RegisterCheckingPage {
			id: registerCheckingPage
			onReturnToRegister: mainStackViewLoader.item.pop()
			onSendCode: (code) => {
				RegisterPageCpp.linkNewAccountUsingCode(code, registerWithEmail, sipIdentityAddress)
			}
			Connections {
				target: RegisterPageCpp
				function onLinkingNewAccountWithCodeSucceed() {
					goToLogin()
					//: "Compte créé"
					mainWindow.showInformationPopup(qsTr("assistant_register_success_title"),
													//: "Le compte a été créé. Vous pouvez maintenant vous connecter"
													qsTr("assistant_register_success_message"), true)
				}
				function onLinkingNewAccountWithCodeFailed(errorMessage) {
					registerCheckingPage.errorMessage = ""
					//: "Erreur dans le code de validation"
					if (errorMessage.length === 0) errorMessage = qsTr("assistant_register_error_code")
					registerCheckingPage.errorMessage = errorMessage
				}
			}
		}
	}
	Component {
		id: securityModePage
		SecurityModePage {
			id: securePage
			onModeSelected: (index) => {
				// TODO : connect to cpp part when ready
				var selectedMode = index == 0 ? "chiffrement" : "interoperable"
				console.debug("[SelectMode]User: User selected mode " + selectedMode)
				openMainPage()
			}
		}
	}
	Component {
		id: mainPage
		MainLayout {
			id: mainLayout
			objectName: "mainPage"
			onAddAccountRequest: goToLogin()
			onAccountRemoved: {
				initStackViewItem()
			}
			Connections {
				target: mainWindow
				function onCallCreated(){ mainLayout.callCreated() }
			}
			// StackView.onActivated: connectionSecured(0) // TODO : connect to cpp part when ready
		}
	}

}
