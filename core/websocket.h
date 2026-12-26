// SPDX-License-Identifier: AGPL-3.0-or-later
#ifndef WEBSOCKET_H
#define WEBSOCKET_H

#include <QByteArray>
#include <QUrl>

// The client side of WebSocket (RFC 6455) as far as MQTT needs it: binary messages. Sailfish's
// QtWebSockets is 5.5, which can't ask for the "mqtt" subprotocol that brokers insist on.
namespace WebSocket {

enum Opcode {
    Continuation = 0,
    Text = 1,
    Binary = 2,
    Close = 8,
    Ping = 9,
    Pong = 10
};

// key: 16 random bytes, base64.
QByteArray handshake(const QUrl &url, const QByteArray &key);
// What the server must answer to key.
QByteArray acceptFor(const QByteArray &key);
// Client frames are masked, server frames aren't.
QByteArray frame(const QByteArray &payload, int opcode = Binary, bool masked = true);

// Takes the bytes from the server apart.
class Reader
{
public:
    void start(const QByteArray &key);

    // The payload of the messages in there; the rest waits for more bytes.
    QByteArray feed(const QByteArray &bytes);
    bool isOpen() const { return m_open; }
    // The server said no (httpStatus() isn't 101), closed, or sent garbage.
    bool failed() const { return m_failed; }
    int httpStatus() const { return m_httpStatus; }
    // Pongs to send, if any.
    QByteArray takeReplies();

private:
    void readHead(const QByteArray &head);

    QByteArray m_key;
    QByteArray m_buffer;
    QByteArray m_replies;
    bool m_open = false;
    bool m_failed = false;
    int m_httpStatus = 0;
};

} // namespace WebSocket

#endif // WEBSOCKET_H
