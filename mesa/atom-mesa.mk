# 由 device/xiaomi/atom/mesa/build-mesa-android.sh install 生成到 vendor/xiaomi/atom-mesa/
PRODUCT_SOONG_NAMESPACES += vendor/xiaomi/atom-mesa
PRODUCT_PACKAGES += \
    libgallium_dri \
    libEGL_mesa \
    libGLESv1_CM_mesa \
    libGLESv2_mesa \
    vulkan.panfrost
