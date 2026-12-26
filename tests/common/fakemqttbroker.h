// SPDX-License-Identifier: AGPL-3.0-or-later
#ifndef FAKEMQTTBROKER_H
#define FAKEMQTTBROKER_H

#include "mqttclient.h"

#include <QFile>
#include <QHash>
#include <QTcpServer>
#include <QTcpSocket>

// Stand-in for an MQTT broker: accepts (or refuses) connections, records what clients
// subscribe to and publish, keeps retained messages and delivers to matching subscriptions.
// Speaks WebSocket too, to clients that begin with a GET.
class FakeMqttBroker : public QTcpServer
{
    Q_OBJECT
public:
    struct Message {
        QString topic;
        QByteArray payload;
        bool retain = false;
    };

    QString user, password;     // what was connected with, last
    int connAckCode = 0;
    bool answerPings = true;
    bool deaf = false;          // connections stay, but nothing gets through, as when the network is gone
    int httpStatus = 101;       // what those get
    int webSockets = 0;
    int connects = 0;
    int pings = 0;
    int pongs = 0;              // to our WebSocket pings
    QStringList subscriptions;
    QList<Message> published;   // by clients
    QHash<QString, QByteArray> retained;

    FakeMqttBroker() { listen(QHostAddress::LocalHost); }

    MqttConfig config(const QString &user = QString(), const QString &password = QString()) const
    {
        MqttConfig config;
        config.host = QStringLiteral("127.0.0.1");
        config.port = serverPort();
        config.user = user;
        config.password = password;
        return config;
    }

    // Only reachable the other way, as from outside the house.
    MqttConfig remoteConfig() const
    {
        MqttConfig config;
        config.remote = QUrl(QStringLiteral("ws://127.0.0.1:%1/mqtt").arg(serverPort()));
        return config;
    }

    static QByteArray fixture(const char *name)
    {
        QFile file(QStringLiteral(FIXTURE_DIR "/") + QString::fromLatin1(name));
        file.open(QIODevice::ReadOnly);
        return file.readAll();
    }

    static bool matches(const QString &filter, const QString &topic)
    {
        const QStringList f = filter.split(QLatin1Char('/'));
        const QStringList t = topic.split(QLatin1Char('/'));
        for (int i = 0; i < f.size(); ++i) {
            if (f.at(i) == QLatin1String("#"))
                return true;
            if (i >= t.size() || (f.at(i) != QLatin1String("+") && f.at(i) != t.at(i)))
                return false;
        }
        return f.size() == t.size();
    }

    // As a device would: to every client with a matching subscription.
    void publish(const QString &topic, const QByteArray &payload, bool retain = false)
    {
        if (retain)
            retained.insert(topic, payload);
        for (auto it = m_subscribed.begin(); it != m_subscribed.end(); ++it) {
            for (const QString &filter : it.value()) {
                if (matches(filter, topic)) {
                    write(it.key(), Mqtt::publishPacket(topic, payload, false));
                    break;
                }
            }
        }
    }

    void dropClients()
    {
        for (QTcpSocket *socket : findChildren<QTcpSocket *>())
            socket->abort();
        m_subscribed.clear();
    }

    QList<Message> publishedTo(const QString &topic) const
    {
        QList<Message> list;
        for (const Message &message : published) {
            if (message.topic == topic)
                list.append(message);
        }
        return list;
    }

protected:
    void incomingConnection(qintptr descriptor) override
    {
        QTcpSocket *socket = new QTcpSocket(this);
        socket->setSocketDescriptor(descriptor);
        Mqtt::Parser *parser = new Mqtt::Parser;
        connect(socket, &QObject::destroyed, this, [this, socket, parser]() {
            m_subscribed.remove(socket);
            m_webSocket.remove(socket);
            delete parser;
        });
        connect(socket, &QTcpSocket::disconnected, socket, &QObject::deleteLater);
        connect(socket, &QTcpSocket::readyRead, this, [this, socket, parser]() {
            if (deaf) {
                socket->readAll();
                return;
            }
            for (const Mqtt::Packet &packet : parser->feed(unwrap(socket, socket->readAll())))
                handle(socket, packet);
        });
    }

private:
    void write(QTcpSocket *socket, const QByteArray &packet)
    {
        if (!m_webSocket.contains(socket)) {
            socket->write(packet);
            return;
        }
        // In two messages with a ping in between, as a server may.
        socket->write(WebSocket::frame(packet.left(1), WebSocket::Binary, false)
                      + WebSocket::frame("hi", WebSocket::Ping, false)
                      + WebSocket::frame(packet.mid(1), WebSocket::Binary, false));
    }

