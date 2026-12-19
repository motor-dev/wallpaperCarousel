import QtQuick
import QtMultimedia

// Live preview for the selected video tile. Kept in its own file so that
// Carousel.qml does not import QtMultimedia: Carousel compiles this once with
// Qt.createComponent and, if the module is missing, simply never plays video.
Video {
    autoPlay: true
    loops: MediaPlayer.Infinite
    muted: true
    fillMode: VideoOutput.PreserveAspectCrop
    // Stay transparent until the first frame, so the thumbnail underneath shows
    // instead of a black flash while the decoder starts.
    opacity: position > 0 ? 1 : 0
    Behavior on opacity {
        NumberAnimation {
            duration: 200
        }
    }
}
