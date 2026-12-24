# ML Kit tìm các lớp Registrar theo tên ghi trong manifest rồi tạo bằng hàm dựng rỗng.
# R8 không thấy chỗ gọi nên bỏ mất hàm dựng: trình quét chạy ở bản debug nhưng hỏng ở bản release.
-keep class * implements com.google.firebase.components.ComponentRegistrar { <init>(); }
