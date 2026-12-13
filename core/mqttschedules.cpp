// SPDX-License-Identifier: AGPL-3.0-or-later
#include "mqttschedules.h"

#include "mqttclient.h"
#include "zigbee2mqtt.h"

#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>

namespace {

const QStringList kKinds = {QStringLiteral("wake_up"), QStringLiteral("off"), QStringLiteral("scene")};
const QStringList kScenes = {QStringLiteral("energise"), QStringLiteral("concentrate"), QStringLiteral("read"),
                             QStringLiteral("relax"), QStringLiteral("nightlight"), QStringLiteral("rest")};
const QStringList kDays = {QStringLiteral("monday"), QStringLiteral("tuesday"), QStringLiteral("wednesday"),
                           QStringLiteral("thursday"), QStringLiteral("friday"), QStringLiteral("saturday"),
                           QStringLiteral("sunday")};
// Only for wake_up and scene entries respectively; dropped when the kind changes.
const QStringList kWakeUpKeys = {QStringLiteral("brightness"), QStringLiteral("transition"),
                                 QStringLiteral("turn_off_after_seconds")};

bool isWhole(const QJsonValue &value)
{
    return value.isDouble() && value.toDouble() == qRound64(value.toDouble());
}

} // namespace

const QString MqttSchedules::Topic = QStringLiteral("automations/schedules");

MqttSchedules::MqttSchedules(MqttClient *mqtt, Zigbee2Mqtt *zigbee, QObject *parent)
    : QObject(parent)
    , m_mqtt(mqtt)
    , m_zigbee(zigbee)
{
    connect(m_mqtt, &MqttClient::messageReceived, this, &MqttSchedules::handleMessage);
    connect(m_mqtt, &MqttClient::connected, this, [this] {
        m_mqtt->subscribe(Topic);
        m_emptyTimer.start();
    });
    // A retained message comes right after subscribing; if none does, there's nothing yet.
    m_emptyTimer.setSingleShot(true);
    m_emptyTimer.setInterval(2000);
    connect(&m_emptyTimer, &QTimer::timeout, this, [this] {
        if (!m_loaded) {
            m_loaded = true;
            emit changed();
        }
    });
}

QVariantList MqttSchedules::entries() const
{
    return m_entries.toVariantList();
}

void MqttSchedules::clear()
{
    m_emptyTimer.stop();
    m_entries = QJsonArray();
    m_loaded = false;
    emit changed();
}

QStringList MqttSchedules::targets() const
{
    return m_zigbee->targetNames();
}

QStringList MqttSchedules::scenes() const
{
    return kScenes;
}

QVariantMap MqttSchedules::blank(const QString &kind) const
{
    QJsonObject entry;
    entry.insert(QStringLiteral("name"), QString());
    entry.insert(QStringLiteral("kind"), kKinds.contains(kind) ? kind : kKinds.first());
    entry.insert(QStringLiteral("enabled"), true);
    entry.insert(QStringLiteral("time"), QStringLiteral("07:00"));
    entry.insert(QStringLiteral("days"), QJsonArray());
    entry.insert(QStringLiteral("targets"), QJsonArray());
    if (kind == QLatin1String("scene")) {
        entry.insert(QStringLiteral("scene"), kScenes.first());
    } else if (kind != QLatin1String("off")) {
        entry.insert(QStringLiteral("brightness"), 254);
        entry.insert(QStringLiteral("transition"), 600);
    }
    return entry.toVariantMap();
}

