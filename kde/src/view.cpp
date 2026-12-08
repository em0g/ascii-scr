#include "view.h"
#include "library.h"

#include <QLoggingCategory>
#include <QMutex>
#include <QOpenGLContext>
#include <QOpenGLExtraFunctions>
#include <QOpenGLFramebufferObject>
#include <QQuickWindow>
#include <QSGRendererInterface>

#include <algorithm>
#include <atomic>
#include <iterator>

Q_DECLARE_LOGGING_CATEGORY(lcLibrary)

// in case Qt's OpenGL headers leave any of these out
#ifndef GL_FRAMEBUFFER_SRGB
#define GL_FRAMEBUFFER_SRGB 0x8DB9
#endif
#ifndef GL_RASTERIZER_DISCARD
#define GL_RASTERIZER_DISCARD 0x8C89
#endif
#ifndef GL_SAMPLER_BINDING
#define GL_SAMPLER_BINDING 0x8919
#endif

namespace asciiss
{

/// What the item (on the GUI thread) and its renderer (on the render thread) tell each other.
struct Shared {
    std::atomic<bool> thumbnail{false};
    std::atomic<bool> reload{false};
    std::atomic<bool> failed{false};
    std::atomic<int> frames{0};
    std::atomic<int> fps{30};

    QString status()
    {
        QMutexLocker locked(&m_lock);
        return m_status;
    }

    void fail(const QString &why)
    {
        if (failed.exchange(true)) {
            return;
        }
        {
            QMutexLocker locked(&m_lock);
            m_status = why;
        }
        qCWarning(lcLibrary).noquote() << "the screen saver gave up:" << why;
    }

private:
    QMutex m_lock;
    QString m_status = QStringLiteral("starting");
};

namespace
{

constexpr int Units = 4; // the texture units the engine draws with: the shader scenes' four channels

struct Store {
    GLenum name;
    GLint engine;
};

// how the engine sends and reads pixels: rows packed tight, no buffer objects in between
constexpr Store PixelStore[] = {
    {GL_UNPACK_ALIGNMENT, 1},
    {GL_UNPACK_ROW_LENGTH, 0},
    {GL_UNPACK_SKIP_ROWS, 0},
    {GL_UNPACK_SKIP_PIXELS, 0},
    {GL_PACK_ALIGNMENT, 1},
    {GL_PACK_ROW_LENGTH, 0},
    {GL_PACK_SKIP_ROWS, 0},
    {GL_PACK_SKIP_PIXELS, 0},
};

// all off while the engine draws
constexpr GLenum Capabilities[] = {
    GL_BLEND,
    GL_DEPTH_TEST,
    GL_STENCIL_TEST,
    GL_SCISSOR_TEST,
    GL_CULL_FACE,
    GL_POLYGON_OFFSET_FILL,
    GL_SAMPLE_ALPHA_TO_COVERAGE,
    GL_SAMPLE_COVERAGE,
    GL_RASTERIZER_DISCARD,
    GL_FRAMEBUFFER_SRGB,
};

/// Qt Quick draws with the same context. The engine sets some of these once, as in a context
/// of its own, and Qt may leave others on: so they are set the way the engine wants them for
/// each frame, and Qt's are put back afterwards. Only for desktop OpenGL 3.3 or later.
class GlState
{
public:
    explicit GlState(QOpenGLContext *context)
        : f(context->extraFunctions())
    {
        f->glGetIntegerv(GL_FRAMEBUFFER_BINDING, &m_framebuffer);
        f->glGetIntegerv(GL_VIEWPORT, m_viewport);
        f->glGetIntegerv(GL_CURRENT_PROGRAM, &m_program);
        f->glGetIntegerv(GL_VERTEX_ARRAY_BINDING, &m_vertexArray);
        f->glGetIntegerv(GL_ARRAY_BUFFER_BINDING, &m_arrayBuffer);
        f->glGetIntegerv(GL_PIXEL_PACK_BUFFER_BINDING, &m_packBuffer);
        f->glGetIntegerv(GL_PIXEL_UNPACK_BUFFER_BINDING, &m_unpackBuffer);
        f->glGetIntegerv(GL_ACTIVE_TEXTURE, &m_activeTexture);
        for (int i = 0; i < Units; ++i) {
            f->glActiveTexture(GL_TEXTURE0 + i);
            f->glGetIntegerv(GL_TEXTURE_BINDING_2D, &m_textures[i]);
            f->glGetIntegerv(GL_SAMPLER_BINDING, &m_samplers[i]);
            f->glBindSampler(i, 0);
        }
        f->glActiveTexture(GL_TEXTURE0);
        for (size_t i = 0; i < std::size(PixelStore); ++i) {
            f->glGetIntegerv(PixelStore[i].name, &m_pixelStore[i]);
            f->glPixelStorei(PixelStore[i].name, PixelStore[i].engine);
        }
        for (size_t i = 0; i < std::size(Capabilities); ++i) {
            m_enabled[i] = f->glIsEnabled(Capabilities[i]);
            f->glDisable(Capabilities[i]);
        }
        f->glGetBooleanv(GL_COLOR_WRITEMASK, m_colorMask);
        f->glColorMask(GL_TRUE, GL_TRUE, GL_TRUE, GL_TRUE);
        f->glBindBuffer(GL_PIXEL_PACK_BUFFER, 0);
        f->glBindBuffer(GL_PIXEL_UNPACK_BUFFER, 0);
    }

