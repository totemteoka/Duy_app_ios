"""Tạo sample_drawn.mp4 (tranh mẫu kéo dài 8 giây) cho ảnh store của màn Blur Video. Cần opencv-python."""
import cv2

image = cv2.resize(cv2.imread("tool/sample_photo.png"), (720, 960), interpolation=cv2.INTER_AREA)
out = cv2.VideoWriter("sample_drawn.mp4", cv2.VideoWriter_fourcc(*"mp4v"), 30, (720, 960))
for _ in range(240):
    out.write(image)
out.release()