QString MqttSchedules::validate(const QJsonObject &entry, const QStringList &scenes)
{
    static const QRegularExpression clock(QStringLiteral("^([01]\\d|2[0-3]):[0-5]\\d$"));
    static const QRegularExpression sun(QStringLiteral("^(sunrise|sunset)[+-]\\d{1,3}$"));

    if (entry.value(QStringLiteral("name")).toString().trimmed().isEmpty())
        return tr("The schedule needs a name");
    const QString kind = entry.value(QStringLiteral("kind")).toString();
    if (!kKinds.contains(kind))
        return tr("Unknown kind of schedule");
    if (!entry.value(QStringLiteral("enabled")).isBool())
        return tr("It's neither on nor off");
    const QString time = entry.value(QStringLiteral("time")).toString();
    if (!clock.match(time).hasMatch() && !sun.match(time).hasMatch())
        return tr("The time is neither HH:MM nor sunrise or sunset with minutes");
    for (const QJsonValue &day : entry.value(QStringLiteral("days")).toArray()) {
        if (!kDays.contains(day.toString()))
            return tr("Unknown day: %1").arg(day.toString());
    }
    const QJsonArray targets = entry.value(QStringLiteral("targets")).toArray();
    if (targets.isEmpty())
        return tr("Pick at least one light or group");
    for (const QJsonValue &target : targets) {
        if (target.toString().isEmpty())
            return tr("A light or group without a name");
    }
    if (kind == QLatin1String("wake_up")) {
        const QJsonValue brightness = entry.value(QStringLiteral("brightness"));
        if (!isWhole(brightness) || brightness.toInt() < 0 || brightness.toInt() > 254)
            return tr("Brightness is between 0 and 254");
        const QJsonValue transition = entry.value(QStringLiteral("transition"));
        if (!transition.isDouble() || transition.toDouble() < 0)
            return tr("The fade takes zero seconds or more");
        const QJsonValue off = entry.value(QStringLiteral("turn_off_after_seconds"));
        if (!off.isUndefined() && !off.isNull() && (!isWhole(off) || off.toInt() < 0))
            return tr("Turning off afterwards takes zero seconds or more");
    } else if (kind == QLatin1String("scene")) {
        if (!scenes.contains(entry.value(QStringLiteral("scene")).toString()))
            return tr("Unknown scene");
    }
    return QString();
}

void MqttSchedules::handleMessage(const QString &topic, const QByteArray &payload)
{
    if (topic != Topic)
        return;
    const QJsonDocument doc = QJsonDocument::fromJson(payload);
    // An empty payload clears a retained message; anything else that isn't a list is no use.
    if (!doc.isArray() && !payload.trimmed().isEmpty())
        return;
    m_emptyTimer.stop();
    m_entries = doc.array();
    m_loaded = true;
    emit changed();
}

bool MqttSchedules::publish(const QJsonArray &entries)
{
    if (!m_loaded || m_mqtt->state() != MqttClient::Connected)
        return false;
    if (!m_mqtt->publish(Topic, QJsonDocument(entries).toJson(QJsonDocument::Compact), true))
        return false;
    m_entries = entries;
    emit changed();
    return true;
}

QJsonObject MqttSchedules::merged(int index, const QVariantMap &values) const
{
    QJsonObject entry = index >= 0 && index < m_entries.size() ? m_entries.at(index).toObject() : QJsonObject();
    const QJsonObject changes = QJsonObject::fromVariantMap(values);
    for (auto it = changes.constBegin(); it != changes.constEnd(); ++it) {
        // null takes a field away, e.g. an optional one left empty.
        if (it.value().isNull())
            entry.remove(it.key());
        else
            entry.insert(it.key(), it.value());
    }
    const QString kind = entry.value(QStringLiteral("kind")).toString();
    if (kind != QLatin1String("wake_up")) {
        for (const QString &key : kWakeUpKeys)
            entry.remove(key);
    }
    if (kind != QLatin1String("scene"))
        entry.remove(QStringLiteral("scene"));
    return entry;
}

QString MqttSchedules::check(int index, const QVariantMap &values) const
{
    return validate(merged(index, values), kScenes);
}

QString MqttSchedules::save(int index, const QVariantMap &values)
{
    if (!m_loaded || m_mqtt->state() != MqttClient::Connected)
        return tr("The schedules aren't loaded from the broker (yet)");
    if (index >= m_entries.size())
        return tr("That schedule is gone");

    const QJsonObject entry = merged(index, values);
    const QString error = validate(entry, kScenes);
    if (!error.isEmpty())
        return error;
    QJsonArray entries = m_entries;
    if (index >= 0)
        entries.replace(index, entry);
    else
        entries.append(entry);
    return publish(entries) ? QString() : tr("Couldn't send it to the broker");
}

bool MqttSchedules::remove(int index)
{
    if (index < 0 || index >= m_entries.size())
        return false;
    QJsonArray entries = m_entries;
    entries.removeAt(index);
    return publish(entries);
}

bool MqttSchedules::setEnabled(int index, bool enabled)
{
    if (index < 0 || index >= m_entries.size())
        return false;
    QJsonObject entry = m_entries.at(index).toObject();
    entry.insert(QStringLiteral("enabled"), enabled);
    QJsonArray entries = m_entries;
    entries.replace(index, entry);
    return publish(entries);
}