    ~GlState()
    {
        f->glBindFramebuffer(GL_FRAMEBUFFER, GLuint(m_framebuffer));
        f->glViewport(m_viewport[0], m_viewport[1], m_viewport[2], m_viewport[3]);
        f->glUseProgram(GLuint(m_program));
        f->glBindVertexArray(GLuint(m_vertexArray));
        f->glBindBuffer(GL_ARRAY_BUFFER, GLuint(m_arrayBuffer));
        f->glBindBuffer(GL_PIXEL_PACK_BUFFER, GLuint(m_packBuffer));
        f->glBindBuffer(GL_PIXEL_UNPACK_BUFFER, GLuint(m_unpackBuffer));
        for (int i = 0; i < Units; ++i) {
            f->glActiveTexture(GL_TEXTURE0 + i);
            f->glBindTexture(GL_TEXTURE_2D, GLuint(m_textures[i]));
            f->glBindSampler(i, GLuint(m_samplers[i]));
        }
        f->glActiveTexture(GLenum(m_activeTexture));
        for (size_t i = 0; i < std::size(PixelStore); ++i) {
            f->glPixelStorei(PixelStore[i].name, m_pixelStore[i]);
        }
        for (size_t i = 0; i < std::size(Capabilities); ++i) {
            if (m_enabled[i]) {
                f->glEnable(Capabilities[i]);
            }
        }
        f->glColorMask(m_colorMask[0], m_colorMask[1], m_colorMask[2], m_colorMask[3]);
    }

    GlState(const GlState &) = delete;
    GlState &operator=(const GlState &) = delete;

private:
    QOpenGLExtraFunctions *f;
    GLint m_framebuffer = 0, m_viewport[4] = {}, m_program = 0, m_vertexArray = 0, m_arrayBuffer = 0;
    GLint m_packBuffer = 0, m_unpackBuffer = 0, m_activeTexture = GL_TEXTURE0;
    GLint m_textures[Units] = {}, m_samplers[Units] = {};
    GLint m_pixelStore[std::size(PixelStore)] = {};
    GLboolean m_enabled[std::size(Capabilities)] = {};
    GLboolean m_colorMask[4] = {GL_TRUE, GL_TRUE, GL_TRUE, GL_TRUE};
};

/// The engine looks up OpenGL's entry points through Qt: EGL's on Wayland, GLX's on X11.
void *lookup(const char *name)
{
    QOpenGLContext *context = QOpenGLContext::currentContext();
    return context ? reinterpret_cast<void *>(context->getProcAddress(name)) : nullptr;
}

const QString TheLog = QStringLiteral("its log is ~/.local/share/asciiss/AsciiSS.log");

class SaverRenderer final : public QQuickFramebufferObject::Renderer
{
public:
    explicit SaverRenderer(std::shared_ptr<Shared> shared)
        : m_shared(std::move(shared))
    {
    }

    ~SaverRenderer() override
    {
        // on the render thread with the context current, as Qt has it; without a context the
        // engine's textures and programs went with it
        QOpenGLContext *context = QOpenGLContext::currentContext();
        if (m_engine && context) {
            GlState state(context);
            m_library->destroy(m_engine);
        }
    }

    QOpenGLFramebufferObject *createFramebufferObject(const QSize &size) override
    {
        QOpenGLFramebufferObjectFormat format;
        format.setAttachment(QOpenGLFramebufferObject::NoAttachment);
        format.setInternalTextureFormat(GL_RGBA8);
        return new QOpenGLFramebufferObject(size, format);
    }

