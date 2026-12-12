// CallnFax: account gate logic (no user interface).
// The app opens only while Windows Credential Manager holds a CallnFax app password that callnfax.com accepted.
// Check: GET https://callnfax.com/wp-json/wp/v2/users/me with HTTP Basic (username + WordPress application password).
//   200 = confirmed, 401 = rejected (wrong or revoked), anything else = "could not verify" (not a rejection).
// Only the status code is used. No secret is written to the config file or the logs.
// Non-secret state (dates, attempt counter) is kept in callnfax-gate.ini in the profile folder.
import QtQuick
import QtCore as QtCore
import CallnFaxCredentialsCpp

Item {
	id: gate
	visible: false

	readonly property string checkUrl: "https://callnfax.com/wp-json/wp/v2/users/me"
	readonly property real dayMs: 24 * 60 * 60 * 1000
	readonly property int recheckDays: 7
	readonly property int bannerDays: 10
	readonly property int lockDays: 14
	readonly property int retryHours: 3
	readonly property int maxFailedAttempts: 5
	readonly property int waitSeconds: 60
	readonly property int requestTimeoutMs: 20000

	// true once evaluate() has run at start-up
	property bool evaluated: false
	// true while the app may be used
	property bool unlocked: false
	// why the gate is closed: "none" (no app password stored), "rejected" (401), "offline" (14 days unconfirmed),
	// "unverified" (no record yet and callnfax.com could not be reached), "checking" (first check in progress)
	property string lockReason: "none"
	property bool checking: false
	property bool showOfflineBanner: false
	readonly property alias lastConfirmed: gateState.lastConfirmed
	readonly property alias waitUntil: gateState.waitUntil
	// true while the SIP account is disconnected because of the gate (reconnected on unlock)
	readonly property bool accountDisabledByGate: gateState.accountDisabledByGate === 1

	// status: 200 confirmed, 401 rejected, 0 could not verify, -1 too many attempts (wait), -2 could not save
	signal loginFinished(int status)

	QtCore.Settings {
		id: gateState
		location: QtCore.StandardPaths.writableLocation(QtCore.StandardPaths.AppLocalDataLocation) + "/callnfax-gate.ini"
		category: "gate"
		property real lastConfirmed: 0
		property real lastAttempt: 0
		property int failedAttempts: 0
		property real waitUntil: 0
		property int accountDisabledByGate: 0 // 0/1 (an int reads back reliably from the .ini file)
		property string lastUsername: "" // Not a secret: shown again on the sign-in screen after a rejection.
	}

	function now() {
		return Date.now()
	}
	function daysSinceConfirmed() {
		return gateState.lastConfirmed > 0 ? (now() - gateState.lastConfirmed) / dayMs : Number.POSITIVE_INFINITY
	}
	function setAccountDisabledByGate(disabled) {
		gateState.accountDisabledByGate = disabled ? 1 : 0
	}
	function setLocked(reason) {
		lockReason = reason
		showOfflineBanner = false
		unlocked = false
	}
	// Remember the CallnFax username (never the app password) so the sign-in screen can show it again.
	function rememberUsername() {
		var user = CallnFaxCredentialsCpp.username()
		if (user.length > 0) gateState.lastUsername = user
	}
	function rememberedUsername() {
		var user = CallnFaxCredentialsCpp.username()
		return user.length > 0 ? user : gateState.lastUsername
	}
	function setConfirmed() {
		rememberUsername()
		gateState.lastConfirmed = now()
		gateState.failedAttempts = 0
		gateState.waitUntil = 0
		lockReason = ""
		showOfflineBanner = false
		unlocked = true
	}

	// Start-up decision. Runs once, before the first page is chosen.
	function evaluate() {
		evaluated = true
		if (!CallnFaxCredentialsCpp.hasCredential()) {
			setLocked("none")
			return
		}
		if (gateState.lastConfirmed <= 0) { // App password stored but no record here (fresh profile): check it now.
			setLocked("checking")
			recheck()
			return
		}
		var days = daysSinceConfirmed()
		if (days >= lockDays) {
			setLocked("offline")
			recheck()
			return
		}
		unlocked = true
		lockReason = ""
		showOfflineBanner = days >= bannerDays
		if (days >= recheckDays) recheck() // due: check at every launch
	}

	// Hourly while running: re-check when due, retry every few hours when callnfax.com can't be reached.
	function tick() {
		if (!evaluated) return
		if (!CallnFaxCredentialsCpp.hasCredential()) {
			if (unlocked) setLocked("none")
			return
		}
		var days = daysSinceConfirmed()
		if (unlocked && days >= lockDays) setLocked("offline")
		showOfflineBanner = unlocked && days >= bannerDays
		if (days >= recheckDays && !checking && now() - gateState.lastAttempt >= retryHours * 60 * 60 * 1000) recheck()
	}

	// Re-check the stored app password.
	function recheck() {
		var authorization = CallnFaxCredentialsCpp.basicAuthorization()
		if (authorization.length === 0) {
			setLocked("none")
			return
		}
		request(authorization, function (status) {
			if (status === 200) {
				setConfirmed()
			} else if (status === 401) {
				rememberUsername()
				CallnFaxCredentialsCpp.remove()
				setLocked("rejected")
			} else {
				couldNotVerify()
			}
		})
	}

	function couldNotVerify() {
		if (gateState.lastConfirmed <= 0) {
			setLocked("unverified")
			return
		}
		var days = daysSinceConfirmed()
		if (days >= lockDays) {
			setLocked("offline")
		} else {
			showOfflineBanner = unlocked && days >= bannerDays
		}
	}

	// Sign-in from the CallnFax login screen.
	function login(username, appPassword) {
		if (now() < gateState.waitUntil) {
			loginFinished(-1)
			return
		}
		var authorization = CallnFaxCredentialsCpp.makeBasicAuthorization(username, appPassword)
		request(authorization, function (status) {
			if (status === 200) {
				if (!CallnFaxCredentialsCpp.store(username, appPassword)) {
					loginFinished(-2)
					return
				}
				setConfirmed()
				loginFinished(200)
			} else if (status === 401) {
				gateState.failedAttempts = gateState.failedAttempts + 1
				if (gateState.failedAttempts >= maxFailedAttempts) {
					gateState.failedAttempts = 0
					gateState.waitUntil = now() + waitSeconds * 1000
				}
				loginFinished(401)
			} else {
				loginFinished(0)
			}
		})
	}

	// One request at a time. Only the status code is read.
	property var pendingFinish: null
	function request(authorization, callback) {
		if (pendingFinish) pendingFinish(0) // a newer request replaces an unfinished one
		checking = true
		gateState.lastAttempt = now()
		var xhr = new XMLHttpRequest()
		var finished = false
		var finish = function (status) {
			if (finished) return
			finished = true
			if (pendingFinish === finish) pendingFinish = null
			requestTimeout.stop()
			if (xhr.readyState !== XMLHttpRequest.DONE) xhr.abort()
			checking = false
			console.info("[CallnFax] Account check: " + (status === 200 ? "confirmed" : status === 401 ? "rejected" : "could not verify") + " (HTTP " + status + ")")
			callback(status)
		}
		pendingFinish = finish
		xhr.onreadystatechange = function () {
			if (xhr.readyState === XMLHttpRequest.DONE) finish(xhr.status)
		}
		xhr.open("GET", checkUrl)
		xhr.setRequestHeader("Authorization", authorization)
		xhr.setRequestHeader("Accept", "application/json")
		xhr.send()
		requestTimeout.restart()
	}

	Timer {
		id: requestTimeout
		interval: gate.requestTimeoutMs
		onTriggered: if (gate.pendingFinish) gate.pendingFinish(0)
	}
	Timer {
		interval: 60 * 60 * 1000
		repeat: true
		running: gate.evaluated
		onTriggered: gate.tick()
	}
}
