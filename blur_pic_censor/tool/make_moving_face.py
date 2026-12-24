"""Dựng sample_clip.mp4 (1080x1920, 3 giây): chân dung giả lắc lư, phóng to thu nhỏ, có lúc bị che kín.

Chạy: python tool/make_moving_face.py <thư mục có sample_portrait.jpg>"""
import sys
import cv2, numpy as np
d = sys.argv[1]
im = cv2.imread(d + '/sample_portrait.jpg'); h, w = im.shape[:2]
out = cv2.VideoWriter(d + '/sample_clip.mp4', cv2.VideoWriter_fourcc(*'mp4v'), 30, (1080, 1920))
for i in range(90):
    a = i / 90 * 2 * np.pi
    k = 1080 / w * (1.05 + .12 * np.sin(a))
    m = cv2.getRotationMatrix2D((w / 2, h / 2), 9 * np.sin(2 * a), k)
    m[:, 2] += (540 - w / 2 + 110 * np.sin(a), 960 - h / 2 + 40 * np.cos(a))
    f = cv2.warpAffine(im, m, (1080, 1920), flags=cv2.INTER_AREA, borderMode=cv2.BORDER_REPLICATE)
    if 55 <= i < 70: cv2.rectangle(f, (0, 300), (1080, 1700), (70, 90, 60), -1)
    out.write(f)
out.release()
