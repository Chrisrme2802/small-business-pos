from PIL import Image
from pathlib import Path

BASE = Path("assets/icon")
OBJETIVO = 0.65  # 65% del lienzo (encaja perfecto en el círculo adaptativo de Android)

ARCHIVOS = [
    ("official_icono_app_foreground.png", None),
    ("icono_app_monocromo.png", None),
    ("official_icono_app.png", "#E9E6E1"),
]

for nombre, fondo_hex in ARCHIVOS:
    ruta = BASE / nombre
    img = Image.open(ruta).convert("RGBA")
    w, h = img.size

    if fondo_hex is not None:
        # Para official_icono_app.png, usa el alpha del foreground como máscara de recorte
        fg = Image.open(BASE / "official_icono_app_foreground.png").convert("RGBA")
        bbox = fg.getbbox()
    else:
        bbox = img.getbbox()

    recorte = img.crop(bbox)
    rw, rh = recorte.size

    # Escala proporcionalmente para que el lado mayor ocupe el 65% del lienzo
    escala = (min(w, h) * OBJETIVO) / max(rw, rh)
    nuevo_w = round(rw * escala)
    nuevo_h = round(rh * escala)
    escalado = recorte.resize((nuevo_w, nuevo_h), Image.Resampling.LANCZOS)

    # Crea el nuevo lienzo centrado
    if fondo_hex is not None:
        lienzo = Image.new("RGBA", (w, h), fondo_hex)
    else:
        lienzo = Image.new("RGBA", (w, h), (0, 0, 0, 0))

    pos_x = (w - nuevo_w) // 2
    pos_y = (h - nuevo_h) // 2
    lienzo.paste(escalado, (pos_x, pos_y), escalado if fondo_hex is None else None)
    lienzo.save(ruta)
    print(f"Listo: {nombre} ({nuevo_w}x{nuevo_h} px centrado)")