# The screen saver on KDE Plasma 6's lock screen: a wallpaper in which the engine draws live,
# as in the .saver on the Mac, and which shows a still image on the battery. Needs cmake,
# Qt 6 (qt6-declarative), the .NET 10 SDK and clang.
#
#   make                build/package: the wallpaper, with its QML plugin and the engine
#   make install        into ~/.local/share/plasma/wallpapers/io.github.em0g.asciiss
#   make preview        in a window, as the lock screen draws it (b: as on the battery, Esc: close)
#   make check          the preview draws, and shows the still image where it should not draw
#   make greeter        the lock screen itself in a window, with this wallpaper, locking nothing
#   make lock-screen    choose it for the lock screen; the image there now stays, for the battery
#   make uninstall      and the lock screen back to its image

ID      := io.github.em0g.asciiss
DATA    := $(or $(XDG_DATA_HOME),$(HOME)/.local/share)
CONFIG  := $(or $(XDG_CONFIG_HOME),$(HOME)/.config)
DEST    := $(DATA)/plasma/wallpapers/$(ID)
QML     ?= $(or $(shell command -v qml6),/usr/lib/qt6/bin/qml)
GREETER ?= $(firstword $(wildcard /usr/lib/kscreenlocker_greet /usr/libexec/kscreenlocker_greet \
                                  /usr/lib/libexec/kscreenlocker_greet /usr/lib/*/libexec/kscreenlocker_greet))
# the lock screen's settings, for its image
LOCKRC  := --file kscreenlockerrc --group Greeter
IMAGE   := $(shell kreadconfig6 $(LOCKRC) --group Wallpaper --group org.kde.image --group General --key Image 2>/dev/null)

.PHONY: all install uninstall preview check greeter lock-screen clean

all:
	@test -f build/CMakeCache.txt || cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
	cmake --build build

# a new folder in place of the old one: a lock screen or a settings page that has the old
# plugin loaded keeps it, rather than finding it changed under it
install: all
	rm -rf "$(DEST).new"
	mkdir -p "$(dir $(DEST))"
	cp -r build/package "$(DEST).new"
	rm -f "$(DEST).new"/contents/lib/*.qrc
	rm -rf "$(DEST)"
	mv "$(DEST).new" "$(DEST)"
	@echo "installed to $(DEST)"

uninstall:
	@if [ "$$(kreadconfig6 $(LOCKRC) --key WallpaperPlugin)" = "$(ID)" ]; then \
		kwriteconfig6 $(LOCKRC) --key WallpaperPlugin --delete; \
		echo "the lock screen shows its image again"; \
	fi
	rm -rf "$(DEST)"

preview: all
	$(QML) build/preview.qml -- --image "$(IMAGE)"

# a picture of each in build/: drawn live, and the still image (or black) on the battery and
# with Qt Quick's software rendering, as on the lock screen after a crash. Qt writes its log
# to the journal when it is not on a terminal; the greps want it here.
check: export QT_FORCE_STDERR_LOGGING := 1
check: all
	rm -f build/check-*.png
	$(QML) build/preview.qml -- --image "$(IMAGE)" --snap $(CURDIR)/build/check-live.png 6 2>&1 | tee build/check-live.log
	grep -q "wrote .* - Running" build/check-live.log
	$(QML) build/preview.qml -- --image "$(IMAGE)" --battery --snap $(CURDIR)/build/check-battery.png 3 2>&1 | tee build/check-battery.log
	grep -q "wrote .* - On the battery" build/check-battery.log
	QT_QUICK_BACKEND=software $(QML) build/preview.qml -- --image "$(IMAGE)" --snap $(CURDIR)/build/check-software.png 3 2>&1 \
		| tee build/check-software.log
	grep -q "wrote .* - Qt Quick does not draw with OpenGL" build/check-software.log
	@echo "check: all three as they should be; pictures in build/check-*.png"

# kscreenlocker_greet --testing, with settings of its own in build/greeter, so that the real
# lock screen's are left alone; the screen saver's are the same as ever
greeter: install
	@test -n "$(GREETER)" || { echo "no kscreenlocker_greet found; set GREETER=/path/to/it"; exit 1; }
	rm -rf build/greeter
	mkdir -p build/greeter
	-cp "$(CONFIG)/kdeglobals" build/greeter/
	-test -d "$(CONFIG)/asciiss" && ln -s "$(CONFIG)/asciiss" build/greeter/asciiss
	kwriteconfig6 --file "$(CURDIR)/build/greeter/kscreenlockerrc" --group Greeter --key WallpaperPlugin $(ID)
	kwriteconfig6 --file "$(CURDIR)/build/greeter/kscreenlockerrc" --group Greeter --group Wallpaper --group $(ID) \
		--group General --key Image "$(IMAGE)"
	XDG_CONFIG_HOME="$(CURDIR)/build/greeter" "$(GREETER)" --testing

lock-screen: install
	@if [ -z "$$(kreadconfig6 $(LOCKRC) --group Wallpaper --group $(ID) --group General --key Image)" ]; then \
		kwriteconfig6 $(LOCKRC) --group Wallpaper --group $(ID) --group General --key Image "$(IMAGE)"; \
	fi
	kwriteconfig6 $(LOCKRC) --key WallpaperPlugin $(ID)
	@echo "the lock screen shows ASCII Screen Saver on mains power from now on (Meta+L to see it)"

clean:
	rm -rf build
