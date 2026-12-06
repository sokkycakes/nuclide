"""Title music must actually stop when a downloaded map becomes the real game."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT.parent / "workspace/fteqw/_worktrees/webcore-cpu-renderer/engine/client/m_webcore_menu.c"


def main():
    text = SRC.read_text(encoding="utf-8", errors="replace")
    start = text.index("if (webcore_menu_music_ours && WebcoreMenu_IsRealGame())")
    end = text.index("WebcoreMenu_MusicTick();", start)
    block = text[start:end]
    assert "WebcoreMenu_MusicStop()" in block, block
    # Dropping the ours flag without stopping leaves the mixer playing.
    assert "webcore_menu_music_ours = false;" not in block, block
    print("PASS: real-game hand-off stops title music")


if __name__ == "__main__":
    main()
