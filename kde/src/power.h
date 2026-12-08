// Whether the computer runs on its battery: then the lock screen shows the still image and
// the graphics card can rest. UPower says so, and says when it changes; without UPower the
// power supplies in /sys are read now and then.
#pragma once

#include <QObject>
#include <QStringList>
#include <QTimer>
#include <QVariantMap>
#include <QtQmlIntegration/qqmlintegration.h>

namespace asciiss
{

class PowerSource : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool onBattery READ onBattery NOTIFY onBatteryChanged)

public:
    explicit PowerSource(QObject *parent = nullptr);

    bool onBattery() const;

Q_SIGNALS:
    void onBatteryChanged();

private Q_SLOTS:
    void propertiesChanged(const QString &interface, const QVariantMap &changed, const QStringList &invalidated);

private:
    void ask();
    void set(bool onBattery);
    static bool fromSysfs();

    bool m_onBattery;
    QTimer m_poll;
};

}
