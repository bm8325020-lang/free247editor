from __future__ import annotations

import os
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parent.parent
WEB_DIR = PROJECT_ROOT / "web"

VIDEO_EXT = {".mkv", ".mp4", ".m4v", ".webm", ".avi", ".mov", ".ts", ".m2ts", ".wmv", ".flv", ".mpg", ".mpeg"}
AUDIO_EXT = {".mp3", ".flac", ".wav", ".ogg", ".oga", ".m4a", ".opus", ".aac", ".wma"}

ASPECTS = {"9:16": (1080, 1920), "16:9": (1920, 1080)}


def _paths(value: str) -> list[Path]:
    return [Path(p).expanduser().resolve() for p in value.split(os.pathsep) if p.strip()]


@dataclass(frozen=True)
class Settings:
    home: Path
    library: list[Path]
    music: list[Path]
    whisper_model: str
    whisper_device: str
    whisper_compute: str
    workers: int
    detector: str
    detector_threshold: float
    font: str
    x264_preset: str
    crf: int
    host: str
    port: int

    @property
    def db_path(self) -> Path:
        return self.home / "cliper.db"

    @property
    def thumbs(self) -> Path:
        return self.home / "thumbs"

    @property
    def cache(self) -> Path:
        return self.home / "cache"

    @property
    def work(self) -> Path:
        return self.home / "work"

    @property
    def renders(self) -> Path:
        return self.home / "renders"

    def ensure_dirs(self) -> None:
        for d in (self.home, self.thumbs, self.cache, self.work, self.renders, *self.library, *self.music):
            d.mkdir(parents=True, exist_ok=True)


@lru_cache(maxsize=1)
def get_settings() -> Settings:
    e = os.environ.get
    home = Path(e("CLIPER_HOME", str(PROJECT_ROOT / "data"))).expanduser().resolve()
    s = Settings(
        home=home,
        library=_paths(e("CLIPER_LIBRARY", str(PROJECT_ROOT / "library" / "video"))),
        music=_paths(e("CLIPER_MUSIC", str(PROJECT_ROOT / "library" / "music"))),
        whisper_model=e("CLIPER_WHISPER_MODEL", "small"),
        whisper_device=e("CLIPER_WHISPER_DEVICE", "auto"),
        whisper_compute=e("CLIPER_WHISPER_COMPUTE", "default"),
        workers=max(1, int(e("CLIPER_WORKERS", "1"))),
        detector=e("CLIPER_DETECTOR", "adaptive"),
        detector_threshold=float(e("CLIPER_DETECTOR_THRESHOLD", "0")),
        font=e("CLIPER_FONT", "DejaVu Sans"),
        x264_preset=e("CLIPER_X264_PRESET", "medium"),
        crf=int(e("CLIPER_CRF", "18")),
        host=e("CLIPER_HOST", "127.0.0.1"),
        port=int(e("CLIPER_PORT", "8787")),
    )
    s.ensure_dirs()
    return s
