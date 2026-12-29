import math
import os
from PIL import Image, ImageDraw, ImageFont

os.makedirs('assets/branding', exist_ok=True)

def create_app_icon(size=1024, has_bg=True):
    img = Image.new('RGBA', (size, size), (10, 25, 47, 255) if has_bg else (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    scale = size / 512.0
    
    # Document parameters
    doc_x0 = 128 * scale
    doc_y0 = 64 * scale
    doc_x1 = 384 * scale
    doc_y1 = 448 * scale
    fold_size = 80 * scale
    r = 24 * scale

    # Draw document rounded rectangle
    # Draw body
    doc_color = (30, 41, 59, 255) # Slate 800
    stroke_color = (51, 65, 85, 255) # Slate 700
    stroke_w = max(2, int(4 * scale))

    # Base shape with fold
    pts = [
        (doc_x0 + r, doc_y0),
        (doc_x1 - fold_size, doc_y0),
        (doc_x1, doc_y0 + fold_size),
        (doc_x1, doc_y1 - r),
        (doc_x1 - r, doc_y1),
        (doc_x0 + r, doc_y1),
        (doc_x0, doc_y1 - r),
        (doc_x0, doc_y0 + r),
    ]
    draw.polygon(pts, fill=doc_color)
    draw.line(pts + [pts[0]], fill=stroke_color, width=stroke_w)

    # Folded triangle
    fold_pts = [
        (doc_x1 - fold_size, doc_y0),
        (doc_x1 - fold_size, doc_y0 + fold_size),
        (doc_x1, doc_y0 + fold_size),
    ]
    draw.polygon(fold_pts, fill=(51, 65, 85, 255))
    draw.line(fold_pts + [fold_pts[0]], fill=(71, 85, 105, 255), width=max(1, int(2 * scale)))

    # Lines on document
    line_color = (100, 116, 139, 200)
    line_w = max(2, int(10 * scale))
    draw.line([(170 * scale, 150 * scale), (260 * scale, 150 * scale)], fill=line_color, width=line_w)
    draw.line([(170 * scale, 190 * scale), (330 * scale, 190 * scale)], fill=(71, 85, 105, 180), width=int(8 * scale))
    draw.line([(170 * scale, 230 * scale), (300 * scale, 230 * scale)], fill=(71, 85, 105, 180), width=int(8 * scale))
    draw.line([(170 * scale, 270 * scale), (240 * scale, 270 * scale)], fill=(71, 85, 105, 180), width=int(8 * scale))

    # Bold Checkmark
    chk_w = int(36 * scale)
    chk_p1 = (190 * scale, 290 * scale)
    chk_p2 = (255 * scale, 355 * scale)
    chk_p3 = (415 * scale, 195 * scale)

    # Gradient-like effect for checkmark (draw in vibrant teal)
    chk_color = (45, 212, 191, 255) # Teal 400
    draw.line([chk_p1, chk_p2, chk_p3], fill=chk_color, width=chk_w, joint="round")
    # Cap circles
    r_cap = chk_w / 2
    for p in [chk_p1, chk_p3]:
        draw.ellipse([p[0]-r_cap, p[1]-r_cap, p[0]+r_cap, p[1]+r_cap], fill=chk_color)

    # Center glowing apex dot
    r_dot = 10 * scale
    draw.ellipse([chk_p2[0]-r_dot, chk_p2[1]-r_dot, chk_p2[0]+r_dot, chk_p2[1]+r_dot], fill=(240, 253, 250, 255))

    return img

def create_notification_icon(size=96):
    img = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    scale = size / 96.0

    # Clean white monochrome icon
    # Document
    doc_pts = [
        (24 * scale, 12 * scale),
        (56 * scale, 12 * scale),
        (72 * scale, 28 * scale),
        (72 * scale, 84 * scale),
        (24 * scale, 84 * scale),
    ]
    draw.polygon(doc_pts, fill=(255, 255, 255, 255))
    
    # Checkmark punched out (transparent) or bold
    draw.line([(32 * scale, 52 * scale), (45 * scale, 65 * scale), (76 * scale, 34 * scale)], fill=(0, 0, 0, 255), width=int(8 * scale))
    return img

# Generate assets
app_icon = create_app_icon(1024, has_bg=True)
app_icon.save('assets/branding/app_icon.png')

app_foreground = create_app_icon(1024, has_bg=False)
app_foreground.save('assets/branding/app_icon_foreground.png')

splash_icon = create_app_icon(512, has_bg=False)
splash_icon.save('assets/branding/splash_logo.png')

notif_icon = create_notification_icon(96)
notif_icon.save('assets/branding/notification_icon.png')

print("Assets successfully generated in assets/branding/")