    void render() override
    {
        QOpenGLContext *context = QOpenGLContext::currentContext();
        QOpenGLFramebufferObject *fbo = framebufferObject();
        if (!context || !fbo || m_shared->failed || (!m_engine && !start(context))) {
            return;
        }
        GlState state(context);
        if (m_shared->reload.exchange(false)) {
            m_library->reload(m_engine);
        }
        const int drawn = m_library->drawTo(m_engine, fbo->handle(), fbo->width(), fbo->height());
        if (drawn > 0) {
            m_failures = 0;
            m_shared->frames.fetch_add(1);
            return;
        }
        // nothing to draw yet (it is too small), or it went wrong: black meanwhile
        fbo->bind();
        context->functions()->glViewport(0, 0, fbo->width(), fbo->height());
        context->functions()->glClearColor(0, 0, 0, 1);
        context->functions()->glClear(GL_COLOR_BUFFER_BIT);
        if (drawn < 0 && ++m_failures >= 30) {
            m_shared->fail(QStringLiteral("the engine failed 30 frames in a row; ") + TheLog);
        }
    }

private:
    bool start(QOpenGLContext *context)
    {
        m_library = Library::instance();
        if (!m_library) {
            m_shared->fail(Library::error());
            return false;
        }
        const QSurfaceFormat format = context->format();
        if (context->isOpenGLES() || format.version() < qMakePair(3, 3)) {
            m_shared->fail(QStringLiteral("Qt Quick draws with OpenGL%1 %2.%3, and the screen saver needs OpenGL 3.3")
                               .arg(context->isOpenGLES() ? QStringLiteral(" ES") : QString())
                               .arg(format.majorVersion())
                               .arg(format.minorVersion()));
            return false;
        }
        {
            GlState state(context);
            m_engine = m_library->createGl(m_shared->thumbnail ? 1 : 0, &lookup, 1);
        }
        if (!m_engine) {
            m_shared->fail(QStringLiteral("the engine would not draw; ") + TheLog);
            return false;
        }
        m_shared->fps = std::clamp(m_library->fps(m_engine), 10, 120);
        return true;
    }

    std::shared_ptr<Shared> m_shared;
    const Library *m_library = nullptr;
    void *m_engine = nullptr;
    int m_failures = 0;
};

}

SaverView::SaverView(QQuickItem *parent)
    : QQuickFramebufferObject(parent)
    , m_shared(std::make_shared<Shared>())
{
    // the engine draws as OpenGL has it, from the bottom up; Qt Quick reads the texture from the top
    setMirrorVertically(true);
    m_timer.setTimerType(Qt::PreciseTimer);
    m_timer.setInterval(1000 / 30);
    connect(&m_timer, &QTimer::timeout, this, &SaverView::tick);
}

SaverView::~SaverView() = default;

QQuickFramebufferObject::Renderer *SaverView::createRenderer() const
{
    // on the render thread, while the GUI thread waits
    m_shared->thumbnail = m_thumbnail;
    return new SaverRenderer(m_shared);
}

QSGNode *SaverView::updatePaintNode(QSGNode *node, UpdatePaintNodeData *data)
{
    // the lock screen falls back to software rendering after a crash: then nothing is
    // drawn here, and the QML shows the still image
    QQuickWindow *w = window();
    if (!node && (!w || w->rendererInterface()->graphicsApi() != QSGRendererInterface::OpenGL)) {
        m_shared->fail(QStringLiteral("Qt Quick is not drawing with OpenGL here"));
        return nullptr;
    }
    return QQuickFramebufferObject::updatePaintNode(node, data);
}

void SaverView::itemChange(ItemChange change, const ItemChangeData &value)
{
    QQuickFramebufferObject::itemChange(change, value);
    if (change == ItemSceneChange || change == ItemVisibleHasChanged) {
        if (window() && isVisible() && !m_failed) {
            m_timer.start();
        } else {
            m_timer.stop();
        }
    }
}

void SaverView::tick()
{
    // a frame as often as the engine wants one; Qt draws it with the next one of its own
    const int interval = 1000 / std::max(m_shared->fps.load(), 1);
    if (m_timer.interval() != interval) {
        m_timer.setInterval(interval);
    }
    update();

    const bool failed = m_shared->failed;
    const bool running = !failed && m_shared->frames > 0;
    const QString status = running ? QStringLiteral("running") : m_shared->status();
    if (failed) {
        m_timer.stop();
    }
    if (running != m_running || failed != m_failed || status != m_status) {
        m_running = running;
        m_failed = failed;
        m_status = status;
        Q_EMIT stateChanged();
    }
}

bool SaverView::thumbnail() const
{
    return m_thumbnail;
}

void SaverView::setThumbnail(bool thumbnail)
{
    if (m_thumbnail != thumbnail) {
        m_thumbnail = thumbnail;
        Q_EMIT thumbnailChanged();
    }
}

bool SaverView::running() const
{
    return m_running;
}

bool SaverView::failed() const
{
    return m_failed;
}

QString SaverView::status() const
{
    return m_status;
}

void SaverView::reload()
{
    m_shared->reload = true;
    update();
}

}