    // Shakes hands, and gives what's in the frames after that.
    QByteArray unwrap(QTcpSocket *socket, const QByteArray &bytes)
    {
        if (!m_webSocket.contains(socket)) {
            if (!bytes.startsWith("GET "))
                return bytes;
            const int at = bytes.indexOf("Sec-WebSocket-Key: ") + 19;
            const QByteArray key = bytes.mid(at, bytes.indexOf("\r\n", at) - at);
            const bool asked = bytes.startsWith("GET /mqtt HTTP/1.1\r\n")
                    && bytes.contains("\r\nSec-WebSocket-Protocol: mqtt\r\n");
            socket->write("HTTP/1.1 " + QByteArray::number(asked ? httpStatus : 400) + " X\r\n"
                          "sec-websocket-accept: " + WebSocket::acceptFor(key) + "\r\n\r\n");
            if (httpStatus == 101) {
                ++webSockets;
                m_webSocket.insert(socket, QByteArray());
            }
            return QByteArray();
        }
        QByteArray &buffer = m_webSocket[socket];
        buffer += bytes;
        QByteArray payload;
        while (buffer.size() >= 6) {
            const int size = quint8(buffer.at(1)) & 0x7f; // tests stay under 126 bytes
            if (!(buffer.at(1) & 0x80) || size >= 126) {
                socket->abort();
                break;
            }
            if (buffer.size() < 6 + size)
                break;
            const int opcode = buffer.at(0) & 0x0f;
            QByteArray body = buffer.mid(6, size);
            for (int i = 0; i < size; ++i)
                body[i] = char(body.at(i) ^ buffer.at(2 + i % 4));
            buffer.remove(0, 6 + size);
            if (opcode == WebSocket::Pong)
                pongs += body == "hi";
            else
                payload += body;
        }
        return payload;
    }

    static QByteArray readString(const QByteArray &data, int *pos)
    {
        const int length = (quint8(data.at(*pos)) << 8) | quint8(data.at(*pos + 1));
        const QByteArray string = data.mid(*pos + 2, length);
        *pos += 2 + length;
        return string;
    }

    void handle(QTcpSocket *socket, const Mqtt::Packet &packet)
    {
        switch (packet.type) {
        case Mqtt::Connect: {
            ++connects;
            int pos = 0;
            readString(packet.body, &pos); // "MQTT"
            const int flags = quint8(packet.body.at(pos + 1));
            pos += 4;
            readString(packet.body, &pos); // client id
            user = (flags & 0x80) ? QString::fromUtf8(readString(packet.body, &pos)) : QString();
            password = (flags & 0x40) ? QString::fromUtf8(readString(packet.body, &pos)) : QString();
            write(socket, QByteArray::fromHex("2002") + char(0) + char(connAckCode));
            if (connAckCode != 0)
                socket->disconnectFromHost();
            break;
        }
        case Mqtt::Subscribe: {
            int pos = 2;
            QStringList filters;
            while (pos < packet.body.size()) {
                filters.append(QString::fromUtf8(readString(packet.body, &pos)));
                ++pos; // QoS
            }
            subscriptions += filters;
            m_subscribed[socket] += filters;
            QByteArray ack = packet.body.left(2);
            ack.append(QByteArray(filters.size(), '\0'));
            write(socket, QByteArray(1, char(0x90)) + char(ack.size()) + ack);
            for (auto it = retained.constBegin(); it != retained.constEnd(); ++it) {
                for (const QString &filter : filters) {
                    if (matches(filter, it.key())) {
                        write(socket, Mqtt::publishPacket(it.key(), it.value(), true));
                        break;
                    }
                }
            }
            break;
        }
        case Mqtt::Publish: {
            Message message;
            if (Mqtt::parsePublish(packet, &message.topic, &message.payload)) {
                message.retain = packet.flags & 1;
                published.append(message);
                emit messagePublished(message.topic, message.payload);
            }
            break;
        }
        case Mqtt::PingReq:
            ++pings;
            if (answerPings)
                write(socket, QByteArray::fromHex("d000"));
            break;
        default:
            break;
        }
    }

    QHash<QTcpSocket *, QStringList> m_subscribed;
    QHash<QTcpSocket *, QByteArray> m_webSocket;    // those that use it, with what's left to read

signals:
    void messagePublished(const QString &topic, const QByteArray &payload);
};

#endif // FAKEMQTTBROKER_H
