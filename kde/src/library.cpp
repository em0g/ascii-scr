#include "library.h"

#include <QFile>
#include <QFileInfo>
#include <QLoggingCategory>
#include <QVariantMap>

#include <dlfcn.h>
#include <type_traits>
#include <vector>

Q_LOGGING_CATEGORY(lcLibrary, "asciiss")

namespace asciiss
{

namespace
{

QString s_error;

/// The folder this plugin was loaded from: the engine lies in it too.
QString ownFolder()
{
    Dl_info info{};
    if (dladdr(reinterpret_cast<void *>(&Library::instance), &info) == 0 || !info.dli_fname) {
        return {};
    }
    return QFileInfo(QString::fromLocal8Bit(info.dli_fname)).absolutePath();
}

const Library *load()
{
    const QString path = ownFolder() + QStringLiteral("/asciiss.so");
    void *handle = dlopen(QFile::encodeName(path).constData(), RTLD_NOW | RTLD_LOCAL);
    if (!handle) {
        const char *why = dlerror();
        s_error = QStringLiteral("cannot load %1: %2").arg(path, QString::fromLocal8Bit(why ? why : "?"));
        qCWarning(lcLibrary).noquote() << s_error;
        return nullptr;
    }

    static Library library;
    bool complete = true;
    auto find = [&](auto &fn, const char *name) {
        fn = reinterpret_cast<std::remove_reference_t<decltype(fn)>>(dlsym(handle, name));
        if (!fn) {
            s_error = QStringLiteral("%1 has no %2: it is from another version").arg(path, QLatin1String(name));
            complete = false;
        }
    };
    find(library.start, "asciiss_start");
    find(library.createGl, "asciiss_create_gl");
    find(library.drawTo, "asciiss_draw_to");
    find(library.fps, "asciiss_fps");
    find(library.reload, "asciiss_reload");
    find(library.destroy, "asciiss_destroy");
    find(library.get, "asciiss_get");
    find(library.set, "asciiss_set");
    if (!complete) {
        qCWarning(lcLibrary).noquote() << s_error;
        return nullptr;
    }
    // the settings where the asciiss program keeps them, ~/.config/asciiss
    if (library.start(nullptr) != 1) {
        s_error = QStringLiteral("the engine would not start; its log is ~/.local/share/asciiss/AsciiSS.log");
        qCWarning(lcLibrary).noquote() << s_error;
        return nullptr;
    }
    qCInfo(lcLibrary).noquote() << "engine loaded from" << path;
    return &library;
}

}

const Library *Library::instance()
{
    // once, whichever thread asks first; the others wait for it
    static const Library *const library = load();
    return library;
}

QString Library::error()
{
    instance();
    return s_error;
}

QString Library::value(const QString &key) const
{
    const QByteArray k = key.toUtf8();
    std::vector<char> buffer(4096);
    for (int tries = 0; tries < 4; ++tries) {
        const int n = get(k.constData(), buffer.data(), int(buffer.size()));
        if (n < 0) {
            return {};
        }
        if (size_t(n) < buffer.size()) {
            return QString::fromUtf8(buffer.data(), n);
        }
        buffer.resize(size_t(n) + 1);
    }
    return {};
}

SaverSettings::SaverSettings(QObject *parent)
    : QObject(parent)
    , m_library(Library::instance())
{
}

bool SaverSettings::ready() const
{
    return m_library != nullptr;
}

QString SaverSettings::error() const
{
    return m_library ? QString() : Library::error();
}

QString SaverSettings::file() const
{
    return m_library ? m_library->value(QStringLiteral("file")) : QString();
}

QString SaverSettings::get(const QString &key) const
{
    return m_library ? m_library->value(key) : QString();
}

bool SaverSettings::set(const QString &key, const QString &value)
{
    if (!m_library || m_library->set(key.toUtf8().constData(), value.toUtf8().constData()) != 1) {
        return false;
    }
    Q_EMIT changed();
    return true;
}

QVariantList SaverSettings::list(const QString &key) const
{
    QVariantList items;
    const QString lines = get(key);
    for (const QString &line : lines.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
        const int tab = line.indexOf(QLatin1Char('\t'));
        const QString value = tab < 0 ? line : line.left(tab);
        const QString text = tab < 0 ? line : line.mid(tab + 1);
        items.append(QVariantMap{{QStringLiteral("value"), value}, {QStringLiteral("text"), text}});
    }
    return items;
}

}
