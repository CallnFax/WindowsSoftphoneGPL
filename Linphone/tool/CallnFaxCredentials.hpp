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

#ifndef CALLNFAX_CREDENTIALS_H_
#define CALLNFAX_CREDENTIALS_H_

#include <QObject>
#include <QString>

// CallnFax: minimal wrapper around Windows Credential Manager for the CallnFax app password.
// It keeps ONE generic credential for the current Windows user:
//   target "CallnFax/callnfax.com", user name = CallnFax username, secret = CallnFax app password.
// The secret is never written to the config file or the logs. On other systems every call fails safely.
// Exposed to QML as the singleton "CallnFaxCredentialsCpp" (import CallnFaxCredentialsCpp).
class CallnFaxCredentials : public QObject {
	Q_OBJECT
public:
	explicit CallnFaxCredentials(QObject *parent = nullptr);

	// Save (or replace) the username and app password. Returns false if it could not be saved.
	Q_INVOKABLE bool store(const QString &username, const QString &appPassword);
	// True if a CallnFax credential is stored for this Windows user.
	Q_INVOKABLE bool hasCredential() const;
	// The stored CallnFax username, or an empty string.
	Q_INVOKABLE QString username() const;
	// "Authorization" header value built from the stored credential ("Basic ..."), or an empty string.
	Q_INVOKABLE QString basicAuthorization() const;
	// Delete the stored credential. Returns true if no credential is stored afterwards.
	Q_INVOKABLE bool remove();

	// "Authorization" header value for a username and app password typed on the login screen.
	Q_INVOKABLE static QString makeBasicAuthorization(const QString &username, const QString &appPassword);
};

#endif
