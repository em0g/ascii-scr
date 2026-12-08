// The screen saver in Qt Quick: the engine draws each frame into the framebuffer of a
// QQuickFramebufferObject, on Qt's render thread, in Qt's own OpenGL context, the way the
// .saver on the Mac has it draw into its view. That only works where Qt Quick draws with
// OpenGL: with any other backend (the lock screen's software rendering, after a crash) the
// view fails at once, and the QML shows the still image instead.
#pragma once

#include <QQuickFramebufferObject>
#include <QTimer>
#include <QtQmlIntegration/qqmlintegration.h>

#include <memory>

namespace asciiss
{

struct Shared;

class SaverView : public QQuickFramebufferObject
{
    Q_OBJECT
    QML_ELEMENT
    /// Drawn small, as a preview: set it before the first frame.
    Q_PROPERTY(bool thumbnail READ thumbnail WRITE setThumbnail NOTIFY thumbnailChanged)
    /// Frames are coming: whatever was shown in its place can go.
    Q_PROPERTY(bool running READ running NOTIFY stateChanged)
    /// It gave up, and draws nothing more: show something else.
    Q_PROPERTY(bool failed READ failed NOTIFY stateChanged)
    /// What it is doing, or why it gave up.
    Q_PROPERTY(QString status READ status NOTIFY stateChanged)

public:
    explicit SaverView(QQuickItem *parent = nullptr);
    ~SaverView() override;

    Renderer *createRenderer() const override;

    bool thumbnail() const;
    void setThumbnail(bool thumbnail);
    bool running() const;
    bool failed() const;
    QString status() const;

    /// The settings were changed: the next frame is drawn with them.
    Q_INVOKABLE void reload();

Q_SIGNALS:
    void thumbnailChanged();
    void stateChanged();

protected:
    QSGNode *updatePaintNode(QSGNode *node, UpdatePaintNodeData *data) override;
    void itemChange(ItemChange change, const ItemChangeData &value) override;

private:
    void tick();

    std::shared_ptr<Shared> m_shared;
    QTimer m_timer;
    bool m_thumbnail = false;
    bool m_running = false;
    bool m_failed = false;
    QString m_status;
};

}
