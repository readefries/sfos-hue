// SPDX-License-Identifier: AGPL-3.0-or-later
#ifndef MQTTCLIENT_H
#define MQTTCLIENT_H

#include "websocket.h"

#include <QByteArray>
#include <QList>
#include <QObject>
#include <QPointer>
#include <QSslConfiguration>
#include <QStringList>
#include <QTimer>
#include <QUrl>

class QTcpSocket;

// The bit of MQTT 3.1.1 a zigbee2mqtt client needs: connect with a user name and password,
// subscribe, and publish and receive with QoS 0. Sailfish's Qt 5.6 has no QtMqtt.
namespace Mqtt {

enum PacketType {
    Connect = 1,
    ConnAck = 2,
    Publish = 3,
    Subscribe = 8,
    SubAck = 9,
    PingReq = 12,
    PingResp = 13,
    Disconnect = 14
};

struct Packet {
    int type = 0;
    int flags = 0;
    QByteArray body;
};

QByteArray connectPacket(const QString &clientId, const QString &user, const QString &password,
                         int keepAliveSecs);
QByteArray subscribePacket(quint16 packetId, const QStringList &topics);
QByteArray publishPacket(const QString &topic, const QByteArray &payload, bool retain = false);
QByteArray pingPacket();
QByteArray disconnectPacket();

// Of a PUBLISH packet (any QoS); false if it's malformed.
bool parsePublish(const Packet &packet, QString *topic, QByteArray *payload);

// Splits the bytes from the broker into packets.
class Parser
{
public:
    // Complete packets; the rest waits for more bytes. Sets failed() on garbage.
    QList<Packet> feed(const QByteArray &bytes);
    bool failed() const { return m_failed; }
    void reset();

private:
    QByteArray m_buffer;
    bool m_failed = false;
};

} // namespace Mqtt

struct MqttConfig {
    QString host;
    int port = 1883;
    QString user;
    QString password;

    // The same broker for when it can't be reached at host: MQTT over WebSocket, wss://...
    QUrl remote;
    QSslConfiguration ssl;  // for remote, with the client certificate if there is one

    bool hasLocal() const { return !host.isEmpty() && port > 0 && port < 65536; }
    bool hasRemote() const { return remote.isValid() && !remote.host().isEmpty(); }
    bool isValid() const { return hasLocal() || hasRemote(); }
};

// Connection to a broker that keeps itself up: it reconnects with exponential backoff and
// subscribes again each time. Every attempt starts at home and moves on to the remote address
// when the broker isn't there, so at home nothing depends on the internet. A broker refusing the user name or password is final, until the
// config changes or start() is called again.
class MqttClient : public QObject
{
    Q_OBJECT
public:
    enum State {
        Idle,
        Connecting,
        Connected,
        WaitingToReconnect,
        Refused         // bad user name or password, or not authorised
    };
    Q_ENUM(State)

    explicit MqttClient(QObject *parent = nullptr);
    ~MqttClient() override;

    void setConfig(const MqttConfig &config);
    MqttConfig config() const { return m_config; }
    State state() const { return m_state; }
    // Connected, or connecting, through the remote address.
    bool isRemote() const { return m_remote; }

    void setReconnectDelays(int initialMsecs, int maxMsecs);
    void setKeepAlive(int secs);
    void setTimeout(int msecs);
    // How long the broker at home gets when there's a remote address too.
    void setLocalTimeout(int msecs) { m_localTimeout = msecs; }
    // How long the broker gets to answer checkAlive().
    void setProbeTimeout(int msecs) { m_probe.setInterval(msecs); }

    // Kept, and subscribed again after every reconnect.
    void subscribe(const QString &topicFilter);
    // Takes effect on the next connect.
    void clearSubscriptions() { m_subscriptions.clear(); }
    // QoS 0: false (and nothing sent) when not connected. When the connection turns out to be
    // dead (the phone changed networks), it's sent again over the next one.
    bool publish(const QString &topic, const QByteArray &payload, bool retain = false);

public slots:
    void start();
    void stop();
    void reconnectNow();
    // Reconnects right away if the broker doesn't answer. A network that's gone doesn't close
    // the connection; without this it takes the keep-alive to notice.
    void checkAlive();

signals:
    void stateChanged(MqttClient::State state);
    void connected();
    void messageReceived(const QString &topic, const QByteArray &payload);
    void errorOccurred(const QString &error);

private:
    void open();
    void connectTo(bool remote);
    void send(const QByteArray &packet);
    void sendConnect();
    void sendPing();
    void onPong();
    void onReadyRead();
    void handle(const Mqtt::Packet &packet);
    void fail(const QString &error);
    void scheduleReconnect();
    void teardown();
    void setState(State state);

    MqttConfig m_config;
    State m_state = Idle;
    QPointer<QTcpSocket> m_socket;
    Mqtt::Parser m_parser;
    WebSocket::Reader m_webSocket;  // around the packets, when remote
    bool m_remote = false;
    QStringList m_subscriptions;
    quint16 m_nextPacketId = 1;
    bool m_awaitingPong = false;

    // Published, but not known to have arrived. A pong says that everything before its ping has.
    struct Unconfirmed {
        QString topic;
        QByteArray packet;
        qint64 at;
        bool pinged;    // there's been a ping after it
    };
    QList<Unconfirmed> m_unconfirmed;
    int m_pings = 0;    // without a pong yet

    QTimer m_reconnectTimer;
    QTimer m_watchdog;  // connecting takes too long
    QTimer m_probe;     // for checkAlive()
    QTimer m_keepAlive; // ping, and notice when the pong doesn't come
    int m_timeout = 15 * 1000;
    int m_localTimeout = 1500;
    int m_initialDelay = 1000;
    int m_maxDelay = 60 * 1000;
    int m_reconnectDelay = 1000;
    int m_keepAliveSecs = 60;
};

#endif // MQTTCLIENT_H
