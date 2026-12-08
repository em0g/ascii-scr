// The engine: asciiss.so, the screen saver's C# (../../core, ../../unix) built with NativeAOT
// as a library, which lies next to this plugin. What each function does is in
// ../../unix/src/SaverLibrary.cs. Loaded once for the whole process and never let go of: a
// NativeAOT library cannot be unloaded.
#pragma once

#include <QObject>
#include <QString>
#include <QVariantList>
#include <QtQmlIntegration/qqmlintegration.h>

namespace asciiss
{

struct Library {
    using Proc = void *(*)(const char *name);

    int (*start)(const char *settingsFolder) = nullptr;
    void *(*createGl)(int thumbnail, Proc proc, int core) = nullptr;
    int (*drawTo)(void *engine, unsigned framebuffer, int width, int height) = nullptr;
    int (*fps)(void *engine) = nullptr;
    void (*reload)(void *engine) = nullptr;
    void (*destroy)(void *engine) = nullptr;
    int (*get)(const char *key, char *buffer, int size) = nullptr;
    int (*set)(const char *key, const char *value) = nullptr;

    /// The engine, loaded and started; null if it would not, and then error() says why.
    /// Any thread may ask.
    static const Library *instance();
    static QString error();

    /// A setting or a list, as asciiss_get gives it; empty if there is none.
    QString value(const QString &key) const;
};

/// The screen saver's own settings (~/.config/asciiss/settings.ini, the same as for the
/// asciiss program), for the settings page. Each change is saved at once, as on the Mac.
class SaverSettings : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool ready READ ready CONSTANT)
    Q_PROPERTY(QString error READ error CONSTANT)
    Q_PROPERTY(QString file READ file CONSTANT)

public:
    explicit SaverSettings(QObject *parent = nullptr);

    bool ready() const;
    QString error() const;
    /// Where the settings are, written with every setting in it if it was not there.
    QString file() const;

    /// A setting as section.key, such as general.animation; "" if there is none.
    Q_INVOKABLE QString get(const QString &key) const;
    /// A setting as section.key, or profile, which sets the picture tube from that profile.
    Q_INVOKABLE bool set(const QString &key, const QString &value);
    /// A list from the engine as [{value, text}]: choices:section.key, profiles or shaders.
    Q_INVOKABLE QVariantList list(const QString &key) const;

Q_SIGNALS:
    /// A setting was saved: the previews draw with it from now on.
    void changed();

private:
    const Library *m_library;
};

}
