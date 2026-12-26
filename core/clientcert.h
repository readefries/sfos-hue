// SPDX-License-Identifier: AGPL-3.0-or-later
#pragma once

#include <QDateTime>
#include <QSslCertificate>
#include <QSslConfiguration>
#include <QSslKey>
#include <QString>

// The certificate this app shows to a server that asks for one (mutual TLS), imported from a
// PKCS#12 file and kept as PEM in a file only the user can read. Loaded in the constructor: Qt
// keeps using a connection that was made without the certificate, so it has to be there before
// the first request.
class ClientCert
{
public:
    explicit ClientCert(const QString &storePath);

    // "" when it worked, otherwise what went wrong.
    QString import(const QString &p12Path, const QString &password);
    void remove();

    bool isNull() const { return m_certificate.isNull() || m_key.isNull(); }
    QString name() const;
    QDateTime expiry() const { return m_certificate.expiryDate(); }

    // For QNetworkRequest::setSslConfiguration, per request rather than as the default, so that
    // no other server gets to see the certificate.
    QSslConfiguration sslConfiguration() const;

    // The newest .p12 or .pfx in Downloads or Documents, or "".
    static QString findFile();

private:
    QString m_storePath;
    QSslCertificate m_certificate;
    QSslKey m_key;
};
