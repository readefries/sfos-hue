// SPDX-License-Identifier: AGPL-3.0-or-later
#ifndef MQTTSCHEDULES_H
#define MQTTSCHEDULES_H

#include <QJsonArray>
#include <QObject>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

class MqttClient;
class Zigbee2Mqtt;

// The light schedules the automations container owns, kept as a JSON array on the retained topic
// "automations/schedules" (outside zigbee2mqtt's base topic): wake_up, off and scene entries with a
// time ("HH:MM", "sunset-30", "sunrise+15"), days, and the z2m friendly names they're for.
// The daemon reloads whenever the topic changes and ignores invalid payloads, so every change is
// checked here first and then publishes the whole array, retained. Changes by other clients come
// in through the subscription.
class MqttSchedules : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList entries READ entries NOTIFY changed)
    // Whether the list is known, and so safe to change: a retained list arrived, or none did
    // for a moment after connecting (there are no schedules yet).
    Q_PROPERTY(bool loaded READ isLoaded NOTIFY changed)
public:
    static const QString Topic;     // "automations/schedules"

    MqttSchedules(MqttClient *mqtt, Zigbee2Mqtt *zigbee, QObject *parent = nullptr);

    QVariantList entries() const;
    bool isLoaded() const { return m_loaded; }

    // Forget the list, e.g. when no longer connecting to a broker.
    void clear();

    // z2m friendly names a schedule can be for: lights and groups.
    Q_INVOKABLE QStringList targets() const;
    // The scenes the daemon knows.
    Q_INVOKABLE QStringList scenes() const;
    // An empty entry of a kind, with the usual defaults, to start a form from.
    Q_INVOKABLE QVariantMap blank(const QString &kind) const;

    // index -1 adds. Returns what's wrong with the entry, or nothing once it went out. Fields
    // this doesn't know stay as they were.
    Q_INVOKABLE QString save(int index, const QVariantMap &entry);
    // What save() would say, without sending anything.
    Q_INVOKABLE QString check(int index, const QVariantMap &entry) const;
    Q_INVOKABLE bool remove(int index);
    Q_INVOKABLE bool setEnabled(int index, bool enabled);

    // Empty if valid. For tests and the form.
    static QString validate(const QJsonObject &entry, const QStringList &scenes);

    // For tests and the fake broker: what a message does.
    void handleMessage(const QString &topic, const QByteArray &payload);

signals:
    void changed();

private:
    bool publish(const QJsonArray &entries);
    QJsonObject merged(int index, const QVariantMap &values) const;

    MqttClient *m_mqtt;
    Zigbee2Mqtt *m_zigbee;
    QJsonArray m_entries;
    bool m_loaded = false;
    QTimer m_emptyTimer;
};

#endif // MQTTSCHEDULES_H
