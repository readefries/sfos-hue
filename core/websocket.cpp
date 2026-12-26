// SPDX-License-Identifier: AGPL-3.0-or-later
#include "websocket.h"

#include <QCryptographicHash>
#include <QUuid>

namespace WebSocket {

namespace {

// More than zigbee2mqtt's device list, which is the largest thing around.
const quint64 kMaxFrame = 16 * 1024 * 1024;
const int kMaxHead = 16 * 1024;

} // namespace

QByteArray handshake(const QUrl &url, const QByteArray &key)
{
    QByteArray path = url.path(QUrl::FullyEncoded).toLatin1();
    if (path.isEmpty())
        path = "/";
    if (url.hasQuery())
        path += '?' + url.query(QUrl::FullyEncoded).toLatin1();
    QByteArray host = url.host(QUrl::FullyEncoded).toLatin1();
    if (host.contains(':'))
        host = '[' + host + ']';
    if (url.port() != -1)
        host += ':' + QByteArray::number(url.port());
    return "GET " + path + " HTTP/1.1\r\n"
           "Host: " + host + "\r\n"
           "Upgrade: websocket\r\n"
           "Connection: Upgrade\r\n"
           "Sec-WebSocket-Key: " + key + "\r\n"
           "Sec-WebSocket-Version: 13\r\n"
           "Sec-WebSocket-Protocol: mqtt\r\n\r\n";
}

QByteArray acceptFor(const QByteArray &key)
{
    return QCryptographicHash::hash(key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11",
                                    QCryptographicHash::Sha1).toBase64();
}

QByteArray frame(const QByteArray &payload, int opcode, bool masked)
{
    QByteArray data;
    data.append(char(0x80 | opcode));
    const int maskBit = masked ? 0x80 : 0;
    const quint64 size = quint64(payload.size());
    int lengthBytes = 0;
    if (size < 126) {
        data.append(char(maskBit | int(size)));
    } else if (size < 65536) {
        data.append(char(maskBit | 126));
        lengthBytes = 2;
    } else {
        data.append(char(maskBit | 127));
        lengthBytes = 8;
    }
    for (int i = lengthBytes - 1; i >= 0; --i)
        data.append(char((size >> (8 * i)) & 0xff));
    if (!masked)
        return data + payload;
    // Against confused proxies, not for secrecy.
    const QByteArray mask = QUuid::createUuid().toRfc4122().left(4);
    data += mask;
    const int start = data.size();
    data += payload;
    for (int i = 0; i < payload.size(); ++i)
        data[start + i] = char(data.at(start + i) ^ mask.at(i % 4));
    return data;
}

void Reader::start(const QByteArray &key)
{
    *this = Reader();
    m_key = key;
}

QByteArray Reader::feed(const QByteArray &bytes)
{
    QByteArray payload;
    if (m_failed)
        return payload;
    m_buffer += bytes;
    if (!m_open) {
        const int end = m_buffer.indexOf("\r\n\r\n");
        if (end < 0) {
            m_failed = m_buffer.size() > kMaxHead;
            return payload;
        }
        readHead(m_buffer.left(end));
        m_buffer.remove(0, end + 4);
        if (m_failed)
            return payload;
    }
    int pos = 0;
    while (m_buffer.size() - pos >= 2) {
        const int opcode = m_buffer.at(pos) & 0x0f;
        const quint8 second = quint8(m_buffer.at(pos + 1));
        int header = 2;
        quint64 size = second & 0x7f;
        const int lengthBytes = size == 126 ? 2 : size == 127 ? 8 : 0;
        if (m_buffer.size() - pos < header + lengthBytes)
            break;
        if (lengthBytes > 0) {
            size = 0;
            for (int i = 0; i < lengthBytes; ++i)
                size = (size << 8) | quint8(m_buffer.at(pos + header + i));
            header += lengthBytes;
        }
        if ((second & 0x80) || size > kMaxFrame) { // servers don't mask
            m_failed = true;
            break;
        }
        if (quint64(m_buffer.size() - pos - header) < size)
            break;
        const QByteArray body = m_buffer.mid(pos + header, int(size));
        pos += header + int(size);
        if (opcode == Close) {
            m_failed = true;
            break;
        }
        if (opcode == Ping)
            m_replies += frame(body, Pong);
        else if (opcode != Pong)
            payload += body; // MQTT is a stream; how it's cut into messages means nothing
    }
    m_buffer.remove(0, pos);
    return payload;
}

QByteArray Reader::takeReplies()
{
    const QByteArray replies = m_replies;
    m_replies.clear();
    return replies;
}

void Reader::readHead(const QByteArray &head)
{
    const QList<QByteArray> lines = head.split('\n');
    m_httpStatus = lines.first().split(' ').value(1).toInt();
    QByteArray accept;
    for (const QByteArray &line : lines) {
        const int colon = line.indexOf(':');
        if (line.left(colon).trimmed().toLower() == "sec-websocket-accept")
            accept = line.mid(colon + 1).trimmed();
    }
    m_open = m_httpStatus == 101 && accept == acceptFor(m_key);
    m_failed = !m_open;
}

} // namespace WebSocket
