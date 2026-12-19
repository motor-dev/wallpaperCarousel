import QtQuick
import qs.Common
import qs.Services
import qs.Modules.Plugins

// Dank Material Shell plugin entry point
PluginComponent {
    id: root

    // DMS's wallpaper library (Settings → Wallpaper → folders): several folders,
    // each optionally recursive, hidden or ticked as a filter. Missing on DMS
    // builds that predate it; then the carousel browses the current wallpaper's
    // folder as before.
    readonly property bool _hasLibraryService: typeof WallpaperLibraryService !== "undefined"
    readonly property bool _useLibrary: _hasLibraryService && WallpaperLibraryService.enabled
    readonly property string _screenName: carousel.overlayScreen?.name ?? ""

    // Held for the plugin's whole life so the list (and the pre-cache built on it)
    // is ready before the first open.
    property bool _holdingLibrary: false
    function _holdLibrary(hold) {
        if (!_hasLibraryService || hold === _holdingLibrary)
            return;
        _holdingLibrary = hold;
        WallpaperLibraryService.refCount += hold ? 1 : -1;
    }

    Carousel {
        id: carousel
        anchors.fill: parent

        wlrNamespace: "dms:plugins:wallpaperCarousel"
        cfg: pluginData ?? {}
        getFocusedScreen: () => CompositorService.getFocusedScreen()

        defaultWallpaperFolder: {
            const p = SessionData.wallpaperPath;
            if (!p || p.startsWith("#"))
                return Paths.strip(Paths.pictures);
            const lastSlash = p.lastIndexOf('/');
            return lastSlash > 0 ? p.substring(0, lastSlash) : Paths.strip(Paths.pictures);
        }

        // Same pool as DMS's own wallpaper picker: visible folders (or only the
        // ticked ones), minus files that do not fit the screen when that filter
        // is on. Sorted by name like the picker's default order.
        libraryEntries: {
            if (!root._useLibrary)
                return null;
            WallpaperLibraryService.revision;
            const pool = WallpaperLibraryService.fitting(WallpaperLibraryService.selected(WallpaperLibraryService.items), root._screenName);
            const nameOf = p => p.substring(p.lastIndexOf('/') + 1);
            const cmp = (a, b) => a < b ? -1 : a > b ? 1 : 0;
            return pool.map(item => ({
                        "path": item.path,
                        "mtime": item.mtime
                    })).sort((a, b) => cmp(nameOf(a.path), nameOf(b.path)) || cmp(a.path, b.path));
        }
        libraryLoaded: root._useLibrary ? WallpaperLibraryService.loaded : true
        libraryEmptyHint: "None of your DankMaterialShell wallpaper folders contain images.\nCheck Settings → Wallpaper."

        currentWallpaperPath: {
            const p = (SessionData.perMonitorWallpaper && carousel.overlayScreen) ? (SessionData.getMonitorWallpaper(carousel.overlayScreen.name) ?? SessionData.wallpaperPath ?? "") : (SessionData.wallpaperPath ?? "");
            // A per-resolution variant is listed under its owning file.
            return root._useLibrary ? WallpaperLibraryService.listedPath(p) : p;
        }

        hasWallpaperConfigured: {
            if (root._useLibrary)
                return true;
            const p = SessionData.wallpaperPath;
            return !(!p || p.startsWith("#"));
        }

        shellSettingsHint: "Open DankMaterialShell Settings → Wallpaper,\nenable DMS wallpaper management and select a wallpaper."
        supportsVideo: true

        scrimColor: Theme.withAlpha(Theme.scrimColor, 0.8)
        searchBackgroundColor: Theme.surfaceContainerHigh
        searchTextColor: Theme.surfaceText
        searchPlaceholderColor: Theme.surfaceVariantText
        searchBorderColor: Theme.outlineMedium
        searchFocusBorderColor: Theme.primary
        fontFamily: Theme.fontFamily
        fontSizeSmall: Theme.fontSizeSmall
        fontSizeMedium: Theme.fontSizeMedium
        fontSizeLarge: Theme.fontSizeLarge
        fontSizeTitle: Theme.fontSizeXLarge
        uiRadius: Theme.cornerRadius
        uiSpacing: Theme.spacingM

        // Each new holder makes the service list the folders again: take a second
        // hold for a moment on open so files added since show up.
        onOverlayVisibleChanged: {
            if (!overlayVisible || !root._holdingLibrary)
                return;
            WallpaperLibraryService.refCount++;
            WallpaperLibraryService.refCount--;
        }

        onWallpaperPicked: (fullPath, screenName) => {
            const path = root._useLibrary ? WallpaperLibraryService.variantPath(fullPath, screenName) : fullPath;
            if (typeof SessionData.applyWallpaperPick === "function") {
                SessionData.applyWallpaperPick(screenName, path);
                return;
            }
            if (SessionData.perMonitorWallpaper && screenName)
                SessionData.setMonitorWallpaper(screenName, path);
            else
                SessionData.setWallpaper(path);
        }
    }

    Component.onCompleted: {
        _holdLibrary(true);
        console.info("WallpaperCarousel: daemon loaded — use 'dms ipc call wallpaperCarousel toggle' to open");
    }
    Component.onDestruction: _holdLibrary(false)
}
