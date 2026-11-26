import os
import math
from PIL import Image, ImageDraw, ImageFont

def create_mascot_assets():
    dirs = [
        os.path.join("assets", "mascot"),
        os.path.join("android", "app", "src", "main", "res", "drawable")
    ]
    for d in dirs:
        os.makedirs(d, exist_ok=True)

    levels = [
        {"name": "max_completed", "level": "completed", "color": (59, 130, 246), "mood": "happy"},
        {"name": "max_level_1", "level": "1", "color": (71, 85, 105), "mood": "calm"},
        {"name": "max_level_2", "level": "2", "color": (20, 148, 136), "mood": "waiting"},
        {"name": "max_level_3", "level": "3", "color": (217, 119, 6), "mood": "impatient"},
        {"name": "max_level_4", "level": "4", "color": (234, 88, 12), "mood": "angry"},
        {"name": "max_level_5", "level": "5", "color": (220, 38, 38), "mood": "furious"},
        {"name": "max_level_6", "level": "6", "color": (185, 28, 28), "mood": "inferno"},
    ]

    size = 256
    center = (128, 136)

    for item in levels:
        im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        draw = ImageDraw.Draw(im)
        mood = item["mood"]
        primary = item["color"]

        # If inferno, draw background fire aura
        if mood == "inferno":
            for r in range(110, 80, -6):
                alpha = int(90 * (110 - r) / 30)
                draw.ellipse([128 - r, 128 - r - 10, 128 + r, 128 + r + 20], fill=(249, 115, 22, alpha))
            for i in range(12):
                angle = i * (math.pi / 6)
                fx = 128 + math.cos(angle) * 85
                fy = 115 + math.sin(angle) * 80
                draw.ellipse([fx - 14, fy - 22, fx + 14, fy + 16], fill=(251, 191, 36, 180))

        # Steam puffs for furious or angry
        if mood in ("angry", "furious", "inferno"):
            steam_color = (240, 240, 240, 180)
            draw.ellipse([28, 90, 52, 114], fill=steam_color)
            draw.ellipse([20, 78, 38, 96], fill=steam_color)
            draw.ellipse([204, 90, 228, 114], fill=steam_color)
            draw.ellipse([218, 78, 236, 96], fill=steam_color)

        # Mascot Body (Stout, muscular beast/bull mascot)
        body_col = primary
        draw.ellipse([48, 64, 208, 216], fill=body_col, outline=(15, 23, 42, 230), width=4)

        # Horns / Ears
        horn_col = (254, 240, 138) if mood != "inferno" else (249, 115, 22)
        # Left horn
        draw.polygon([(64, 76), (40, 28), (86, 62)], fill=horn_col, outline=(15, 23, 42, 230))
        # Right horn
        draw.polygon([(192, 76), (216, 28), (170, 62)], fill=horn_col, outline=(15, 23, 42, 230))

        # Sweatband
        band_col = (37, 99, 235) if mood == "happy" else ((225, 29, 72) if mood in ("angry", "furious", "inferno") else (51, 65, 85))
        draw.rectangle([54, 82, 202, 104], fill=band_col, outline=(15, 23, 42, 200), width=3)
        # Sweatband logo
        draw.ellipse([120, 86, 136, 100], fill=(255, 255, 255, 230))

        # Eyes & Eyebrows based on mood
        if mood == "happy":
            # Curved happy eyes (closed arches)
            draw.arc([78, 116, 108, 142], start=190, end=350, fill=(255, 255, 255), width=5)
            draw.arc([148, 116, 178, 142], start=190, end=350, fill=(255, 255, 255), width=5)
            # Big smile
            draw.arc([92, 138, 164, 182], start=20, end=160, fill=(255, 255, 255), width=5)
            # Rosy cheeks
            draw.ellipse([64, 146, 84, 162], fill=(244, 114, 182, 160))
            draw.ellipse([172, 146, 192, 162], fill=(244, 114, 182, 160))
            # Flexing arms with thumbs up
            draw.ellipse([24, 130, 56, 170], fill=body_col, outline=(15, 23, 42), width=3)
            draw.ellipse([200, 130, 232, 170], fill=body_col, outline=(15, 23, 42), width=3)
            # Medal or sparkle
            draw.ellipse([120, 188, 136, 204], fill=(250, 204, 21), outline=(180, 83, 9), width=2)
        elif mood == "calm":
            # Normal round eyes
            draw.ellipse([80, 116, 104, 140], fill=(255, 255, 255), outline=(15, 23, 42), width=2)
            draw.ellipse([152, 116, 176, 140], fill=(255, 255, 255), outline=(15, 23, 42), width=2)
            draw.ellipse([92, 124, 102, 134], fill=(15, 23, 42))
            draw.ellipse([164, 124, 174, 134], fill=(15, 23, 42))
            # Calm neutral mouth
            draw.line([(114, 164), (142, 164)], fill=(15, 23, 42), width=3)
        elif mood == "waiting":
            # Slightly narrowed eyes
            draw.ellipse([80, 118, 104, 138], fill=(255, 255, 255), outline=(15, 23, 42), width=2)
            draw.ellipse([152, 118, 176, 138], fill=(255, 255, 255), outline=(15, 23, 42), width=2)
            draw.ellipse([86, 124, 98, 134], fill=(15, 23, 42))
            draw.ellipse([158, 124, 170, 134], fill=(15, 23, 42))
            # Tilted eyebrows
            draw.line([(76, 114), (106, 118)], fill=(15, 23, 42), width=4)
            draw.line([(150, 118), (180, 112)], fill=(15, 23, 42), width=4)
            # Wavy mouth
            draw.line([(112, 164), (144, 162)], fill=(15, 23, 42), width=3)
        elif mood == "impatient":
            # Glaring eyes
            draw.ellipse([80, 120, 106, 142], fill=(255, 255, 255), outline=(15, 23, 42), width=2)
            draw.ellipse([150, 120, 176, 142], fill=(255, 255, 255), outline=(15, 23, 42), width=2)
            draw.ellipse([88, 126, 100, 138], fill=(15, 23, 42))
            draw.ellipse([156, 126, 168, 138], fill=(15, 23, 42))
            # Angry slanted brows
            draw.line([(74, 112), (108, 122)], fill=(15, 23, 42), width=5)
            draw.line([(148, 122), (182, 112)], fill=(15, 23, 42), width=5)
            # Grimace mouth
            draw.line([(110, 168), (146, 164)], fill=(15, 23, 42), width=4)
            # Dumbbell in hand
            draw.rectangle([204, 140, 236, 150], fill=(71, 85, 105))
            draw.ellipse([198, 134, 210, 156], fill=(30, 41, 59))
            draw.ellipse([230, 134, 242, 156], fill=(30, 41, 59))
        elif mood == "angry":
            # Veins on temple
            draw.line([(62, 106), (56, 114), (64, 120)], fill=(220, 38, 38), width=3)
            # Fierce eyes
            draw.ellipse([78, 120, 106, 144], fill=(254, 240, 138), outline=(15, 23, 42), width=3)
            draw.ellipse([150, 120, 178, 144], fill=(254, 240, 138), outline=(15, 23, 42), width=3)
            draw.ellipse([90, 128, 98, 138], fill=(185, 28, 28))
            draw.ellipse([158, 128, 166, 138], fill=(185, 28, 28))
            # Steep brows
            draw.line([(70, 110), (110, 126)], fill=(15, 23, 42), width=6)
            draw.line([(146, 126), (186, 110)], fill=(15, 23, 42), width=6)
            # Clenched teeth
            draw.rectangle([106, 158, 150, 174], fill=(255, 255, 255), outline=(15, 23, 42), width=3)
            draw.line([(106, 166), (150, 166)], fill=(15, 23, 42), width=2)
            draw.line([(120, 158), (120, 174)], fill=(15, 23, 42), width=2)
            draw.line([(136, 158), (136, 174)], fill=(15, 23, 42), width=2)
        elif mood == "furious":
            # Double veins
            draw.line([(58, 102), (50, 112), (60, 120)], fill=(254, 202, 202), width=3)
            draw.line([(198, 102), (206, 112), (196, 120)], fill=(254, 202, 202), width=3)
            # Red glowing eyes
            draw.ellipse([76, 118, 108, 146], fill=(254, 242, 242), outline=(153, 27, 27), width=3)
            draw.ellipse([148, 118, 180, 146], fill=(254, 242, 242), outline=(153, 27, 27), width=3)
            draw.ellipse([88, 126, 98, 138], fill=(239, 68, 68))
            draw.ellipse([158, 126, 168, 138], fill=(239, 68, 68))
            # Furious brows
            draw.line([(68, 106), (112, 128)], fill=(15, 23, 42), width=7)
            draw.line([(144, 128), (188, 106)], fill=(15, 23, 42), width=7)
            # Wide open shouting mouth
            draw.ellipse([104, 154, 152, 192], fill=(153, 27, 27), outline=(15, 23, 42), width=4)
            draw.polygon([(114, 155), (120, 165), (126, 155)], fill=(255, 255, 255))
            draw.polygon([(130, 155), (136, 165), (142, 155)], fill=(255, 255, 255))
        elif mood == "inferno":
            # Inferno Beast Eyes (all glowing white/yellow)
            draw.ellipse([74, 116, 110, 146], fill=(254, 240, 138), outline=(234, 88, 12), width=4)
            draw.ellipse([146, 116, 182, 146], fill=(254, 240, 138), outline=(234, 88, 12), width=4)
            draw.ellipse([88, 126, 98, 136], fill=(255, 255, 255))
            draw.ellipse([158, 126, 168, 136], fill=(255, 255, 255))
            # Blazing heavy brows
            draw.line([(64, 104), (114, 130)], fill=(69, 10, 10), width=8)
            draw.line([(142, 130), (192, 104)], fill=(69, 10, 10), width=8)
            # Roaring monster maw
            draw.polygon([(100, 156), (156, 156), (148, 196), (108, 196)], fill=(30, 10, 10), outline=(249, 115, 22), width=3)
            # Sharp monster teeth
            for tx in [106, 118, 130, 142]:
                draw.polygon([(tx, 156), (tx + 5, 166), (tx + 10, 156)], fill=(255, 255, 255))
                draw.polygon([(tx, 196), (tx + 5, 186), (tx + 10, 196)], fill=(255, 255, 255))

        # Save to both target directories
        for d in dirs:
            file_path = os.path.join(d, f"{item['name']}.png")
            im.save(file_path, "PNG")
            print(f"Generated {file_path}")

if __name__ == "__main__":
    create_mascot_assets()
