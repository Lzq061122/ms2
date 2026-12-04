"""Record continuous, color-faithful Rive output at a fixed simulation rate."""
import argparse
from pathlib import Path
import subprocess
import tempfile

from layout import EVIDENCE, OUT
from prepare import main as build_console
from verify import executable


def record(ffmpeg):
    # Artboard points use the same controls as the live Console.cmd entry.
    clicks = {
        96: (244, 963),    # limited right arm
        154: (424, 743),   # remove armor
        200: (313, 963),   # dual fault
        244: (279, 743),   # restore armor view
        285: (996, 850),   # inspect failed fin 04
        331: (1100, 50),   # tactical page
        392: (934, 51),    # status page
        427: (381, 963),   # recover
        483: (1150, 966),  # restart self test
        506: (800, 490),   # skip
    }
    build_console()
    with tempfile.TemporaryDirectory(prefix="fui-rive-film-") as tmp:
        folder = Path(tmp)
        commands = []
        for i in range(540):
            if i in clicks:
                x, y = clicks[i]
                commands.append(f"pointer click@{x},{y}")
            commands.extend(["advance 2", f"screenshot {i:04}.png"])
        (folder / "commands.txt").write_text("\n".join(commands + ["quit"]), encoding="utf8")
        run = subprocess.run([executable(), str(OUT), "--commands=commands.txt"],
                             cwd=folder, capture_output=True, encoding="utf8", errors="replace")
        errors = [line for line in (run.stdout + run.stderr).splitlines()
                  if line.startswith("err ") or "[error]" in line]
        if run.returncode or errors or len(list(folder.glob("*.png"))) != 540:
            raise RuntimeError(f"Rive capture incomplete: {errors[:4]}")
        output = EVIDENCE / "final" / "engine-replay.mp4"
        output.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run([ffmpeg, "-y", "-loglevel", "error", "-framerate", "30",
                        "-i", str(folder / "%04d.png"), "-c:v", "libx264",
                        "-crf", "16", "-pix_fmt", "yuv420p", "-movflags", "+faststart",
                        str(output)], check=True)
        print(output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--ffmpeg", default="ffmpeg")
    record(parser.parse_args().ffmpeg)

