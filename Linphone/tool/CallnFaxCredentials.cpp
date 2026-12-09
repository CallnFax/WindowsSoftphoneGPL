/*
 * Copyright (c) 2026 CallnFax.
 *
 * This file is part of CallnFax for Windows, based on linphone-desktop.
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <http://www.gnu.org/licenses/>.
 */

#include "CallnFaxCredentials.hpp"

#include <QByteArray>
#include <QCoreApplication>
#include <QDebug>
#include <QQmlEngine>

#ifdef Q_OS_WIN
#include <string>
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
// wincred.h needs windows.h first (kept in a separate block so clang-format does not reorder it)

#include <wincred.h>
#pragma comment(lib, "Advapi32.lib")
#endif

namespace {
#ifdef Q_OS_WIN
constexpr wchar_t kTarget[] = L"CallnFax/callnfax.com";
constexpr wchar_t kComment[] = L"CallnFax app password (used to confirm your CallnFax account)";

// Overwrite a buffer that held the app password before it is released.
void wipe(QByteArray &bytes) {
	if (!bytes.isEmpty()) SecureZeroMemory(bytes.data(), static_cast<SIZE_T>(bytes.size()));
	bytes.clear();
}

// Read the stored credential. Returns false if there is none.
bool readCredential(QString *username, QByteArray *secret) {
	PCREDENTIALW cred = nullptr;
	if (!CredReadW(kTarget, CRED_TYPE_GENERIC, 0, &cred)) return false;
	if (username) *username = cred->UserName ? QString::fromWCharArray(cred->UserName) : QString();
	if (secret && cred->CredentialBlob && cred->CredentialBlobSize > 0)
		*secret = QByteArray(reinterpret_cast<const char *>(cred->CredentialBlob),
		                     static_cast<qsizetype>(cred->CredentialBlobSize));
	if (cred->CredentialBlob && cred->CredentialBlobSize > 0)
		SecureZeroMemory(cred->CredentialBlob, cred->CredentialBlobSize);
	CredFree(cred);
	return true;
}
#endif

// Make the singleton available to QML without touching the app start-up code.
void registerCallnFaxCredentials() {
	qmlRegisterSingletonType<CallnFaxCredentials>(
	    "CallnFaxCredentialsCpp", 1, 0, "CallnFaxCredentialsCpp",
	    [](QQmlEngine *engine, QJSEngine *) -> QObject * { return new CallnFaxCredentials(engine); });
}
} // namespace

Q_COREAPP_STARTUP_FUNCTION(registerCallnFaxCredentials)

CallnFaxCredentials::CallnFaxCredentials(QObject *parent) : QObject(parent) {
}

bool CallnFaxCredentials::store(const QString &username, const QString &appPassword) {
#ifdef Q_OS_WIN
	if (username.isEmpty() || appPassword.isEmpty() || username.size() > CRED_MAX_USERNAME_LENGTH) return false;
	QByteArray secret = appPassword.toUtf8();
	if (secret.size() > CRED_MAX_CREDENTIAL_BLOB_SIZE) {
		wipe(secret);
		return false;
	}
	std::wstring user = username.toStdWString();
	CREDENTIALW cred = {};
	cred.Type = CRED_TYPE_GENERIC;
	cred.TargetName = const_cast<LPWSTR>(kTarget);
	cred.Comment = const_cast<LPWSTR>(kComment);
	cred.UserName = const_cast<LPWSTR>(user.c_str());
	cred.CredentialBlobSize = static_cast<DWORD>(secret.size());
	cred.CredentialBlob = reinterpret_cast<LPBYTE>(secret.data());
	cred.Persist = CRED_PERSIST_LOCAL_MACHINE; // This Windows user on this computer only (no roaming).
	const BOOL ok = CredWriteW(&cred, 0);
	const DWORD error = ok ? 0 : GetLastError();
	wipe(secret);
	if (!ok) qWarning() << "[CallnFax] Could not save the app password in Windows Credential Manager, error" << error;
	return ok == TRUE;
#else
	Q_UNUSED(username);
	Q_UNUSED(appPassword);
	return false;
#endif
}

bool CallnFaxCredentials::hasCredential() const {
#ifdef Q_OS_WIN
	return readCredential(nullptr, nullptr);
#else
	return false;
#endif
}

QString CallnFaxCredentials::username() const {
#ifdef Q_OS_WIN
	QString user;
	if (readCredential(&user, nullptr)) return user;
#endif
	return QString();
}

QString CallnFaxCredentials::basicAuthorization() const {
#ifdef Q_OS_WIN
	QString user;
	QByteArray secret;
	if (!readCredential(&user, &secret) || user.isEmpty() || secret.isEmpty()) {
		wipe(secret);
		return QString();
	}
	QByteArray pair = user.toUtf8() + ':' + secret;
	wipe(secret);
	const QString header = QStringLiteral("Basic ") + QString::fromLatin1(pair.toBase64());
	wipe(pair);
	return header;
#else
	return QString();
#endif
}

bool CallnFaxCredentials::remove() {
#ifdef Q_OS_WIN
	if (CredDeleteW(kTarget, CRED_TYPE_GENERIC, 0)) return true;
	const DWORD error = GetLastError();
	if (error == ERROR_NOT_FOUND) return true;
	qWarning() << "[CallnFax] Could not delete the app password from Windows Credential Manager, error" << error;
	return false;
#else
	return true;
#endif
}

QString CallnFaxCredentials::makeBasicAuthorization(const QString &username, const QString &appPassword) {
	if (username.isEmpty() || appPassword.isEmpty()) return QString();
	QByteArray pair = username.toUtf8() + ':' + appPassword.toUtf8();
	const QString header = QStringLiteral("Basic ") + QString::fromLatin1(pair.toBase64());
#ifdef Q_OS_WIN
	wipe(pair);
#endif
	return header;
}
