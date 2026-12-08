#include "power.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>
#include <QDir>
#include <QFile>

namespace asciiss
{

namespace
{

const QString UPower = QStringLiteral("org.freedesktop.UPower");
const QString UPowerPath = QStringLiteral("/org/freedesktop/UPower");
const QString Properties = QStringLiteral("org.freedesktop.DBus.Properties");
const QString OnBattery = QStringLiteral("OnBattery");

QString read(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? QString::fromLatin1(f.readAll()).trimmed() : QString();
}

}

PowerSource::PowerSource(QObject *parent)
    : QObject(parent)
    , m_onBattery(fromSysfs())
{
    // without UPower, or until it answers
    m_poll.setInterval(10000);
    connect(&m_poll, &QTimer::timeout, this, [this] {
        set(fromSysfs());
    });
    m_poll.start();

    QDBusConnection bus = QDBusConnection::systemBus();
    if (bus.isConnected()) {
        bus.connect(UPower, UPowerPath, Properties, QStringLiteral("PropertiesChanged"), this,
                    SLOT(propertiesChanged(QString, QVariantMap, QStringList)));
        ask();
    }
}

bool PowerSource::onBattery() const
{
    return m_onBattery;
}

void PowerSource::ask()
{
    QDBusMessage message = QDBusMessage::createMethodCall(UPower, UPowerPath, Properties, QStringLiteral("Get"));
    message << UPower << OnBattery;
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(message), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *call) {
        call->deleteLater();
        QDBusPendingReply<QDBusVariant> reply = *call;
        if (reply.isError()) {
            return; // no UPower: /sys it is
        }
        m_poll.stop();
        set(reply.value().variant().toBool());
    });
}

void PowerSource::propertiesChanged(const QString &interface, const QVariantMap &changed, const QStringList &invalidated)
{
    if (interface != UPower) {
        return;
    }
    if (changed.contains(OnBattery)) {
        m_poll.stop();
        set(changed.value(OnBattery).toBool());
    } else if (invalidated.contains(OnBattery)) {
        ask();
    }
}

void PowerSource::set(bool onBattery)
{
    if (m_onBattery != onBattery) {
        m_onBattery = onBattery;
        Q_EMIT onBatteryChanged();
    }
}

bool PowerSource::fromSysfs()
{
    // on the battery when a battery is running down, or when there is a mains supply and none
    // of them is on; a desktop has no battery
    const QDir dir(QStringLiteral("/sys/class/power_supply"));
    bool mains = false, online = false, battery = false, discharging = false;
    for (const QString &name : dir.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        const QString path = dir.filePath(name);
        const QString type = read(path + QStringLiteral("/type"));
        if (type == QLatin1String("Battery")) {
            if (read(path + QStringLiteral("/scope")) == QLatin1String("Device")) {
                continue; // a mouse's or a keyboard's
            }
            battery = true;
            discharging = discharging || read(path + QStringLiteral("/status")) == QLatin1String("Discharging");
        } else if (type == QLatin1String("Mains") || type.startsWith(QLatin1String("USB"))) {
            mains = mains || type == QLatin1String("Mains");
            online = online || read(path + QStringLiteral("/online")) == QLatin1String("1");
        }
    }
    return battery && (discharging || (mains && !online));
}

}
