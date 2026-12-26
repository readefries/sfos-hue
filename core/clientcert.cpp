// SPDX-License-Identifier: AGPL-3.0-or-later
#include "clientcert.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSaveFile>
#include <QStandardPaths>

ClientCert::ClientCert(const QString &storePath)
    : m_storePath(storePath)
{
    QFile file(m_storePath);
    if (!file.open(QIODevice::ReadOnly))
        return;
    const QByteArray pem = file.readAll();
    m_certificate = QSslCertificate(pem, QSsl::Pem);
    m_key = QSslKey(pem, QSsl::Rsa, QSsl::Pem);
    if (m_key.isNull())
        m_key = QSslKey(pem, QSsl::Ec, QSsl::Pem);
}

QString ClientCert::import(const QString &p12Path, const QString &password)
{
    QFile file(p12Path);
    if (!file.open(QIODevice::ReadOnly))
        return file.errorString();
    QSslCertificate certificate;
    QSslKey key;
    if (!QSslCertificate::importPkcs12(&file, &key, &certificate, nullptr, password.toUtf8())
            || certificate.isNull() || key.isNull())
        return QCoreApplication::translate("ClientCert", "Not a certificate file, or the wrong password");
    if (certificate.expiryDate() < QDateTime::currentDateTime())
        return QCoreApplication::translate("ClientCert", "This certificate has expired");

    QDir().mkpath(QFileInfo(m_storePath).absolutePath());
    QSaveFile store(m_storePath);
    // Permissions first: the key must never be in a file others can read.
    if (!store.open(QIODevice::WriteOnly)
            || !store.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner)
            || store.write(certificate.toPem() + key.toPem()) < 0
            || !store.commit())
        return store.errorString();
    m_certificate = certificate;
    m_key = key;
    return QString();
}

void ClientCert::remove()
{
    QFile::remove(m_storePath);
    m_certificate = QSslCertificate();
    m_key = QSslKey();
}

QString ClientCert::name() const
{
    return m_certificate.subjectInfo(QSslCertificate::CommonName).join(QStringLiteral(", "));
}

QSslConfiguration ClientCert::sslConfiguration() const
{
    QSslConfiguration configuration = QSslConfiguration::defaultConfiguration();
    if (!isNull()) {
        configuration.setLocalCertificate(m_certificate);
        configuration.setPrivateKey(m_key);
    }
    return configuration;
}

QString ClientCert::findFile()
{
    QFileInfo newest;
    const QStringList dirs = QStringList()
            << QStandardPaths::writableLocation(QStandardPaths::DownloadLocation)
            << QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation);
    for (const QString &dir : dirs) {
        const QFileInfoList files = QDir(dir).entryInfoList(
                    QStringList() << QStringLiteral("*.p12") << QStringLiteral("*.pfx"), QDir::Files);
        for (const QFileInfo &file : files) {
            if (!newest.exists() || file.lastModified() > newest.lastModified())
                newest = file;
        }
    }
    return newest.exists() ? newest.absoluteFilePath() : QString();
}
