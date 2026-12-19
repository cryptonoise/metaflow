# Делает из shared/icon.png (любая пропорция) квадратные иконки для Windows-сборки.
import sys
from pathlib import Path
from PIL import Image

root = Path(__file__).resolve().parents[2]
src = Image.open(root / "shared" / "icon.png").convert("RGBA")
size = 1024
scale = min(size / src.width, size / src.height)
fit = src.resize((max(1, round(src.width * scale)), max(1, round(src.height * scale))), Image.LANCZOS)
canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
canvas.paste(fit, ((size - fit.width) // 2, (size - fit.height) // 2), fit)

out = root / "windows" / "src-tauri" / "icons"
out.mkdir(parents=True, exist_ok=True)
canvas.resize((32, 32), Image.LANCZOS).save(out / "32x32.png")
canvas.resize((128, 128), Image.LANCZOS).save(out / "128x128.png")
canvas.resize((256, 256), Image.LANCZOS).save(out / "128x128@2x.png")
canvas.save(out / "icon.png")
canvas.save(out / "icon.ico", sizes=[(256, 256), (128, 128), (64, 64), (48, 48), (32, 32), (16, 16)])
print("Иконки созданы:", out)
