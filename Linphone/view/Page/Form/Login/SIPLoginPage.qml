import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Control
import Linphone
import ConstantsCpp
import SettingsCpp
import UtilsCpp
import 'qrc:/qt/qml/Linphone/view/Control/Tool/Helper/utils.js' as Utils
import 'qrc:/qt/qml/Linphone/view/Style/buttonStyle.js' as ButtonStyle

LoginLayout {
	id: mainItem
	signal goBack()
	signal goToRegister()
	property bool showBackButton: false

	// CallnFax: accounts are set up only with a setup link from the CallnFax Account Manager.
	// Accepted: https://dat.cnfax.info/… and https://<space>.dat.cnfax.info/… (one sub-domain level only, for custom Flexisip spaces).
	// Nothing may follow the host name except a path, so "dat.cnfax.info.example.com" or "dat.cnfax.info@x" fail.
	function isCallnFaxSetupLink(link) {
		return /^https:\/\/([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)?dat\.cnfax\.info(\/\S*)?$/i.test(link)
	}
	// Returns the message to show, or "" when the link can be applied
	function setupLinkProblem(link) {
		//: "Please paste your setup link."
		if (link.length === 0) return qsTr("callnfax_setup_link_missing")
		//: "This link isn't a CallnFax setup link."
		if (!isCallnFaxSetupLink(link)) return qsTr("callnfax_setup_link_invalid")
		return ""
	}

	titleContent: [
		RowLayout {
            Layout.leftMargin: Utils.getSizeWithScreenRatio(119)
			visible: !SettingsCpp.assistantHideThirdPartyAccount
            spacing: Utils.getSizeWithScreenRatio(21)
			Button {
				id: backButton
				visible: mainItem.showBackButton 
                Layout.preferredHeight: Utils.getSizeWithScreenRatio(24)
                Layout.preferredWidth: Utils.getSizeWithScreenRatio(24)
				icon.source: AppIcons.leftArrow
				style: ButtonStyle.noBackground
				onClicked: {
					console.debug("[SIPLoginPage] User: return")
					mainItem.goBack()
				}
				//: Return
				Accessible.name: qsTr("return_accessible_name")
			}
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
                //: "Sign in to %1"
                text: qsTr("callnfax_sign_in_title").arg(applicationName)
				font {
                    pixelSize: Typography.h1.pixelSize
                    weight: Typography.h1.weight
				}
				scaleLettersFactor: 1.1
			}
		},
		Item {
			Layout.fillWidth: true
		},
		RowLayout {
			// CallnFax: always shown; the button opens the CallnFax sign-up page, never a Linphone one
			visible: true
            Layout.rightMargin: Utils.getSizeWithScreenRatio(51)
            spacing: Utils.getSizeWithScreenRatio(20)
			Text {
                Layout.rightMargin: Utils.getSizeWithScreenRatio(15)
                //: Pas encore de compte ?
                text: qsTr("assistant_no_account_yet")
				font {
                    pixelSize: Typography.p1.pixelSize
                    weight: Typography.p1.weight
				}
			}
			BigButton {
				Layout.alignment: Qt.AlignRight
                //: "Get CallnFax"
                text: qsTr("callnfax_get_callnfax")
				style: ButtonStyle.main
				Accessible.role: Accessible.Link
				onClicked: {
					console.debug("[SIPLoginPage] User: open CallnFax sign-up page")
					Qt.openUrlExternally("https://callnfax.com/registration/")
				}
			}
		}
	]
	
	Component {
		id: firstItem
		Flickable {
			width: Utils.getSizeWithScreenRatio(361)
			contentWidth: content.implicitWidth
			contentHeight: content.implicitHeight
			clip: true
			flickableDirection: Flickable.VerticalFlick

            Control.ScrollBar.vertical: scrollbar

			ColumnLayout {
                id: content
                // rightMargin is negative margin
                width: parent.width - scrollbar.width*2
                spacing: Utils.getSizeWithScreenRatio(85)
				ColumnLayout {
					spacing: 0
					ColumnLayout {
                        spacing: Utils.getSizeWithScreenRatio(28)
						Text {
							Layout.fillWidth: true
							Layout.preferredWidth: rootStackView.width
							wrapMode: Text.WordWrap
							color: DefaultStyle.main2_900
							font {
                                pixelSize: Typography.p1.pixelSize
                                weight: Typography.p1.weight
							}
                            text: qsTr("Certaines fonctionnalités telles que les conversations de groupe, les vidéo-conférences, etc… nécessitent un compte %1.\n\nCes fonctionnalités seront masquées si vous utilisez un compte SIP tiers.\n\nPour les activer dans un projet commercial, merci de nous contacter.").arg(applicationName)
						}
					}
					SmallButton {
						id: openLinkButton
						Layout.alignment: Qt.AlignCenter
                        Layout.topMargin: Utils.getSizeWithScreenRatio(18)
						text: "callnfax.com/contact-us" // CallnFax: opens ConstantsCpp.ContactUrl
						style: ButtonStyle.secondary
						Accessible.role: Accessible.Link
						onClicked: {
							Qt.openUrlExternally(ConstantsCpp.ContactUrl)
						}
						KeyNavigation.up: backButton
						KeyNavigation.down: createAccountButton
					}
				}
				ColumnLayout {
                    spacing: Utils.getSizeWithScreenRatio(20)
					BigButton {
						id: createAccountButton
						// CallnFax: never offer Linphone account creation
						visible: false
						style: ButtonStyle.secondary
						Layout.fillWidth: true
                        //: "Créer un compte linphone"
                        text: qsTr("assistant_third_party_sip_account_create_linphone_account")
						onClicked: {
							console.debug("[SIPLoginPage] User: click register")
							mainItem.goToRegister()
						}
						KeyNavigation.up: openLinkButton
						KeyNavigation.down: continueButton
					}
					BigButton {
						id: continueButton
						Layout.fillWidth: true
                        //: "Je comprends"
                        text: qsTr("assistant_third_party_sip_account_warning_ok")
						style: ButtonStyle.main
						onClicked: {
							rootStackView.replace(secondItem)
						}
						KeyNavigation.up: createAccountButton
					}
				}
				Item {
					Layout.fillHeight: true
				}
			}
		}
	}
	Component {
		id: secondItem
		Flickable {
            id: formFlickable
			width: Utils.getSizeWithScreenRatio(770)
			contentWidth: content.implicitWidth
			contentHeight: content.implicitHeight
			clip: true
			flickableDirection: Flickable.VerticalFlick

            Control.ScrollBar.vertical: scrollbar

			RowLayout {
				id: content
				width: formFlickable.width - scrollbar.width*2
				spacing: Utils.getSizeWithScreenRatio(50)
				ColumnLayout {
					spacing: Utils.getSizeWithScreenRatio(2)
					Layout.preferredWidth: Utils.getSizeWithScreenRatio(360)
					Layout.fillHeight: true
					ColumnLayout {
						// CallnFax: manual sign-in (username, password, display name) hidden; set-up is by link only
						visible: false
						spacing: Utils.getSizeWithScreenRatio(22)
						// alignment item
						Item {
							// CallnFax: the right-hand column it aligns with is hidden
							visible: false
							Layout.preferredHeight: advancedParametersTitle.implicitHeight
						}
						ColumnLayout {
							spacing: Utils.getSizeWithScreenRatio(10)
							FormItemLayout {
								id: username
								//: "Nom d'utilisateur"
								label: qsTr("username")
								mandatory: true
								enableErrorText: true
								Layout.fillWidth: true
								contentItem: TextField {
									id: usernameEdit
									isError: username.errorTextVisible || (LoginPageCpp.badIds && errorText.isVisible)
									width: parent.width
									KeyNavigation.down: passwordEdit
									//: "%1 mandatory"
									Accessible.name: qsTr("mandatory_field_accessible_name").arg(qsTr("username"))
								}
							}
							FormItemLayout {
								id: password
								label: qsTr("password")
								mandatory: true
								enableErrorText: true
								Layout.fillWidth: true
								contentItem: TextField {
									id: passwordEdit
									isError: password.errorTextVisible || (LoginPageCpp.badIds && errorText.isVisible)
									hidden: true
									width: parent.width
									KeyNavigation.up: usernameEdit
									KeyNavigation.down: domainEdit
									accessibleName: qsTr("mandatory_field_accessible_name").arg(qsTr("password"))
								}
							}
							FormItemLayout {
								id: domain
								// CallnFax: domain fixed to dat.cnfax.info by linphonerc-factory, not shown
								visible: false
								//: "Domaine"
								label: qsTr("sip_address_domain")
								//: "Domaine de votre identité SIP (ex: sip.example.com)"
								tooltip: qsTr("sip_address_domain_tooltip")
								mandatory: true
								enableErrorText: true
								Layout.fillWidth: true
								contentItem: TextField {
									id: domainEdit
									placeholderText: "sip.example.com"
									isError: domain.errorTextVisible
									initialText: SettingsCpp.assistantThirdPartySipAccountDomain
									width: parent.width
									KeyNavigation.up: passwordEdit
									KeyNavigation.down: displayName
									//: "%1 mandatory"
									Accessible.name: qsTr("mandatory_field_accessible_name").arg(qsTr("sip_address_domain"))
								}
								Connections {
									target: SettingsCpp
									function onAssistantThirdPartySipAccountDomainChanged() {
										domainEdit.resetText()
									}
								}
							}
							FormItemLayout {
								//: Nom d'affichage
								label: qsTr("sip_address_display_name")
								Layout.fillWidth: true
								contentItem: TextField {
									id: displayName
									width: parent.width
									KeyNavigation.up: domainEdit
									KeyNavigation.down: transportCbox
									Accessible.name: qsTr("sip_address_display_name")
								}
							}
							FormItemLayout {
								// CallnFax: transport fixed to TLS by linphonerc-factory, not shown
								visible: false
								//: "Transport"
								label: qsTr("transport")
								Layout.fillWidth: true
								contentItem: ComboBox {
									id: transportCbox
									height: Utils.getSizeWithScreenRatio(49)
									width: parent.width
									textRole: "text"
									valueRole: "value"
									model: [
										{text: "TCP", value: LinphoneEnums.TransportType.Tcp},
										{text: "UDP", value: LinphoneEnums.TransportType.Udp},
										{text: "TLS", value: LinphoneEnums.TransportType.Tls},
										{text: "DTLS", value: LinphoneEnums.TransportType.Dtls}
									]
									currentIndex: Utils.findIndex(model, function (entry) {
										return entry.text === SettingsCpp.assistantThirdPartySipAccountTransport.toUpperCase()
									})
									KeyNavigation.up: displayName
									KeyNavigation.down: outboundProxyUriEdit
									accessibleLabel: qsTr("transport")
								}
							}
						}
					}

					TemporaryText {
						id: errorText
						Layout.fillWidth: true
						Connections {
							target: LoginPageCpp
							function onErrorMessageChanged(error) {
								errorText.setText(error)
							}
						}
					}

					BigButton {
						id: connectionButton
						visible: false // CallnFax: manual sign-in hidden; set-up is by link only
						Layout.topMargin: Utils.getSizeWithScreenRatio(15)
						style: ButtonStyle.main
						property Item tabTarget
						Accessible.name: qsTr("assistant_account_login")
						contentItem: StackLayout {
							id: connectionButtonContent
							currentIndex: 0
							Text {
								text: qsTr("assistant_account_login")
								horizontalAlignment: Text.AlignHCenter
								verticalAlignment: Text.AlignVCenter

								font {
									pixelSize: Typography.b1.pixelSize
									weight: Typography.b1.weight
								}
								color: DefaultStyle.grey_0
							}
							BusyIndicator {
								implicitWidth: parent.height
								implicitHeight: parent.height
								Layout.alignment: Qt.AlignCenter
								indicatorColor: DefaultStyle.grey_0
								indicatorWidth: Utils.getSizeWithScreenRatio(25)
							}
							Connections {
								target: LoginPageCpp
								function onRegistrationStateChanged() {
									if (LoginPageCpp.registrationState != LinphoneEnums.RegistrationState.Progress) {
										connectionButton.enabled = true
										connectionButtonContent.currentIndex = 0
									}
								}
								function onErrorMessageChanged(error) {
									if (error.length != 0) {
										connectionButton.enabled = true
										connectionButtonContent.currentIndex = 0
									}
								}
							}
						}

						function trigger() {
							username.errorMessage = ""
							password.errorMessage = ""
							domain.errorMessage = ""
							errorText.clear()

							loginDelay.restart()
						}
						onPressed: trigger()
						KeyNavigation.up: connectionId
						KeyNavigation.tab: tabTarget
						Timer{
							id: loginDelay
							interval: 200
							onTriggered: {
								if (usernameEdit.text.length == 0 || passwordEdit.text.length == 0 || domainEdit.text.length == 0) {
									if (usernameEdit.text.length == 0)
										username.errorMessage = qsTr("assistant_account_login_missing_username")
									if (passwordEdit.text.length == 0)
										password.errorMessage = qsTr("assistant_account_login_missing_password")
									if (domainEdit.text.length == 0)
										//: "Veuillez saisir un nom de domaine
										domain.errorMessage = qsTr("assistant_account_login_missing_domain")
									return
								}
								console.debug("[SIPLoginPage] User: Log in")
								LoginPageCpp.login(usernameEdit.text, passwordEdit.text, displayName.text, domainEdit.text, 
								transportCbox.currentValue, registrarUriEdit.text, outboundProxyUriEdit.text, connectionIdEdit.text);
								connectionButton.enabled = false
								connectionButtonContent.currentIndex = 1
							}
						}
					}
					// CallnFax: set up with a link from the CallnFax welcome email (the only way to add the account)
					ColumnLayout {
						Layout.fillWidth: true
						spacing: Utils.getSizeWithScreenRatio(10)
						FormItemLayout {
							//: "Setup link"
							label: qsTr("callnfax_setup_link_label")
							mandatory: true
							Layout.fillWidth: true
							contentItem: TextField {
								id: setupLinkEdit
								width: parent.width
								placeholderText: "https://dat.cnfax.info/…"
								Accessible.name: qsTr("callnfax_setup_link_label")
								onTextChanged: setupLinkError.text = ""
								Keys.onReturnPressed: setupLinkButton.apply()
								Keys.onEnterPressed: setupLinkButton.apply()
								KeyNavigation.down: setupLinkButton
							}
						}
						Text {
							Layout.fillWidth: true
							wrapMode: Text.WordWrap
							color: DefaultStyle.main2_600
							//: "Paste the setup link from your CallnFax welcome email"
							text: qsTr("callnfax_setup_link_text")
							font {
								pixelSize: Typography.p2.pixelSize
								weight: Typography.p2.weight
							}
						}
						Text {
							id: setupLinkError
							Layout.fillWidth: true
							visible: text.length > 0
							wrapMode: Text.WordWrap
							color: DefaultStyle.danger_500_main
							Accessible.role: Accessible.AlertMessage
							Accessible.name: text
							font {
								pixelSize: Typography.p2.pixelSize
								weight: Typography.p2.weight
							}
						}
						BigButton {
							id: setupLinkButton
							Layout.topMargin: Utils.getSizeWithScreenRatio(15)
							style: ButtonStyle.main
							//: "Set up with link"
							text: qsTr("callnfax_setup_with_link")
							function apply() {
								var link = setupLinkEdit.text.trim()
								var problem = mainItem.setupLinkProblem(link)
								if (problem.length > 0) {
									setupLinkError.text = problem
									return
								}
								console.info("[CallnFax] Applying a CallnFax setup link")
								UtilsCpp.useFetchConfig(link) // the app's existing remote provisioning
							}
							onClicked: apply()
							KeyNavigation.up: setupLinkEdit
							KeyNavigation.down: needLinkText
						}
						// styled as a web link, like "How do I get an App Password?" on the CallnFax sign-in screen
						Text {
							id: needLinkText
							Layout.topMargin: Utils.getSizeWithScreenRatio(5)
							//: "Don't have a setup link? Contact CallnFax"
							text: qsTr("callnfax_setup_link_need")
							color: "#0B6BCB"
							font {
								pixelSize: Typography.p2.pixelSize
								weight: Typography.p2.weight
								underline: needLinkArea.containsMouse || needLinkText.activeFocus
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
							KeyNavigation.up: setupLinkButton
							MouseArea {
								id: needLinkArea
								anchors.fill: parent
								hoverEnabled: true
								cursorShape: Qt.PointingHandCursor
								onClicked: Qt.openUrlExternally(ConstantsCpp.ContactUrl)
							}
						}
					}

					Item {
						Layout.fillHeight: true
					}
				}
				ColumnLayout {
					// CallnFax: advanced parameters (Authentication ID, Registrar URI, Outbound proxy) hidden
					visible: false
					Layout.preferredWidth: Utils.getSizeWithScreenRatio(360)
					Layout.fillHeight: true
					spacing: Utils.getSizeWithScreenRatio(22)
					Text {
						Accessible.role: Accessible.Heading
						Accessible.name: text
						id: advancedParametersTitle
						//: Advanced parameters
						text: qsTr("login_advanced_parameters_label")
						font: Typography.h3m
					}
					ColumnLayout {
						spacing: Utils.getSizeWithScreenRatio(10)
						FormItemLayout {
							id: connectionId
							//: "Authentication ID (if different)"
							label: qsTr("login_id")
							Layout.fillWidth: true
							contentItem: TextField {
								id: connectionIdEdit
								width: parent.width
								Accessible.name: qsTr("login_id")
								KeyNavigation.up: transportCbox
								KeyNavigation.down: registrarUriEdit
							}
						}
						FormItemLayout {
							id: registrarUri
							//: "Registrar URI"
							label: qsTr("login_registrar_uri")
							Layout.fillWidth: true
							contentItem: TextField {
								id: registrarUriEdit
								width: parent.width
								Accessible.name: qsTr("login_registrar_uri")
								KeyNavigation.up: outboundProxyUriEdit
								KeyNavigation.down: connectionIdEdit
							}
						}
						FormItemLayout {
							id: outboundProxyUri
							//: "Outbound SIP Proxy URI"
							label: qsTr("login_proxy_server_url")
							//: "If this field is filled, the outbound proxy will be enabled automatically. Leave it empty to disable it."
							tooltip: qsTr("login_proxy_server_url_tooltip")
							Layout.fillWidth: true
							contentItem: TextField {
								id: outboundProxyUriEdit
								width: parent.width
								Accessible.name: qsTr("login_proxy_server_url")
								KeyNavigation.up: registrarUriEdit
							}
						}
					}
					Item{Layout.fillHeight: true}
				}
				Item{Layout.fillHeight: true}
			}
		}
	}

	centerContent: [
		ScrollBar {
			id: scrollbar
			z: 1
			active: true
			interactive: true
			parent: rootStackView.currentItem
			visible: parent.contentHeight > parent.height
			policy: Control.ScrollBar.AsNeeded
			anchors.top: parent.top
			anchors.bottom: parent.bottom
			anchors.right: parent.right
			// Layout.leftMargin: Utils.getSizeWithScreenRatio(119)
			// anchors.leftMargin: Utils.getSizeWithScreenRatio(119)
			// anchors.rightMargin: - Utils.getSizeWithScreenRatio(8)
		},
		Control.StackView {
			id: rootStackView
			initialItem: SettingsCpp.assistantGoDirectlyToThirdPartySipAccountLogin ? secondItem : firstItem
			anchors.left: parent.left
			anchors.top: parent.top
			anchors.bottom: parent.bottom
			anchors.leftMargin: Utils.getSizeWithScreenRatio(127)
			width: currentItem ? currentItem.width : 0
		},
        // Item {
		// 	id: sipItem
		// 	// spacing: Utils.getSizeWithScreenRatio(8)
        //     anchors.fill: parent
        //     anchors.rightMargin: Utils.getSizeWithScreenRatio(50) + image.width
        // },
		Image {
			id: image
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
